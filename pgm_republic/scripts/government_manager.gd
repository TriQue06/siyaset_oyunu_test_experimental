extends Node
## Autoload. Hükümet kurma görevi, meclis teklifleri (hükümet, gensoru, YASA)
## ve oylama.
##
## AKIŞ
##   1) Seçim sonuçlanır  -> start_formation() (host çağırır)
##   2) En çok MİLLETVEKİLİ olan parti hükümet kurma görevini alır
##      (oy oranına göre DEĞİL — bkz. _build_mandate_order).
##   3) Görevli, GovernmentFormation sahnesinde görevleri paylaştırıp teklif
##      eder -> submit_government_proposal(). Süresi GameRules.FORMATION_TIMEOUT.
##   4) Teklif İKİ AŞAMADA oylanır. Teklif sahibinin oyu baştan EVET'tir.
##      1. KOALİSYON GÖRÜŞMESİ: sadece görev önerilen ORTAKLAR oy verir. Biri
##         bile EVET demezse (çekimser/süre dolması dahil) teklif reddedilir ve
##         bir teklif hakkı yanar. Ortak yoksa (tek parti) bu aşama atlanır.
##      2. MECLİS OYLAMASI: tüm partiler EVET / ÇEKİMSER / HAYIR oylar (ortakların
##         oyu 1. aşamadan EVET gelir). HAYIR oylarının milletvekili toplamı
##         salt çoğunluğu (%50 + 1) geçerse reddedilir — hükümet salt çoğunluğu
##         OLMADAN da güvenoyu alabilir.
##      Her aşama HERKES oy verene kadar (ya da GameRules.VOTE_TIMEOUT dolana
##      kadar; oy vermeyen ÇEKİMSER sayılır) sürer, erken bitmez.
##   5) Reddedilirse ya da süre dolarsa aynı partinin MAX_ATTEMPTS hakkı vardır;
##      hepsi biterse görev bir sonraki en büyük partiye geçer. Kimse kuramazsa
##      faz IDLE olur ve tur sonunda ERKEN SEÇİM yapılır (bkz. CardManager).
##
## GENSORU: Hükümetin toplam milletvekili salt çoğunluğun altına düşerse muhalefet
## gensoru hamlesi yapabilir. Gensoruyu verenin oyu baştan EVET'tir. EVET vekilleri HAYIR'dan fazlaysa kabul edilir (çekimserler
## sayılmaz), hükümet düşer ve kurma aşaması
## baştan başlar.
##
## YASA: Yasa kartı oynanınca meclise gelir (hükümet olsun olmasın, kurma
## aşaması dışında). EVET milletvekilleri HAYIR'dan fazlaysa geçer (çekimserler
## sayılmaz). Kamuoyu sonuçlarını CardManager.apply_law_result uygular.

signal phase_changed
signal government_changed
signal proposal_changed
signal proposal_resolved(accepted: bool, kind: String, proposer_id: int)
signal scores_changed
## Koalisyondan çekilme gibi herkese duyurulacak olaylar.
signal coalition_changed(text: String)

enum Phase { IDLE, FORMING, VOTING, GOVERNING }

const KIND_GOVERNMENT := "government"
const KIND_CENSURE := "censure"
const KIND_LAW := "law"
## Erken seçim önergesi: basit çoğunlukla kabul edilir.
const KIND_EARLY := "early"
## Anayasa değişikliği: 2/3 çoğunluk ister, oyunun kurallarını değiştirir.
const KIND_CONSTITUTION := "constitution"
## Bir partinin hükümet kurma hakkı (3. teklif de geçmezse sıra devreder).
const MAX_ATTEMPTS := 3
## Hükümet teklifinin oylama aşamaları (bkz. AKIŞ 4).
const STAGE_COALITION := 1
const STAGE_PARLIAMENT := 2

## Oy değerleri (votes sözlüğünde saklanan).
## Anayasa değişikliği için gereken pay (meclisin tamamına göre).
const CONSTITUTION_MAJORITY := 2.0 / 3.0

const VOTE_YES := 1
const VOTE_ABSTAIN := 0
const VOTE_NO := -1

## bool (eski çağrılar: true = evet) ya da int oy değerini VOTE_* değerine çevirir.
static func normalize_vote(value) -> int:
	if value is bool:
		return VOTE_YES if value else VOTE_NO
	return clampi(int(value), VOTE_NO, VOTE_YES)

static func vote_text(value) -> String:
	match normalize_vote(value):
		VOTE_YES:
			return L.t("EVET")
		VOTE_NO:
			return L.t("HAYIR")
	return L.t("ÇEKİMSER")

var phase: int = Phase.IDLE
## Koltuk sayısına göre BÜYÜKTEN KÜÇÜĞE sıralı peer_id listesi.
var mandate_order: Array = []
var mandate_index: int = 0
var attempts_used: int = 0
## KOALİSYON REDDİ HAFIZASI (0.0.321): bu hükümet kurma sürecinde kimin kimin
## teklifini kaç kez reddettiği: {kuran parti: {ortak parti: sayı}}. Botlar
## aynı teklifi tekrar sunmasın (bkz. BotBrain.build_government).
var coalition_refusals: Dictionary = {}

# --- Aktif meclis teklifi ---
var proposal_kind: String = ""
var proposal_peer_id: int = -1
var proposal_assignments: Dictionary = {}  # post_id -> peer_id
var votes: Dictionary = {}                 # peer_id -> VOTE_YES / VOTE_ABSTAIN / VOTE_NO
## Yasa teklifinde: yasa kartı türü ve teklif geldiği andaki hükümet partileri.
var proposal_law: String = ""
var proposal_gov_ids: Array = []
## Hükümet teklifinin aşaması (STAGE_*); diğer tekliflerde 0.
var proposal_stage: int = 0
## Son teklif/süre sonucunun okunabilir açıklaması (UI'da gösterilir).
var last_resolution_reason: String = ""

# --- Kurulu hükümet ---
var government: Dictionary = {}            # post_id -> peer_id
var main_gov_peer_id: int = -1             # başbakanlığı tutan parti
## PUANLAR SİYASETÇİ TABANLI: peer_id (oyuncu) -> int. İki kişilik partide
## hükümet kaynaklı puanlar iki oyuncuya bölünür; yasa/gensoru puanı sunana.
var scores: Dictionary = {}
## Bir ortak çekildi ve ana iktidar partisi yalnız kalabilir (bkz. ABANDONED_FALL_PENALTY).
var abandoned: bool = false
## Sadece host (botların kararı için): mevcut hükümetin kurulduğu ve son
## gensorunun verildiği tur.
var formed_round: int = 0
var censure_round: int = 0

var state_version: int = 0

var _phase_time_left: float = 0.0
var _phase_deadline_ms: int = 0
var _last_blocked: bool = false
## Son engel bir meclis oylamasıydı (sıra süresi sıfırlanmaz, kaldığı yerden sürer).
var _last_block_was_vote := false
## Herkes oy verince sonuç bu kadar saniye bekletilir: kimin ne verdiği mecliste
## (koltuk renkleri, profil etiketleri) görünsün. Testler 0 yapar.
var result_hold_seconds: float = 2.5
var _resolving: bool = false
var _resolve_left: float = 0.0

func _process(delta: float) -> void:
	# ÇEVRİM DIŞI OYUNDA DA İŞLEMELİ: eskiden room_code == "" kontrolü vardı,
	# çevrim dışında oda kodu boş olduğu için kurma/oylama süreleri hiç ilerlemiyordu.
	# Sadece gerçek bir oyun yokken (sahne önizlemesi) duruyor.
	if MultiplayerManager.is_standalone_preview() or not MultiplayerManager.is_host:
		return
	tick(delta)

func _is_local_only() -> bool:
	return MultiplayerManager.room_code == ""

func _is_authority() -> bool:
	return _is_local_only() or MultiplayerManager.is_host

## Host: kurma/oylama süre sınırları. _process çağırır; testler doğrudan çağırabilir.
func tick(delta: float) -> void:
	if not _is_authority():
		return
	if _resolving:
		_resolve_left -= delta
		if _resolve_left <= 0.0:
			_resolving = false
			_resolve_proposal()
		return
	if phase != Phase.FORMING and phase != Phase.VOTING:
		return
	# Oylama sırasında parti değişiklikleri (fesih, birleşme, ayrılma) beklenen
	# oyları azaltabilir: herkes oy verdiyse sonuç hemen açıklanır.
	if phase == Phase.VOTING and _all_voted():
		_begin_resolution()
		return
	_phase_time_left -= delta
	if _phase_time_left > 0.0:
		return
	if phase == Phase.FORMING:
		last_resolution_reason = L.t("%s hükümet kurma süresini doldurdu.") % _party_name(mandate_peer_id())
		if CardManager.president != -1:
			var offices := CardManager.protocol_cabinet(mandate_peer_id())
			_apply_government_proposal(mandate_peer_id(), offices)
			if phase == Phase.FORMING:
				offices = {}
				for post in GovernmentPresets.post_ids():
					offices[post] = mandate_peer_id()
				_apply_government_proposal(mandate_peer_id(), offices)
		else:
			_fail_attempt()
			_push_state()
	else:
		_resolve_proposal()

# --- Sorgular ---------------------------------------------------------------

func mandate_peer_id() -> int:
	if mandate_index < 0 or mandate_index >= mandate_order.size():
		return -1
	return mandate_order[mandate_index]

## Hükümeti GENEL BAŞKAN kurar (parti anahtarı = genel başkanın peer_id'si).
func is_my_mandate() -> bool:
	return mandate_peer_id() == multiplayer.get_unique_id()

## İKİ KİŞİLİK PARTİDE MECLİS OYU: partinin vekilleri ikiye bölünür; genel
## başkan 2/3'ünü, yardımcı 1/3'ünü yönetir. Tek kişilik partide hepsi.
const LEADER_VOTE_SHARE := 2.0 / 3.0

## Bir oyuncunun (oy verenin) oylamada temsil ettiği vekil sayısı.
func vote_weight(voter: int) -> int:
	return seats_of(voter) if PartyManager.is_leader(voter) else 0

func attempts_left() -> int:
	return maxi(0, MAX_ATTEMPTS - attempts_used)

func current_attempt_number() -> int:
	return MAX_ATTEMPTS - attempts_left() + 1

## Partinin vekil sayısı (oyuncu verilirse partisinin).
func seats_of(peer_id: int) -> int:
	return int(CardManager.last_seats.get(PartyManager.party_of(peer_id), 0))

func total_seats() -> int:
	var total := 0
	for peer_id in CardManager.last_seats.keys():
		total += int(CardManager.last_seats[peer_id])
	return total

## Meclise girmiş (en az 1 vekili olan) partiler. Bağımsızlar bloğu dahil
## DEĞİL (oyuncusu yok, hükümet kuramaz, oy vermez).
func seated_party_ids() -> Array:
	var ids: Array = []
	for peer_id in CardManager.last_seats.keys():
		if int(CardManager.last_seats[peer_id]) > 0 and not PartyManager.is_bloc(int(peer_id)):
			ids.append(int(peer_id))
	ids.sort()
	return ids

## Oy kullanabilen OYUNCULAR: meclisteki partilerin üyeleri (iki kişilik
## partide genel başkan ve yardımcı ayrı ayrı oy verir, bkz. vote_weight).
func voter_ids() -> Array:
	var ids: Array = []
	# Oy veren GENEL BAŞKANLARDIR (partinin bütün vekillerini yönetir); üye oy vermez.
	for pid in seated_party_ids():
		ids.append(int(pid))
	return ids

## Hükümette en az bir görevi olan partiler.
func government_party_ids() -> Array:
	return _unique_values(government)

## Aktif hükümet teklifinde görev önerilen, teklif sahibi DIŞINDAKİ partiler.
func proposal_partner_ids() -> Array:
	var ids := _unique_values(proposal_assignments)
	ids.erase(proposal_peer_id)
	return ids

## Koalisyon görüşmesinde oy verenler: ortak partilerin TÜM üyeleri (genel
## başkan ve yardımcı). İki kişilik partide ortaklık iki üyenin de onayını ister.
func _partner_member_ids() -> Array:
	return proposal_partner_ids()

## Hükümet teklifi koalisyon görüşmesi (1. aşama) aşamasında mı?
func is_coalition_stage() -> bool:
	return phase == Phase.VOTING and proposal_kind == KIND_GOVERNMENT and proposal_stage == STAGE_COALITION

## Açık oylamada şu an oy verebilecek partiler: koalisyon görüşmesinde sadece
## ortaklar, diğer her durumda meclisteki herkes.
## Sadece OYUNDA OLAN oyuncular sayılır: oylama sürerken feshedilen, başka
## partiye katılan ya da oyundan çıkan bir parti/oyuncu sonsuza dek beklenmesin.
func eligible_voter_ids() -> Array:
	var ids: Array = _partner_member_ids() if proposal_kind == KIND_GOVERNMENT and proposal_stage == STAGE_COALITION \
		else voter_ids()
	var present: Array = []
	for peer_id in ids:
		if CardManager.turn_order.is_empty() or CardManager.turn_order.has(int(peer_id)):
			present.append(peer_id)
	return present

func _unique_values(assignments: Dictionary) -> Array:
	var ids: Array = []
	for post_id in assignments.keys():
		var peer_id: int = int(assignments[post_id])
		if peer_id != -1 and not ids.has(peer_id):
			ids.append(peer_id)
	return ids

func government_seats() -> int:
	var total := 0
	for peer_id in government_party_ids():
		total += seats_of(peer_id)
	return total

## Hükümet salt çoğunluğa (%50 + 1) sahip mi? Değilse gensoru kartı desteye girer.
func has_majority() -> bool:
	if government.is_empty():
		return false
	return government_seats() * 2 > total_seats()

func has_government() -> bool:
	return not government.is_empty()

## Bu partinin hükümetteki görevlerinden gelen tur puanı: başbakanlık 3,
## ortaklık (başbakan yardımcılığı) 2, bakanlık 1. Her tur başında yazılır
## (bkz. award_round_scores); hazine kotası da bu puanla orantılı.
func round_points_of(peer_id: int) -> int:
	var points := 0
	for post_id in government.keys():
		if int(government[post_id]) == peer_id:
			points += GovernmentPresets.post_points(post_id)
	return points

func score_of(peer_id: int) -> int:
	return int(scores.get(peer_id, 0))

func is_voting() -> bool:
	return phase == Phase.VOTING

func has_voted(peer_id: int) -> bool:
	return votes.has(peer_id)

func my_vote() -> Variant:
	return votes.get(multiplayer.get_unique_id(), null)

## Şu an bir yasa meclise getirilebilir mi? (Meclis oluşmuş, kurma/oylama yok.)
func can_submit_law() -> bool:
	return (phase == Phase.GOVERNING or phase == Phase.IDLE) and not voter_ids().is_empty()

## Kurma/oylama aşamasında kalan süre (saniye); diğer aşamalarda 0.
func phase_seconds_left() -> float:
	if phase != Phase.FORMING and phase != Phase.VOTING:
		return 0.0
	if _is_authority():
		return maxf(0.0, _phase_time_left)
	return maxf(0.0, float(_phase_deadline_ms - Time.get_ticks_msec()) / 1000.0)

func _party_name(peer_id: int) -> String:
	return PartyManager.data_of(peer_id).get("name", "?")

## Aktif oylamadaki EVET ve HAYIR milletvekili toplamları (çekimserler hariç).
func vote_seat_totals() -> Vector2i:
	var yes := 0
	var no := 0
	for peer_id in votes.keys():
		match int(votes[peer_id]):
			VOTE_YES:
				yes += _vote_seats(int(peer_id))
			VOTE_NO:
				no += _vote_seats(int(peer_id))
	return Vector2i(yes, no)

## Oylamada bir oyun temsil ettiği vekil: koalisyon görüşmesinde ortak partinin
## kararı genel başkanındır (tüm vekiller), meclis oylamasında bölünür.
func _vote_seats(voter: int) -> int:
	return vote_weight(voter)

func abstain_seats() -> int:
	var total := 0
	for peer_id in votes.keys():
		if int(votes[peer_id]) == VOTE_ABSTAIN:
			total += _vote_seats(int(peer_id))
	return total

# --- Host tarafı: aşama yönetimi -------------------------------------------

func _set_phase(new_phase: int) -> void:
	phase = new_phase
	match new_phase:
		Phase.FORMING:
			_phase_time_left = GameRules.FORMATION_TIMEOUT
		Phase.VOTING:
			_phase_time_left = float(MultiplayerManager.vote_timeout)
		_:
			_phase_time_left = 0.0

## Seçim sonuçlandığı an host çağırır: görev sırasını kurar ve birinci
## partiye hükümet kurma görevini verir.
## extra_seconds: kurma süresine eklenir (seçim gecesi yayını izlenirken süre yanmasın).
func start_formation(extra_seconds: float = 0.0) -> void:
	if not _is_authority():
		return
	government.clear()
	main_gov_peer_id = -1
	_build_mandate_order()
	if CardManager.president != -1:
		mandate_order = [CardManager.president]
	mandate_index = 0
	attempts_used = 0
	coalition_refusals = {}
	_clear_proposal()
	last_resolution_reason = ""
	abandoned = false
	_set_phase(Phase.FORMING if not mandate_order.is_empty() else Phase.IDLE)
	if phase == Phase.FORMING:
		_phase_time_left += extra_seconds
	# 0.0.377: başkanlık sisteminde hükümet kurma ekranı yok; başkanın
	# protokolündeki kabine kendiliğinden göreve başlar.
	if phase == Phase.FORMING and CardManager.president != -1:
		_apply_government_proposal(CardManager.president, CardManager.protocol_cabinet(CardManager.president))
		if phase != Phase.FORMING:
			return
	_push_state()

## HER TUR BAŞINDA (0.0.374): görevdeki hükümetin partileri makam puanlarını
## (başbakanlık 3, ortaklık 2, bakanlık 1) puan tablosuna yazar.
func award_round_scores() -> void:
	if not _is_authority() or government.is_empty():
		return
	# PUANLAR SESSİZCE YAZILIR: makam puanı dökümü meclis yazısını
	# şişiriyordu, puanlar zaten parti tablosunda görünüyor.
	for peer_id in government_party_ids():
		var points := round_points_of(peer_id)
		if points <= 0:
			continue
		add_party_score(peer_id, points)
	_push_state()

## Partiye yazılan puan (hükümet makamları, ceza) üyelerine bölünür: genel
## başkan yuvarlamada artanı alır.
## Parti puanı SİYASETÇİLERE yazılır: partideki herkes (başkan ve üye) aynı
## miktarı alır.
func add_party_score(pid: int, points: int) -> void:
	for member in PartyManager.members_of(PartyManager.party_of(pid)):
		scores[int(member)] = score_of(int(member)) + points

func _build_mandate_order() -> void:
	# Bağımsızlar (tek sandalye) hükümet kuramaz.
	mandate_order = []
	for pid in seated_party_ids():
		if not PartyManager.is_independent(pid):
			mandate_order.append(pid)
	# Milletvekili sayısına göre azalan; eşitlikte oy oranı, o da eşitse
	# peer_id — sıralama her istemcide AYNI çıksın diye tam deterministik.
	mandate_order.sort_custom(func(a, b):
		var sa := seats_of(a)
		var sb := seats_of(b)
		if sa != sb:
			return sa > sb
		var va: float = float(CardManager.last_vote_shares.get(a, 0.0))
		var vb: float = float(CardManager.last_vote_shares.get(b, 0.0))
		if not is_equal_approx(va, vb):
			return va > vb
		return a < b
	)

func _clear_proposal() -> void:
	proposal_kind = ""
	proposal_peer_id = -1
	proposal_assignments = {}
	proposal_law = ""
	proposal_gov_ids = []
	proposal_stage = 0
	votes = {}
	_resolving = false

## Görevlinin bir teklif hakkı yanar (red ya da süre dolması); haklar biterse
## görev sıradaki partiye geçer.
func _fail_attempt() -> void:
	attempts_used += 1
	if attempts_used >= MAX_ATTEMPTS:
		attempts_used = 0
		mandate_index += 1
	_clear_proposal()
	_set_phase(Phase.FORMING if mandate_index < mandate_order.size() else Phase.IDLE)
	if phase == Phase.IDLE:
		# Meclisteki HER parti sırayla denedi ve kuramadı: son çare sandık.
		last_resolution_reason += L.t(" Hiçbir parti hükümet kuramadı — dönem sonunda sandığa gidiliyor.")
	elif mandate_peer_id() != -1:
		# Görev bir SONRAKİ EN BÜYÜK partiye geçer; son partiye kadar sürer.
		last_resolution_reason += L.t(" Görev sıradaki partiye geçti: %s.") % _party_name(mandate_peer_id())

## GÖREVİ İADE ET (0.0.359): görevli oyuncu isterse kalan bütün teklif
## haklarını bırakır; görev hemen sıradaki partiye geçer.
func return_mandate() -> void:
	if _is_authority():
		_apply_return_mandate(multiplayer.get_unique_id())
	else:
		_request_return_mandate.rpc_id(1)

@rpc("any_peer", "reliable")
func _request_return_mandate() -> void:
	if MultiplayerManager.is_host:
		_apply_return_mandate(multiplayer.get_remote_sender_id())

func can_return_mandate(peer_id: int) -> bool:
	return CardManager.president == -1 and not CardManager.game_finished and phase == Phase.FORMING and peer_id == mandate_peer_id()

func _apply_return_mandate(peer_id: int) -> void:
	if not can_return_mandate(peer_id):
		return
	last_resolution_reason = L.t("%s hükümet kurma görevini iade etti.") % _party_name(peer_id)
	attempts_used = MAX_ATTEMPTS - 1
	_fail_attempt()
	_push_state()

## Oyun bittiğinde CardManager çağırır: açık teklif kapanır, hükümet gösterim
## için korunur.
func end_game() -> void:
	if not _is_authority():
		return
	_clear_proposal()
	_set_phase(Phase.IDLE)
	_push_state()

# --- Teklifler --------------------------------------------------------------

## Hükümet kurma görevlisi, görev dağılımını meclise sunar.
## assignments: post_id -> peer_id (boş bırakılan görev olmamalı).
func submit_government_proposal(assignments: Dictionary) -> void:
	if _is_authority():
		_apply_government_proposal(multiplayer.get_unique_id(), assignments)
	else:
		_request_government_proposal.rpc_id(1, assignments)

## Gensoru teklifi (kart oynanınca CardManager çağırır).
func submit_censure(peer_id: int) -> void:
	if not _is_authority():
		return
	if CardManager.president != -1 or phase != Phase.GOVERNING or government.is_empty():
		return
	proposal_kind = KIND_CENSURE
	proposal_peer_id = peer_id
	proposal_assignments = {}
	# Gensoruyu veren kendi önergesine EVET demiş sayılır.
	votes = {peer_id: VOTE_YES}
	censure_round = CardManager.round_number
	_set_phase(Phase.VOTING)
	if _all_voted():
		_begin_resolution()
	else:
		_push_state()

## Bu parti koalisyondan çekilebilir mi? (Hükümette, ana iktidar partisi
## değil, oylama/kurma sürmüyor.)
## Çekilme kararı GENEL BAŞKANIN (parti anahtarı = genel başkan).
func can_withdraw(peer_id: int) -> bool:
	# 0.0.380: başkanlık sisteminde de ortak hükümetten ayrılabilir (makamları
	# başkanın partisine geçer); protokolden çekilmek hükümetten çekilmek değildir.
	return phase == Phase.GOVERNING and PartyManager.is_leader(peer_id) and peer_id != main_gov_peer_id \
		and government_party_ids().has(peer_id)

## Küçük ortak koalisyondan çekilir: görevleri ana iktidar partisine geçer.
## PUAN TABLOSUNA dokunulmaz; sadece sonraki seçime yansıyan ulusal puan düşer
## (bıraktığı görev sayısına bağlı). Hükümet salt çoğunluğu
## kaybederse gensoru desteye girer; ana parti yalnız kalıp gensoruyla düşerse
## ağır ceza alır (bkz. _resolve_proposal).
func withdraw_from_coalition() -> void:
	if _is_authority():
		_apply_withdraw(multiplayer.get_unique_id())
	else:
		_request_withdraw.rpc_id(1)

func _apply_withdraw(peer_id: int) -> void:
	if not can_withdraw(peer_id):
		return
	var gov_seats_before := government_seats()
	var leaver_seats := seats_of(peer_id)
	var posts_left := 0
	for post_id in government.keys():
		if int(government[post_id]) == peer_id:
			government[post_id] = main_gov_peer_id
			posts_left += 1
	government = GovernmentPresets.with_deputies(government)
	var penalty := PublicOpinion.withdraw_national(posts_left)
	CardManager.add_national_points(peer_id, penalty)
	# Büyük ortak (hükümet sandalyelerinin yarısı ya da fazlası) çekildiyse
	# koalisyon çökmüş sayılır: kalan ortaklar da daha küçük bir kayıp yaşar.
	var ally_penalty := 0.0
	if gov_seats_before > 0 and float(leaver_seats) / float(gov_seats_before) >= PublicOpinion.WITHDRAW_BIG_PARTNER_SEAT_SHARE:
		ally_penalty = PublicOpinion.withdraw_ally_national(penalty)
		for ally in government_party_ids():
			CardManager.add_national_points(int(ally), ally_penalty)
	abandoned = true
	var alone := government_party_ids().size() == 1
	var text := (L.t("%s hükümetten ayrıldı: %s.%s%s%s") if CardManager.president != -1 else L.t("%s koalisyondan çekildi: %s.%s%s%s")) % [
		_party_name(peer_id), EffectWords.change(penalty),
		L.t(" Büyük ortak gitti: koalisyon baskı altında, kalan ortaklar da destek kaybetti.") if ally_penalty < 0.0 else "",
		(L.t(" %s hükümeti tek başına kaldı.") % _party_name(main_gov_peer_id)) if alone else "",
		L.t(" Hükümet salt çoğunluğu kaybetti!") if not has_majority() else ""]
	last_resolution_reason = text
	_push_state()
	if not _is_local_only():
		_notify_coalition.rpc(text)
	coalition_changed.emit(text)

@rpc("any_peer", "reliable")
func _request_withdraw() -> void:
	if not MultiplayerManager.is_host:
		return
	_apply_withdraw(multiplayer.get_remote_sender_id())

## BAŞBAKAN HÜKÜMETİ DAĞITIR (0.0.300): ana iktidar partisinin genel başkanı
## koalisyonu dağıtıp hükümetten ayrılabilir. Hükümet düşer, kurma aşaması
## baştan başlar; dağıtan parti çekilen ortak gibi ulusal puan kaybeder.
## 0.0.380: başkanlık sisteminde BAŞKAN İSTİFA EDER: hükümet tamamen dağılır,
## tur sonunda seçime gidilir.
func can_dissolve_government(peer_id: int) -> bool:
	return phase == Phase.GOVERNING and PartyManager.is_leader(peer_id) and peer_id == main_gov_peer_id

func dissolve_government() -> void:
	if _is_authority():
		_apply_dissolve_government(multiplayer.get_unique_id())
	else:
		_request_dissolve_government.rpc_id(1)

func _apply_dissolve_government(peer_id: int) -> void:
	if not can_dissolve_government(peer_id):
		return
	var posts := 0
	for post_id in government.keys():
		if int(government[post_id]) == peer_id:
			posts += 1
	var penalty := PublicOpinion.withdraw_national(posts)
	CardManager.add_national_points(peer_id, penalty)
	var coalition := government_party_ids().size() > 1
	abandoned = false
	government.clear()
	main_gov_peer_id = -1
	if CardManager.president != -1:
		CardManager.president = -1
		_clear_proposal()
		_set_phase(Phase.IDLE)
		CardManager.schedule_early_election()
		var resign_text := L.t("Başkan %s istifa etti: hükümet dağıldı, tur sonunda seçime gidiliyor (%s).") % [_party_name(peer_id), EffectWords.change(penalty)]
		last_resolution_reason = resign_text
		_push_state()
		if not _is_local_only():
			_notify_coalition.rpc(resign_text)
		coalition_changed.emit(resign_text)
		return
	_build_mandate_order()
	mandate_index = 0
	attempts_used = 0
	_clear_proposal()
	_set_phase(Phase.FORMING if not mandate_order.is_empty() else Phase.IDLE)
	var text := (L.t("%s koalisyonu dağıttı: hükümet düştü, yeni hükümet kurulacak (%s).") if coalition
		else L.t("%s hükümetten ayrıldı: hükümet düştü, yeni hükümet kurulacak (%s).")) % [_party_name(peer_id), EffectWords.change(penalty)]
	last_resolution_reason = text
	_push_state()
	if not _is_local_only():
		_notify_coalition.rpc(text)
	coalition_changed.emit(text)

@rpc("any_peer", "reliable")
func _request_dissolve_government() -> void:
	if not MultiplayerManager.is_host:
		return
	_apply_dissolve_government(multiplayer.get_remote_sender_id())

@rpc("authority", "reliable")
func _notify_coalition(text: String) -> void:
	coalition_changed.emit(text)

## ANAYASA DEĞİŞİKLİĞİ ÖNERGESİ. payload: {"threshold": float, "interval": int}
## Gündeme bağlı değildir; her dönem sunulabilir (yasa hakkını kullanır).
func submit_constitution(peer_id: int, payload: Dictionary) -> bool:
	if not _is_authority() or not can_submit_law():
		return false
	_clear_proposal()
	proposal_kind = KIND_CONSTITUTION
	proposal_peer_id = peer_id
	proposal_gov_ids = government_party_ids()
	proposal_assignments = payload.duplicate()
	votes = {peer_id: VOTE_YES}
	_set_phase(Phase.VOTING)
	if _all_voted():
		_begin_resolution()
	else:
		_push_state()
	return true

## Anayasa değişikliği için gereken EVET vekil sayısı (meclisin 2/3'ü).
## Anayasa değişikliği için gereken EVET (meclisin 2/3'ü).
func constitution_threshold_seats() -> int:
	return int(ceil(total_seats() * CONSTITUTION_MAJORITY - 0.0001))

## Yasa: EVET vekilleri HAYIR'dan fazlaysa geçer (çekimserler sayılmaz).
static func law_passes(yes: int, no: int) -> bool:
	return yes > no

## ERKEN SEÇİM ÖNERGESİ (erken seçim kartı oynanınca CardManager çağırır).
## Yasalarla aynı akış: basit çoğunluk (EVET vekilleri HAYIR'dan fazla).
func submit_early_election(peer_id: int) -> bool:
	# Seçime zaten bu tur gidiliyorsa erken seçim önergesi anlamsız: hangi yoldan
	# gelirse gelsin (hamle, eski kart, bot) önerge açılmaz.
	if not _is_authority() or not can_submit_law() or CardManager.election_this_round():
		return false
	_clear_proposal()
	proposal_kind = KIND_EARLY
	proposal_peer_id = peer_id
	proposal_gov_ids = government_party_ids()
	votes = {peer_id: VOTE_YES}
	_set_phase(Phase.VOTING)
	if _all_voted():
		_begin_resolution()
	else:
		_push_state()
	return true

## Yasa teklifi (yasa kartı oynanınca CardManager çağırır).
func submit_law(peer_id: int, law_type: String) -> bool:
	if not _is_authority() or not can_submit_law() or not CardPresets.is_law_card(law_type):
		return false
	_clear_proposal()
	proposal_kind = KIND_LAW
	proposal_peer_id = peer_id
	proposal_law = law_type
	proposal_gov_ids = government_party_ids()
	# Yasayı getiren kendi yasasına EVET demiş sayılır.
	votes = {peer_id: VOTE_YES}
	_set_phase(Phase.VOTING)
	if _all_voted():
		_begin_resolution()
	else:
		_push_state()
	return true

## choice: VOTE_YES / VOTE_ABSTAIN / VOTE_NO (bool da kabul edilir).
func cast_vote(choice) -> void:
	var value := normalize_vote(choice)
	if _is_authority():
		_apply_vote(multiplayer.get_unique_id(), value)
	else:
		_request_vote.rpc_id(1, value)

## İstemci: tam durumu host'tan ister (heartbeat sürüm uyuşmazlığında).
func request_full_sync() -> void:
	if _is_authority():
		return
	_request_full_sync.rpc_id(1)

# --- Host tarafı: uygulama --------------------------------------------------

func _apply_government_proposal(peer_id: int, assignments: Dictionary) -> void:
	if CardManager.game_finished or phase != Phase.FORMING or peer_id != mandate_peer_id():
		return
	if CardManager.president != -1:
		assignments = assignments.duplicate()
		assignments[GovernmentPresets.POST_PM] = peer_id
	# 0.0.374: başbakan yardımcılığı seçilmez, her ortak otomatik alır.
	assignments = GovernmentPresets.with_deputies(assignments)
	if not _is_valid_assignment(assignments):
		return
	proposal_kind = KIND_GOVERNMENT
	proposal_peer_id = peer_id
	proposal_assignments = assignments.duplicate(true)
	if CardManager.president != -1:
		proposal_stage = STAGE_PARLIAMENT
		votes.clear()
		_resolve_proposal()
		return
	# Teklif sahibi kendi hükümetini oylamaz: oyu baştan EVET.
	votes = {peer_id: VOTE_YES}
	proposal_stage = STAGE_COALITION if not proposal_partner_ids().is_empty() else STAGE_PARLIAMENT
	_set_phase(Phase.VOTING)
	if _all_voted():
		_begin_resolution()
	else:
		_push_state()

## Her görev dolu olmalı ve sadece meclise girmiş partilere verilebilmeli.
## Teklif sahibi hükümette olmak zorunda.
func _is_valid_assignment(assignments: Dictionary) -> bool:
	var valid_voters := CardManager._group_profiles().keys() if CardManager.president != -1 else mandate_order.duplicate()
	var posts := 0
	for post_id in assignments.keys():
		if GovernmentPresets.is_deputy(String(post_id)):
			if not valid_voters.has(int(assignments[post_id])):
				return false
		else:
			posts += 1
	if posts != GovernmentPresets.POSTS.size():
		return false
	for post in GovernmentPresets.POSTS:
		var post_id: String = post["id"]
		if not assignments.has(post_id):
			return false
		if not valid_voters.has(int(assignments[post_id])):
			return false
	return _unique_values(assignments).has(mandate_peer_id())

## Oylama, sonuç önceden belli olsa bile HERKES oy verene (ya da süre
## dolana) kadar sürer — herkes tavrını ortaya koyabilsin diye.
func _apply_vote(peer_id: int, choice) -> void:
	if phase != Phase.VOTING:
		return
	if not eligible_voter_ids().has(peer_id):
		return
	if votes.has(peer_id):
		return  # oy değiştirilemez
	# Koalisyon görüşmesinde ortak ya EVET ya HAYIR der; çekimser olamaz.
	if is_coalition_stage() and normalize_vote(choice) == VOTE_ABSTAIN:
		return
	votes[peer_id] = normalize_vote(choice)
	if not _all_voted():
		_push_state()
	else:
		_begin_resolution()

## Herkes oy verdi: sonuç result_hold_seconds bekletilip açıklanır.
func _begin_resolution() -> void:
	if result_hold_seconds <= 0.0:
		_resolve_proposal()
	else:
		_resolving = true
		_resolve_left = result_hold_seconds
		_push_state()

## Herkes oy verdi, sonuç birazdan açıklanacak (bkz. result_hold_seconds).
func is_resolving() -> bool:
	return phase == Phase.VOTING and _resolving

func _all_voted() -> bool:
	for peer_id in eligible_voter_ids():
		if not votes.has(peer_id):
			return false
	return true

func _resolve_proposal() -> void:
	var kind := proposal_kind
	var proposer := proposal_peer_id
	var totals := vote_seat_totals()
	# 0.0.305: oyun sonu "Hayır Cephesi" ünvanı için HAYIR oyları sayılır.
	for voter in votes.keys():
		if normalize_vote(votes[voter]) == VOTE_NO:
			CardManager.stat_add(int(voter), "no_votes")

	if kind == KIND_LAW:
		# Çekimserler sayılmaz; EVET'in payı yasa geçiş oranını aşmalı (anayasayla değişir).
		var passed: bool = law_passes(totals.x, totals.y)
		var law_type := proposal_law
		var gov_ids := proposal_gov_ids.duplicate()
		var votes_copy := votes.duplicate()
		_clear_proposal()
		_set_phase(Phase.GOVERNING if has_government() else Phase.IDLE)
		last_resolution_reason = L.t("%s %s (EVET %d – HAYIR %d).") % [
			CardPresets.card_title(law_type), L.t("kabul edildi") if passed else L.t("reddedildi"), totals.x, totals.y]
		if passed:
			# Kabul edilen yasa getirene ciddi puan yazar; hükümetinki daha çok.
			var points: int = CardManager.law_pass_score(gov_ids.has(PartyManager.party_of(proposer)))
			scores[proposer] = score_of(proposer) + points
			last_resolution_reason += L.t(" %s +%d puan.") % [_party_name(proposer), points]
		# Kamuoyu sonuçları ÖNCE: fazın açılması ertelenmiş bir tur sonunu (ve
		# seçimi) tetikleyebilir, seçim bu sonuçları görmeli.
		CardManager.apply_law_result(proposer, law_type, votes_copy, passed, gov_ids)
		_push_state()
		if not _is_local_only():
			_notify_resolved.rpc(passed, kind, proposer)
		proposal_resolved.emit(passed, kind, proposer)
		return

	if kind == KIND_CONSTITUTION:
		var needed := constitution_threshold_seats()
		var const_passed: bool = totals.x >= needed
		var payload := proposal_assignments.duplicate()
		_clear_proposal()
		_set_phase(Phase.GOVERNING if has_government() else Phase.IDLE)
		last_resolution_reason = L.t("Anayasa değişikliği %s (EVET %d / gereken %d).") % [
			L.t("KABUL EDİLDİ") if const_passed else L.t("REDDEDİLDİ"), totals.x, needed]
		if const_passed:
			var remaining := CardManager.remaining_elections()
			MultiplayerManager.apply_constitution(payload)
			# Takvim son seçimden itibaren yeni aralıkla işlesin; kalan seçim sayısı korunur.
			CardManager.rebase_election_calendar(remaining)
			last_resolution_reason += L.t(" Yeni baraj %%%s, seçimler %s yılda bir, sayım: %s.") % [
				String.num(MultiplayerManager.election_threshold, 1), GameRules.years_text(MultiplayerManager.election_interval),
				ElectionModel.method_title(MultiplayerManager.seat_method)]
		_push_state()
		if not _is_local_only():
			_notify_resolved.rpc(const_passed, kind, proposer)
		proposal_resolved.emit(const_passed, kind, proposer)
		return

	if kind == KIND_EARLY:
		var early_passed: bool = totals.x > totals.y
		_clear_proposal()
		_set_phase(Phase.GOVERNING if has_government() else Phase.IDLE)
		last_resolution_reason = L.t("Erken seçim önergesi %s (EVET %d – HAYIR %d).") % [
			L.t("KABUL EDİLDİ") if early_passed else L.t("reddedildi"), totals.x, totals.y]
		if early_passed:
			CardManager.schedule_early_election()
			last_resolution_reason += L.t(" Dönem sonunda sandığa gidiliyor.")
		_push_state()
		if not _is_local_only():
			_notify_resolved.rpc(early_passed, kind, proposer)
		proposal_resolved.emit(early_passed, kind, proposer)
		return

	if kind == KIND_GOVERNMENT and proposal_stage == STAGE_COALITION:
		_resolve_coalition_stage()
		return

	# Salt çoğunluk = %50 + 1. Bu eşiği AŞAN "hayır" teklifi düşürür; oy
	# vermeyenler çekimser sayılır.
	# HAYIR, EVET'ten fazlaysa da teklif düşer (çekimserler sayılmaz):
	# azınlık hükümeti ancak çekimserlerin desteğiyle kurulabilir.
	var rejected: bool = totals.y * 2 > total_seats() or totals.y > totals.x
	var reason := L.t("Meclis çoğunluğu HAYIR dedi.") if totals.y * 2 > total_seats() \
		else (L.t("HAYIR oyları (%d) EVET'ten (%d) fazla.") % [totals.y, totals.x] if rejected else "")
	if kind == KIND_CENSURE:
		# Gensoru, EVET veren vekiller HAYIR verenlerden fazlaysa geçer (yasalardaki
		# gibi). Çekimser ve oy vermeyenler sayılmaz; eşitlikte hükümet görevde kalır.
		rejected = not (totals.x > totals.y)
	var accepted := not rejected

	if kind == KIND_GOVERNMENT:
		if accepted:
			government = proposal_assignments.duplicate(true)
			main_gov_peer_id = int(government.get(GovernmentPresets.POST_PM, -1))
			abandoned = false
			_clear_proposal()
			_set_phase(Phase.GOVERNING)
			formed_round = CardManager.round_number
			last_resolution_reason = L.t("%s hükümeti güvenoyu aldı.") % _party_name(main_gov_peer_id)
			if CardManager.president != -1:
				last_resolution_reason = L.t("Başkan kabineyi kurdu") + " · " + _party_name(main_gov_peer_id)
				# 0.0.380: protokoller bir sonraki seçim içindir; kabine kurulunca sıfırlanır.
				CardManager.reset_protocols()
			CardManager.start_approval()
			CardManager.on_government_formed(government_party_ids())
			# Koalisyon Kelebeği: birden fazla partili hükümette yer alan her parti.
			if government_party_ids().size() > 1:
				for pid in government_party_ids():
					CardManager.stat_add(int(pid), "coalitions")
			# 0.0.374: makam puanları kuruluşta değil, HER TUR BAŞINDA yazılır
			# (bkz. award_round_scores).
		else:
			last_resolution_reason = L.t("Hükümet teklifi reddedildi: ") + reason
			_fail_attempt()
	else: # KIND_CENSURE
		if accepted:
			# Hükümet düştü: kurma aşaması baştan başlar. Ortağı çekildiği için
			# tek başına kalıp düşen ana parti ağır puan kaybeder.
			var fall_note := L.t(" %s +%d puan.") % [_party_name(proposer), GameRules.CENSURE_PASS_SCORE]
			scores[proposer] = score_of(proposer) + GameRules.CENSURE_PASS_SCORE
			# 0.0.375: düşen hükümetin partileri tur puanları (makam dağılımı)
			# kadar puan kaybeder.
			var losses: Array = []
			for pid in government_party_ids():
				var lost := round_points_of(int(pid))
				if lost > 0:
					add_party_score(int(pid), -lost)
					losses.append("%s −%d" % [_party_name(int(pid)), lost])
			if not losses.is_empty():
				fall_note += L.t(" Düşen hükümet: %s puan.") % ", ".join(losses)
			if abandoned and government_party_ids().size() == 1 and main_gov_peer_id != -1:
				add_party_score(main_gov_peer_id, -GovernmentPresets.ABANDONED_FALL_PENALTY)
				fall_note += L.t(" Yalnız kalan %s −%d puan.") % [_party_name(main_gov_peer_id), GovernmentPresets.ABANDONED_FALL_PENALTY]
			abandoned = false
			government.clear()
			main_gov_peer_id = -1
			_build_mandate_order()
			mandate_index = 0
			attempts_used = 0
			coalition_refusals = {}
			_clear_proposal()
			_set_phase(Phase.FORMING if not mandate_order.is_empty() else Phase.IDLE)
			last_resolution_reason = L.t("Gensoru kabul edildi, hükümet düştü.") + fall_note
		else:
			_clear_proposal()
			_set_phase(Phase.GOVERNING)
			# Başarısız gensoru getiren partinin ulusal desteğine eksi yazar (puan tablosuna değil).
			CardManager.apply_censure_rejected(proposer)
			last_resolution_reason = L.t("Gensoru reddedildi, hükümet görevde. %s biraz seçmen kaybetti.") % _party_name(proposer)

	_push_state()
	if not _is_local_only():
		_notify_resolved.rpc(accepted, kind, proposer)
	proposal_resolved.emit(accepted, kind, proposer)

## 1. aşama (koalisyon görüşmesi) bitti: ortakların hepsi EVET dediyse teklif
## meclis oylamasına geçer; biri bile EVET demezse teklif hakkı yanar.
## Ret kaydı: {"count": kaç kez, "offered": son reddedilen teklifin makam puanı}.
func note_coalition_refusal(founder: int, partner: int, offered: int = 0) -> void:
	var refusals: Dictionary = coalition_refusals.get(founder, {})
	var entry: Dictionary = refusals.get(partner, {"count": 0, "offered": 0})
	refusals[partner] = {"count": int(entry.get("count", 0)) + 1, "offered": maxi(offered, int(entry.get("offered", 0)))}
	coalition_refusals[founder] = refusals

## Bu partinin, kuranın tekliflerini bu süreçte kaç kez reddettiği.
func coalition_refusals_of(founder: int, partner: int) -> int:
	return int(((coalition_refusals.get(founder, {}) as Dictionary).get(partner, {}) as Dictionary).get("count", 0))

## Bu partinin reddettiği en yüksek teklifin makam puanı (yoksa 0).
func coalition_refused_offer(founder: int, partner: int) -> int:
	return int(((coalition_refusals.get(founder, {}) as Dictionary).get(partner, {}) as Dictionary).get("offered", 0))

func _resolve_coalition_stage() -> void:
	var proposer := proposal_peer_id
	for member in eligible_voter_ids():
		if int(votes.get(member, VOTE_ABSTAIN)) != VOTE_YES:
			var partner := PartyManager.party_of(int(member))
			var offered := 0
			for post in proposal_assignments.keys():
				if PartyManager.party_of(int(proposal_assignments[post])) == partner:
					offered += GovernmentPresets.post_points(String(post))
			note_coalition_refusal(PartyManager.party_of(proposer), partner, offered)
			last_resolution_reason = L.t("Koalisyon görüşmesi başarısız: %s ortak olmayı kabul etmedi%s.") % [_party_name(partner),
				"" if int(member) == partner else L.t(" (genel başkan yardımcısı HAYIR dedi)")]
			_fail_attempt()
			_push_state()
			if not _is_local_only():
				_notify_resolved.rpc(false, KIND_GOVERNMENT, proposer)
			proposal_resolved.emit(false, KIND_GOVERNMENT, proposer)
			return
	proposal_stage = STAGE_PARLIAMENT
	_set_phase(Phase.VOTING)  # meclis oylamasına tam süre
	last_resolution_reason = L.t("Ortaklar anlaştı: %s hükümeti meclis oylamasında.") % _party_name(proposer)
	var text := last_resolution_reason
	if _all_voted():
		_begin_resolution()
	else:
		_push_state()
	if not _is_local_only():
		_notify_coalition.rpc(text)
	coalition_changed.emit(text)

## Parti anahtarı değişti (genel başkan değişti): hükümet ve teklif kayıtları
## yeni anahtara taşınır. Oylar oyuncu tabanlı olduğu için dokunulmaz.
func rekey_party(old_id: int, new_id: int) -> void:
	if CardManager.president == old_id:
		CardManager.president = new_id
	var finalist := CardManager.finalists.find(old_id)
	if finalist != -1:
		CardManager.finalists[finalist] = new_id
	if CardManager.presidential_result.has(old_id):
		CardManager.presidential_result[new_id] = CardManager.presidential_result[old_id]
		CardManager.presidential_result.erase(old_id)
	CardManager.rekey_protocols(old_id, new_id)
	for post_id in government.keys():
		if int(government[post_id]) == old_id:
			government[post_id] = new_id
	for post_id in proposal_assignments.keys():
		if proposal_kind == KIND_GOVERNMENT and int(proposal_assignments[post_id]) == old_id:
			proposal_assignments[post_id] = new_id
	if main_gov_peer_id == old_id:
		main_gov_peer_id = new_id
	var i := mandate_order.find(old_id)
	if i != -1:
		mandate_order[i] = new_id
	var j := proposal_gov_ids.find(old_id)
	if j != -1:
		proposal_gov_ids[j] = new_id
	if proposal_kind == KIND_GOVERNMENT and proposal_peer_id == old_id:
		proposal_peer_id = new_id
	government = GovernmentPresets.with_deputies(government)
	if proposal_kind == KIND_GOVERNMENT:
		proposal_assignments = GovernmentPresets.with_deputies(proposal_assignments)

## PARTİLER BİRLEŞTİ: old_id'nin görevleri ve görev sırası new_id'ye geçer
## (puanlar siyasetçiye ait olduğu için taşınmaz).
func absorb_party(old_id: int, new_id: int) -> void:
	if not _is_authority():
		return
	for post_id in government.keys():
		if int(government[post_id]) == old_id:
			government[post_id] = new_id
	government = GovernmentPresets.with_deputies(government)
	if main_gov_peer_id == old_id:
		main_gov_peer_id = new_id
	proposal_gov_ids.erase(old_id)
	var idx := mandate_order.find(old_id)
	if idx != -1:
		mandate_order.remove_at(idx)
		if idx < mandate_index:
			mandate_index -= 1
	if phase == Phase.VOTING and proposal_kind == KIND_GOVERNMENT and proposal_assignments.values().has(old_id):
		_clear_proposal()
		_set_phase(Phase.FORMING if mandate_index < mandate_order.size() else Phase.IDLE)
		last_resolution_reason = L.t("Partiler birleştiği için hükümet teklifi düştü.")
	_push_state()

## PARTİ FESHEDİLDİ (vekilleri zaten dağıtıldı). Hükümetteyse hükümet azınlığa
## düşer ama DÜŞMEZ: başbakanlık partisiyse başbakanlık en büyük ortağa geçer;
## ortağı yoksa hükümet düşer. Dönüş: olay metnine eklenecek not.
func party_dissolved(pid: int) -> String:
	if not _is_authority():
		return ""
	var note := ""
	if government.values().has(pid):
		var partners := government_party_ids()
		partners.erase(pid)
		if main_gov_peer_id == pid and not partners.is_empty():
			partners.sort_custom(func(a, b): return seats_of(a) > seats_of(b) or (seats_of(a) == seats_of(b) and a < b))
			var new_main := int(partners[0])
			for post_id in government.keys():
				if int(government[post_id]) == pid:
					government[post_id] = new_main
			main_gov_peer_id = new_main
			government = GovernmentPresets.with_deputies(government)
			note = L.t(" Başbakanlık %s'ye geçti; hükümet azınlıkta.") % _party_name(new_main)
		elif main_gov_peer_id != pid:
			for post_id in government.keys():
				if int(government[post_id]) == pid:
					government[post_id] = main_gov_peer_id
			government = GovernmentPresets.with_deputies(government)
			note = L.t(" Görevleri %s'ye geçti.") % _party_name(main_gov_peer_id)
			if not has_majority():
				note += L.t(" Hükümet salt çoğunluğu kaybetti.")
		else:
			note = L.t(" Hükümet düştü.")
	remove_player(pid)
	return note

func remove_player(peer_id: int) -> void:
	if not _is_authority():
		return
	if CardManager.president == peer_id:
		CardManager.president = -1
		government.clear()
		main_gov_peer_id = -1
		mandate_order.clear()
		_clear_proposal()
		_set_phase(Phase.IDLE)
		_push_state()
		return
	votes.erase(peer_id)
	proposal_gov_ids.erase(peer_id)

	# 1) Başbakanlığı tutan parti ayrıldıysa hükümet düşer; diğer görevleri
	#    ana iktidar partisine devredilir.
	if government.values().has(peer_id):
		if main_gov_peer_id == peer_id:
			government.clear()
			main_gov_peer_id = -1
			_clear_proposal()
			_build_mandate_order()
			mandate_index = 0
			attempts_used = 0
			last_resolution_reason = L.t("%s ayrıldı, hükümet düştü.") % _party_name(peer_id)
			_set_phase(Phase.FORMING if not mandate_order.is_empty() else Phase.IDLE)
			_push_state()
			return
		for post_id in government.keys():
			if int(government[post_id]) == peer_id:
				government[post_id] = main_gov_peer_id
		government = GovernmentPresets.with_deputies(government)

	# 2) Görev sırası.
	var idx := mandate_order.find(peer_id)
	if idx != -1:
		mandate_order.remove_at(idx)
		if idx < mandate_index:
			mandate_index -= 1
		elif idx == mandate_index:
			attempts_used = 0
			if phase == Phase.FORMING:
				_set_phase(Phase.FORMING)  # yeni görevliye tam süre

	# 3) Açık teklif.
	if phase == Phase.VOTING:
		var broken := proposal_peer_id == peer_id \
			or (proposal_kind == KIND_GOVERNMENT and proposal_assignments.values().has(peer_id))
		if broken:
			var was_government := proposal_kind == KIND_GOVERNMENT
			_clear_proposal()
			if was_government:
				_set_phase(Phase.FORMING if mandate_index < mandate_order.size() else Phase.IDLE)
			else:
				_set_phase(Phase.GOVERNING if has_government() else Phase.IDLE)
			last_resolution_reason = L.t("%s ayrıldığı için teklif düştü.") % _party_name(peer_id)
		elif _all_voted():
			_resolve_proposal()
			return
	elif phase == Phase.FORMING and mandate_index >= mandate_order.size():
		_set_phase(Phase.IDLE)

	_push_state()

# --- Senkronizasyon ---------------------------------------------------------

func _pack_state() -> Dictionary:
	return {
		"version": state_version,
		"phase": phase,
		"mandate_order": mandate_order,
		"mandate_index": mandate_index,
		"attempts_used": attempts_used,
		"coalition_refusals": coalition_refusals,
		"proposal_kind": proposal_kind,
		"proposal_peer_id": proposal_peer_id,
		"proposal_assignments": proposal_assignments,
		"proposal_law": proposal_law,
		"proposal_gov_ids": proposal_gov_ids,
		"proposal_stage": proposal_stage,
		"votes": votes,
		"government": government,
		"main_gov_peer_id": main_gov_peer_id,
		"scores": scores,
		"phase_time_left": _phase_time_left,
		"reason": last_resolution_reason,
		"abandoned": abandoned,
		"resolving": _resolving,
	}

## Host tarafı: durumu herkese yayınlar VE kendi sinyallerini doğrudan atar.
## Tur akışını engelleyen bir aşamadan çıkıldıysa CardManager'a haber verir.
func _push_state() -> void:
	state_version += 1
	if not _is_local_only():
		_sync_state.rpc(_pack_state())
	_emit_all()
	var blocked := phase == Phase.FORMING or phase == Phase.VOTING
	var was_blocked := _last_blocked
	var was_vote := _last_block_was_vote
	_last_blocked = blocked
	if blocked:
		_last_block_was_vote = phase == Phase.VOTING
	if was_blocked and not blocked:
		CardManager.on_block_state_changed(was_vote)

func _emit_all() -> void:
	phase_changed.emit()
	government_changed.emit()
	proposal_changed.emit()
	scores_changed.emit()

@rpc("any_peer", "reliable")
func _request_government_proposal(assignments: Dictionary) -> void:
	if not MultiplayerManager.is_host:
		return
	_apply_government_proposal(multiplayer.get_remote_sender_id(), assignments)

@rpc("any_peer", "reliable")
func _request_vote(choice: int) -> void:
	if not MultiplayerManager.is_host:
		return
	_apply_vote(multiplayer.get_remote_sender_id(), choice)

@rpc("any_peer", "reliable")
func _request_full_sync() -> void:
	if not MultiplayerManager.is_host:
		return
	_sync_state.rpc_id(multiplayer.get_remote_sender_id(), _pack_state())

@rpc("authority", "reliable")
func _sync_state(state: Dictionary) -> void:
	state_version = int(state["version"])
	phase = int(state["phase"])
	mandate_order = state["mandate_order"]
	mandate_index = int(state["mandate_index"])
	attempts_used = int(state["attempts_used"])
	coalition_refusals = {}
	# JSON kaydında anahtarlar metne döner: geri sayıya çevrilir.
	var refusals: Dictionary = state.get("coalition_refusals", {})
	for founder in refusals.keys():
		var inner := {}
		for partner in (refusals[founder] as Dictionary).keys():
			var entry: Dictionary = refusals[founder][partner]
			inner[int(partner)] = {"count": int(entry.get("count", 0)), "offered": int(entry.get("offered", 0))}
		coalition_refusals[int(founder)] = inner
	proposal_kind = str(state["proposal_kind"])
	proposal_peer_id = int(state["proposal_peer_id"])
	proposal_assignments = state["proposal_assignments"]
	proposal_law = str(state["proposal_law"])
	proposal_gov_ids = state["proposal_gov_ids"]
	proposal_stage = int(state.get("proposal_stage", 0))
	votes = state["votes"]
	government = state["government"]
	main_gov_peer_id = int(state["main_gov_peer_id"])
	scores = state["scores"]
	_phase_deadline_ms = Time.get_ticks_msec() + int(float(state["phase_time_left"]) * 1000.0)
	last_resolution_reason = str(state["reason"])
	abandoned = bool(state.get("abandoned", false))
	_resolving = bool(state.get("resolving", false))
	_emit_all()

@rpc("authority", "reliable")
func _notify_resolved(accepted: bool, kind: String, proposer_id: int) -> void:
	proposal_resolved.emit(accepted, kind, proposer_id)

## Yeni oyun başlarken host çağırır.
func reset() -> void:
	formed_round = 0
	censure_round = 0
	if not _is_authority():
		return
	_set_phase(Phase.IDLE)
	mandate_order = []
	mandate_index = 0
	attempts_used = 0
	government = {}
	main_gov_peer_id = -1
	scores = {}
	last_resolution_reason = ""
	abandoned = false
	_last_blocked = false
	_clear_proposal()
	_push_state()
