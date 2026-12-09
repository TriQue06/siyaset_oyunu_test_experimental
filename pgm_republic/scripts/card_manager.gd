extends Node
## Autoload. Kart envanteri, oynama sırası, PARA ve hamleler, tur/seçim döngüsü,
## seçim sonuçları, İLLERİN SEÇMEN PROFİLİ, AKTİVİTE (il puanı
## + il başkanlığı), oyuncuya
## özel istihbarat (anket/gözcü) ve oyun sonu. Host yetkili: host-olmayan
## istemcinin isteği önce host'a "any_peer" RPC ile gider, host doğrulayıp
## uygular ve herkese yayınlar.
##
## TUR AKIŞI (bir oyuncunun sırası):
##   a) KART OYNA: elden saklanabilir bir kart oyna (kartların bedeli yok).
##   b) YASA TASARLA (GameRules.LAW_FUNDS_COST): meclise yasa sun; meclis yoksa
##      oylamasız SEÇİM VAADİ olur.
##   c) TEŞKİLATLANMA (GameRules.ORG_FUNDS_COST): bir ilde teşkilat kur / geliştir
##      (oy bonusu + seviyeye göre anket).
##   d) PAS: hamle yapmadan geç, +GameRules.FUNDS_PASS_BONUS para.
##   KART: sıra başında Temel Paket ele girer (bkz. TUR AKIŞI); kart oynamak sınırsız. Her seçimden sonra herkese Güçlü Paket.
##   Tur otomatik geçmez: oyuncu "Turu Bitir"e basar ya da süre dolar.
##   GameRules.TURN_TIMEOUT dolarsa otomatik pas geçilir (bağış kampanyası yok).
##   Hükümet kurulurken / meclis oylarken tur DURUR (is_turn_blocked).
##
## TUR SONU (herkes birer kez oynayınca) — bkz. GameRules
##   - (para geliri tur sonunda değil, her oyuncunun sırası geldiğinde verilir),
##   - (makam puanları hükümet kurulurken yazılır),
##   - il/ulusal puanlar sıfıra doğru söner (il başkanlığı sönmez),
##   - son tursa oyun biter; seçim turuysa (ya da hükümet kurulamadıysa
##     ERKEN SEÇİM) seçim yapılır ve hükümet kurma aşaması başlar,
##   - tur sonu bir oylamanın ortasına denk gelirse oylama bitene kadar ertelenir.
##
## AÇIK BİLGİ: illerin seçmen grubu dağılımı herkese açıktır. GİZLİ BİLGİ:
## anket sonuçları ağ üzerinden herkese gönderilen durumun içindedir; sadece
## ARAYÜZ ilgili oyuncuya gösterir.
##
## AĞ SENKRONU
##   Host her yetkili değişiklikte TÜM durumu bir "olay" ile birlikte yayınlar
##   (_receive_state) ve state_version'ı artırır. İl bazlı seçim sonuçları büyük
##   olduğu için sadece değiştiklerinde pakete eklenir. Host ayrıca
##   HEARTBEAT_INTERVAL'de bir sadece sürüm numaralarını yollar; sürümü farklı
##   olan istemci (bir mesajı kaçırmışsa) tam durumu kendisi ister.

signal inventories_updated
signal turn_order_updated
signal turn_changed(peer_id: int)
## Sadece animasyon için: state güncellenmeden HEMEN ÖNCE yayınlanır
## (my_inventory() hâlâ ESKİ eli verir).
signal card_drawn(peer_id: int, card_type: String)
## HERKESİN ekranında animasyon için: state güncellenmeden HEMEN ÖNCE yayınlanır.
signal card_played(peer_id: int, card_type: String)
## Seçimsiz bir tur bitti.
signal round_advanced
## Seçim yapıldı (last_vote_shares / last_seats / last_province_results güncel).
signal election_completed
## Milletvekili dağılımı seçim DIŞI bir sebeple değişti (vekil çalma, ayrılan oyuncu).
signal seats_changed
## Güç puanları değişti (miting, yatırım, yasa, karalama, sönme...).
signal opinion_changed
## Herkesin görmesi gereken bir olay oldu.
signal opinion_event(text: String)
## Oyun bitti (bkz. final_ranking, game_end_reason).
signal game_over
## OLAY LOGU: yeni bir kayıt eklendi (bkz. event_log). Oyun ekranının sol
## panelindeki log bunu dinler.
signal event_logged(entry: Dictionary)
## SUNUM: her olay (host'ta ve istemcide) uygulandıktan SONRA bir kez; sürüm
## numarası olayın kimliğidir (EventFx aynı olayı iki kez oynatmaz).
signal event_presented(event: Dictionary, version: int)
## Bu istemcinin açtığı paket (envanter güncellenmeden ÖNCE gelir: ekran
## yeni kartları eline tek tek, animasyonla ekleyebilsin).
signal pack_opened(event: Dictionary)
## EKONOMİ OLAYI (herkeste): {"kind": "tax", "from", "to"} vergi değişti,
## {"kind": "invest", "peer_id", "province", "cost", "before", "after"} hazineden
## yatırım, {"kind": "round", "revenue"} tur sonu geliri. Arayüz bununla
## hazine/gösterge animasyonlarını oynatır (değerler zaten durumda).
signal economy_event(data: Dictionary)
## Kabine toplantısının durumu değişti (bkz. cabinet).
signal cabinet_changed

const MAX_HAND_SIZE := 7  # 0.0.328: kart (paketler ayrı sayılır)
const MAX_PACKS := 3  # 0.0.356: açılmamış paket
## Olay logunda tutulan en fazla kayıt.
const EVENT_LOG_LIMIT := 80
const HEARTBEAT_INTERVAL := 5.0
## İl başına saklanan son olay sayısı (il detay panelinde gösterilir).
const PROVINCE_EVENT_LIMIT := 6



## Meclis: haritadaki bölgelerin vekilleri (ProvinceLayout.PROVINCE_SEATS)
## + ulusal liste. Harita yüklenince yeniden hesaplanır.
var TOTAL_SEATS := 500

# peer_id -> Array[String] (her biri CardPresets.CARD_TYPES'tan biri)
var inventories: Dictionary = {}
# Array[int]: oynama sırasına göre peer_id'ler.
var turn_order: Array = []
# turn_order içindeki index; sırası gelen oyuncu turn_order[current_turn_index].
var current_turn_index: int = 0
## Elin başında dağıtılan kart, bir sonraki state olayına iliştirilmek üzere
## burada bekler: {"peer_id": int, "card": String}. İstemciler bunu görüp
## kart dağıtma animasyonunu oynatır.
var _pending_dealt: Dictionary = {}
## Oyuncunun en son yasa sunduğu tur: peer_id -> round_number (turda 1 yasa).
var law_rounds: Dictionary = {}
## 0.0.185: yasa hakları AYRI: grup yasası (law_rounds), vergi yasası ve
## anayasa değişikliği her biri dönemde bir; aynı turda üçü de sunulabilir.
var tax_rounds: Dictionary = {}
var constitution_rounds: Dictionary = {}
## Popülizm bonusu: peer_id -> bittiği tur (o turdan önceki son tura kadar sürer).
var populism: Dictionary = {}
## KARIŞIKLIK (GİZLİ, sadece host; oyunculara hiç gösterilmez): peer_id -> puan.
## Kaset ve iç karışıklık kartları büyütür; olumlu hamleler ve zaman söndürür.
var turmoil: Dictionary = {}
## ERKEN SEÇİM önergesi bedelsiz (0.0.182): parti başına bir seçim aralığında
## (GameRules.ELECTION_INTERVAL tur) bir önerge. parti -> önerge turu.
var early_requests: Dictionary = {}
## Önceki seçimin oy oranları.
var previous_vote_shares: Dictionary = {}
## MİTİNG YORGUNLUĞU (azalan getiri): parti -> {grup -> birikmiş kazanç}.
## Her tur sonunda PublicOpinion.MITING_FATIGUE_DECAY ile söner.
var miting_fatigue: Dictionary = {}
## Son seçim anındaki grup yakınlıkları: parti -> {grup -> değer} (arayüzde
## "son seçimden beri" değişimi göstermek için).
var election_groups: Dictionary = {}
## SİYASİ KRİZ (0.0.259; eskiden "gündem"): {"type": "kriz_<grup>", "until":
## bittiği tur} (boş = kriz yok). Eski kayıtlardaki "gundem_<grup>" de okunur.
var agenda: Dictionary = {}
## KRİZ: {"type": "kriz_<grup>", "until": tur}. Gündemle birlikte açılır.
var crisis: Dictionary = {}
## ANKET KARTI (0.0.272): peer -> {"round", "parties": {pid: {"percent", "seats"}}}.
## Çekildiği anın görüntüsü (değişmez); seçimde sıfırlanır. Yalnız sahibi görür.
var polls: Dictionary = {}
var _crisis_rng := RandomNumberGenerator.new()
## Sadece host: gündem çiftlerinin sırası (her turda karıştırılır).
var _agenda_pairs: Array = []
var _last_agenda_pair: String = ""
## peer_id -> int: son seçimde ulusal listeden kazanılan vekil.
var national_list: Dictionary = {}

## Şu an oynanan tur (1'den başlar).
var round_number: int = 1
## Son seçimin yapıldığı tur (0 = henüz seçim yok) ve erken seçim olup olmadığı.
var last_election_round: int = 0
## Bu oyunda yapılmış seçim sayısı (kart pazarı zammı için, 0.0.329).
var elections_held: int = 0
var last_election_was_early: bool = false
# peer_id -> float (yüzde, toplamı 100). Son seçimin sonucu.
var last_vote_shares: Dictionary = {}
## GENEL BAŞKAN GÜVENİLİRLİĞİ: peer_id -> 0..CREDIBILITY_MAX. Parti bir önceki
## seçime göre oy kaybederse düşer. ŞİMDİLİK HİÇBİR ETKİSİ YOK; ileride genel
## başkan değişimi gibi olaylar buna bağlanacak.
var credibility: Dictionary = {}
## Bu dönemin oyun müziği (AudioManager.GAME_TRACKS); oyun başında ve her
## seçimden sonra rastgele seçilir, herkes aynısını duyar.
var music_track: String = "game"
const CREDIBILITY_MAX := 100.0
const CREDIBILITY_START := 100.0
## Oy kaybında düşüş: sabit + kaybedilen her yüzde puanı başına.
const CREDIBILITY_DROP_BASE := 5.0
const CREDIBILITY_DROP_PER_POINT := 2.0
# peer_id -> int. Son seçimden bu yana (vekil çalma dahil) milletvekili dağılımı.
var last_seats: Dictionary = {}
# province_id -> { peer_id -> {"percent": float, "seats": int} }
var last_province_results: Dictionary = {}
# Son seçimde barajı geçen peer_id'ler.
var passed_threshold: Array = []
## peer_id -> int: son seçimde kazanılan vekil (vekil momentumu bununla ölçülür).
var election_seats: Dictionary = {}
## Meclis erken seçim önergesini kabul etti: bu dönemin sonunda sandık kurulur.
var early_election_pending: bool = false
## Seçim takviminin çıpası (erken seçimden sonra kayar; 0 = varsayılan).
var election_anchor: int = 0
## Erken seçimden sonra takvim TAMAMEN kayar: kalan seçim sayısı korunur, son
## seçim de aralık kadar ileri gider (oyun uzar). 0 = lobi ayarındaki uzunluk.
var max_rounds_override: int = 0
## Son seçimin girdileri (sadece host/yerel; denge analizi için, senkronlanmaz).
var last_election_inputs: Dictionary = {}

## GÜÇ (bkz. PublicOpinion)
# peer_id -> float
var _secret_news: Array = []
# province_id -> { peer_id -> float }  — sönen il puanı (aktivitenin bir parçası)
# province_id -> Array[{"round": int, "text": String}] (en yeni sonda)
var province_events: Dictionary = {}
## İL SEÇMEN PROFİLLERİ (oyun başında üretilir, DEĞİŞMEZ):
## province_id -> {çift_id: ilk grubun yüzdesi (tam sayı)} (bkz. VoterGroups).
var province_profiles: Dictionary = {}
## province_id -> { peer_id -> seviye (1..GameRules.ORG_MAX_LEVEL) }
var organizations: Dictionary = {}
## peer_id -> int
var funds: Dictionary = {}
## EKONOMİ (bkz. Economy): vergi kademesi, hissedilen vergi baskısı, ekonomi
## endeksi, yatırım ivmesi, DEVLET HAZİNESİ, bekleyen yatırım dilimleri.
var economy: Dictionary = Economy.start_state()
## AFET (bkz. Disaster): {"active": {} ya da {"id", "kind", "provinces",
## "round", "aid": {parti: toplam milyon ¤}},
## "next_id"}.
var disaster: Dictionary = {}
## HÜKÜMET ONAYI (bkz. PublicOpinion.APPROVAL_*): {"value", "delta", "history",
## "pending": [{"text", "amount"}]}. Hükümet kurulunca start_approval başlatır.
var approval: Dictionary = {}
## KABİNE (0.0.379, bkz. CabinetFiles): sıra başbakana gelince hükümet
## partilerinin bakanlıkları dosya hazırlar; ortaklar hangilerini başbakana
## göndereceğini seçer, başbakan kendi dosyalarını çıkarır, sonra gelenleri
## onaylar ya da reddeder; tur o sırada durur. Herkese gider:
## {"round", "stage": "draft" / "decide" / "reveal", "left", "files": [{"ministry",
## "file", "party", "step": draft / sent / kept, "decision": "" / approve /
## reject / timeout}], "parties", "head"}.
var cabinet: Dictionary = {}
## Son toplantının dosyaları (tutanak): {"round", "files"}.
var last_cabinet: Dictionary = {}
## Her bakanlığın son dosyası ve son dosya getirdiği tur: {"last", "used"}.
var cabinet_deck: Dictionary = {}
## YATIRIM İSTEKLERİ: province_id -> {"amount": milyon ¤, "done": bool}. Tur
## sonunda karşılanmayanlar cezalandırılır, sonra yeni tur için yenileri seçilir.
var invest_requests: Dictionary = {}
## Tur başında çıkan afetin gazete bilgisi (sonraki _push_state olaya ekler).
var _pending_disaster_fx: Dictionary = {}
## TUR OLAYI (0.0.321, host): her tur başında tek zar — 1/3 hiçbir şey, 1/3
## AFET, 1/3 SİYASİ KRİZ (bir seçmen grubunu hedefler). İkisi aynı turda olmaz.
## Seçimden hemen sonraki tur afetsizdir (seçim gecesi haberleri arasında
## kayboluyordu): o tur yarı yarıya kriz ya da hiçbir şey.
var _crisis_due := false
## Tur sonu ekonomi olayı: bir sonraki durum yayınına iliştirilir.
var _pending_econ: Dictionary = {}

var game_finished: bool = false
## [{peer_id, name, leader, color, score, seats}], kazanan başta.
var final_ranking: Array = []
var game_end_reason: String = ""

var state_version: int = 0
## OLAY LOGU (her cihaz kendi tutar, ağda gitmez; sahne değişse de kalır):
## Array[{"text", "peer_id", "province", "kind", "round"}]. En yeni sonda.
var event_log: Array = []
## OYUN GÜNLÜĞÜ (0.0.227): bütün olaylar (gizli türler dahil) ve seçim sonuçları;
## ESC menüsündeki "LOG İNDİR" bunu dosyaya yazar (bkz. GameLog).
var full_log: PackedStringArray = PackedStringArray()
## Testler için: 0 değilse init_game her seferinde bu tohumla aynı haritayı kurar.
var fixed_map_seed: int = 0

# Seçim hesabına giren iller ve koltuk sayıları (yetkili kaynak GameMap).
var _province_ids: Array = []
var _province_seat_counts: Dictionary = {}

var _turn_time_left: float = GameRules.TURN_TIMEOUT
var _turn_deadline_ms: int = 0
## Son durumla gelen kalan süre (oylama gibi engellerde sayaç bunda durur).
var _turn_time_synced: float = GameRules.TURN_TIMEOUT
var _round_end_pending: bool = false
## SEÇİM GECESİ BEKLEMESİ (0.0.389): seçim gecesi yayını herkesin ekranında
## oynarken tur DURUR (sayaç akmaz, botlar hamle / yasa / önerge yapmaz).
## Eskiden yalnız meclis sisteminde "hükümet kuruluyor" aşaması turu
## durduruyordu; başkanlık sisteminde kabine anında kurulduğu için sıra
## süresi yayın boyunca yanıyor, botlar yayın sürerken oylama açıyordu.
## Host: kalan saniye; istemci: bitiş anı (ms).
var election_hold_left: float = 0.0
## Sınama betiklerinde (özel SceneTree, sanal saat) bekleme kapalıdır; açıkça
## sınamak isteyen test true yapar (bkz. tools/smoke_test_election_hold.gd).
var election_hold_enabled := true
var _election_hold_until_ms: int = 0
## Son turun seçimi yapıldı: hükümet kurulunca (ya da kurulamayınca) oyun biter.
## BAŞKANLIK SİSTEMİ: anayasa / lobi seçimi bir sonraki genel seçimde uygulanır.
## BAŞKANLIK PROTOKOLLERİ (0.0.377): partiler seçimden önce (ve seçimler
## arasında her an, sıra beklemeden) PROTOKOL kurar. Protokolün sahibi başkan
## adayıdır; başka partilere kabinesinden makam (bakanlık) teklif eder. Teklifi
## kabul eden parti protokole girer: başkan yardımcısı olur (otomatik), teklif
## edilen bakanlıkları alır ve seçimde tabanının TAMAMI adaya gider.
##   - Sahip, ortaklara verdiği makamları geri alamaz; yalnız kendi elindeki
##     makamları ortaklara ya da yeni teklif ettiği partilere verebilir.
##   - Ortak protokolden her an çekilebilir: makamları sahibine döner. 0.0.380:
##     ortağa başka protokolden teklif gelebilir; kabul ederse oraya geçer.
##   - Bir parti tek protokolde olur. Ortağı olan sahip başka protokole giremez.
##   - Protokolde olmayan her parti kendi adayıdır.
##   - Başkan seçilince protokolün kabinesi kendiliğinden göreve başlar (hükümet
##     kurma ekranı yok). 0.0.380: kabine kurulunca BÜTÜN PROTOKOLLER SIFIRLANIR;
##     protokol hep BİR SONRAKİ seçimin kabinesidir, görevdeki hükümeti değiştirmez
##     (hükümetten ayrılmak ayrı: Hükümet panelindeki düğme).
signal runoff_completed
var president := -1
## sahip parti -> {"members": {parti: [makam]}, "offers": {parti: [makam]},
## "declined": {parti: tur}} (bkz. yukarı).
var protocols := {}
var finalists: Array = []
var nominations_reopened := false
var presidential_result := {}
## Son başkanlık sayımının özeti (seçim gecesi bunu canlandırır): kind
## "first" / "runoff", candidates, endorsements, transfer (parti -> {aday:
## oyunun aktarılan oranı}), boost (parti -> başkanlık çarpanı), result,
## winner, finalists, reopened.
var presidential_night := {}
## Bu istemcide açılacak seçim gecesinin türü (eşlenmez): "full" vekil
## (+ başkanlık), "runoff" yalnız başkanlık.
var election_night_mode := "full"
## BAŞKANLIK OYU (0.0.377): kişiye oy verilir; büyük partiler biraz daha çok,
## küçükler biraz daha az alır. Partinin oyu pay^PRES_BOOST_EXP ile ağırlanır
## (ör. %30 / %10 partiler arasında fark 3 kat yerine ~3,7 kat).
const PRES_BOOST_EXP := 0.2

## Başkanlık sistemi şu an yürürlükte mi (ya da bir sonraki seçimde mi)?
func presidential_system() -> bool:
	return president != -1 or presidential_ballot()

## Protokol işlemi neden yapılamıyor ("" = yapılabilir). Sıra gerekmez.
func candidate_block_reason(pid: int) -> String:
	if not presidential_system():
		return L.t("Başkanlık seçimi yok.")
	if game_finished:
		return L.t("Oyun bitti.")
	if is_party_member(pid):
		return L.t("Kararı partinin genel başkanı verir.")
	if not _group_profiles().has(party_of(pid)):
		return L.t("Partin seçime katılmıyor.")
	return ""

func presidential_ballot() -> bool:
	return nominations_reopened or not finalists.is_empty() or int(MultiplayerManager.world_settings.get("presidential", 0)) == 1

## Yarışan adaylar: protokolde ortak olmayan her parti (ikinci turda finalistler).
func candidates() -> Array:
	if not finalists.is_empty():
		return finalists.filter(func(pid): return _group_profiles().has(pid))
	return _group_profiles().keys().filter(func(pid): return protocol_owner_of(int(pid)) == -1)

## Partinin oyunu verdiği aday: kendisi, protokol sahibi ya da -1 (tarafsız:
## ikinci turda elenen aday ve onun ortakları).
func endorsement(pid: int) -> int:
	if finalists.has(pid):
		return pid
	var owner := protocol_owner_of(pid)
	var choice := owner if owner != -1 else pid
	return choice if candidates().has(choice) else -1

# --- Protokol sorguları ---------------------------------------------------------

func _protocol_entry(owner: int) -> Dictionary:
	return protocols.get(owner, {"members": {}, "offers": {}, "declined": {}})

## Partinin ortak olduğu protokolün sahibi (-1: kimsenin ortağı değil).
func protocol_owner_of(pid: int) -> int:
	for owner in protocols:
		if (protocols[owner].get("members", {}) as Dictionary).has(pid):
			return int(owner)
	return -1

## Protokol sahibinin ortakları: parti -> [makam].
func protocol_members(owner: int) -> Dictionary:
	return _protocol_entry(owner).get("members", {})

## Sahibin bekleyen teklifleri: parti -> [makam].
func protocol_offers(owner: int) -> Dictionary:
	return _protocol_entry(owner).get("offers", {})

## Partiye gelen bekleyen teklifler: [{"owner", "posts"}], sahibin gücüne göre.
func protocol_offers_to(pid: int) -> Array:
	var out: Array = []
	for owner in protocols:
		var offers: Dictionary = protocols[owner].get("offers", {})
		if offers.has(pid):
			out.append({"owner": int(owner), "posts": (offers[pid] as Array).duplicate()})
	out.sort_custom(func(a, b): return protocol_bloc_share(int(a["owner"])) > protocol_bloc_share(int(b["owner"])))
	return out

## Sahibin elinde kalan (ortaklara verilmemiş, teklif edilmemiş) bakanlıklar.
func protocol_free_posts(owner: int) -> Array:
	var used := {}
	var entry := _protocol_entry(owner)
	for bucket in ["members", "offers"]:
		var map: Dictionary = entry.get(bucket, {})
		for pid in map:
			for post in map[pid]:
				used[String(post)] = true
	var out: Array = []
	for post in GovernmentPresets.post_ids():
		if post != GovernmentPresets.POST_PM and not used.has(String(post)):
			out.append(post)
	return out

## Protokol kazanırsa göreve başlayacak kabine (yardımcılar dahil).
func protocol_cabinet(owner: int) -> Dictionary:
	var out := {}
	for post in GovernmentPresets.post_ids():
		out[post] = owner
	var members := protocol_members(owner)
	for pid in members:
		for post in members[pid]:
			if out.has(String(post)) and String(post) != GovernmentPresets.POST_PM:
				out[String(post)] = int(pid)
		out[GovernmentPresets.deputy_key(int(pid))] = int(pid)
	return GovernmentPresets.with_deputies(out)

## Partinin bugünkü gücü (yüzde): son seçimin oyu, seçim olmadıysa bağlı seçmen payı.
func protocol_strength(pid: int) -> float:
	if last_vote_shares.has(pid):
		return float(last_vote_shares[pid])
	var total := 0.0
	for other in _group_profiles():
		total += voter_total(int(other))
	return voter_total(pid) / total * 100.0 if total > 0.0 else 0.0

## Protokolün (sahip + ortaklar) toplam gücü.
func protocol_bloc_share(owner: int) -> float:
	var total := protocol_strength(owner)
	for pid in protocol_members(owner):
		total += protocol_strength(int(pid))
	return total

## Teklif / makam verme neden yapılamıyor ("" = yapılabilir).
func protocol_offer_block_reason(peer_id: int, target: int, posts: Array) -> String:
	var reason := candidate_block_reason(peer_id)
	if reason != "":
		return reason
	var owner := party_of(peer_id)
	if protocol_owner_of(owner) != -1:
		return L.t("Başka bir protokolün ortağısın.")
	if target == owner or not _group_profiles().has(target):
		return L.t("Bu partiye teklif verilemez.")
	var free := protocol_free_posts(owner)
	for post in posts:
		if not free.has(String(post)):
			return L.t("Bu makam elinde değil.")
	if protocol_members(owner).has(target):
		return L.t("Makam seçmedin.") if posts.is_empty() else ""
	if protocol_offers(owner).has(target):
		return L.t("Bu partiye bekleyen teklifin var.")
	# 0.0.380: başka protokolün ortağına da teklif verilebilir (kabul ederse geçer).
	return ""

## Teklif kabul edilemiyor mu? ("" = kabul edilebilir)
func protocol_accept_block_reason(peer_id: int, owner: int) -> String:
	var reason := candidate_block_reason(peer_id)
	if reason != "":
		return reason
	var pid := party_of(peer_id)
	if not protocol_offers(owner).has(pid):
		return L.t("Teklif artık geçerli değil.")
	if protocol_owner_of(pid) == owner:
		return L.t("Zaten bu protokoldesin.")
	if not protocol_members(pid).is_empty():
		return L.t("Protokolünde ortakların var: onlar çekilmeden başka protokole giremezsin.")
	if protocol_owner_of(owner) != -1:
		return L.t("Teklif sahibi başka bir protokole katıldı.")
	return ""

func can_leave_protocol(peer_id: int) -> bool:
	return candidate_block_reason(peer_id) == "" and protocol_owner_of(party_of(peer_id)) != -1

# --- Protokol işlemleri (host) ----------------------------------------------------

## kind: "offer" (target'a posts teklifi; ortaksa makamları doğrudan verir),
## "cancel" (target'a teklifi geri çek), "accept" / "decline" (target = sahip),
## "leave" (bulunduğun protokolden çekil).
func protocol_action(kind: String, target: int = -1, posts: Array = []) -> void:
	if _is_authority():
		_apply_protocol_action(multiplayer.get_unique_id(), kind, target, posts)
	else:
		_request_protocol_action.rpc_id(1, kind, target, posts)

@rpc("any_peer", "reliable")
func _request_protocol_action(kind: String, target: int, posts: Array) -> void:
	if MultiplayerManager.is_host:
		_apply_protocol_action(multiplayer.get_remote_sender_id(), kind, target, posts)

func _apply_protocol_action(peer_id: int, kind: String, target: int = -1, posts: Array = []) -> bool:
	if not _is_authority():
		return false
	_clean_protocols()
	var pid := party_of(peer_id)
	var text := ""
	match kind:
		"offer":
			if protocol_offer_block_reason(peer_id, target, posts) != "":
				return false
			var entry := _protocol_entry(pid).duplicate(true)
			var clean: Array = posts.map(func(p): return String(p))
			if (entry["members"] as Dictionary).has(target):
				(entry["members"][target] as Array).append_array(clean)
				text = L.t("%s, protokol ortağı %s'e %s verdi.") % [_party_name(pid), _party_name(target), _posts_text(clean)]
			else:
				entry["offers"][target] = clean
				text = L.t("%s, %s'e başkanlık protokolü teklif etti.") % [_party_name(pid), _party_name(target)]
			protocols[pid] = entry
		"cancel":
			if not protocol_offers(pid).has(target) or is_party_member(peer_id):
				return false
			(protocols[pid]["offers"] as Dictionary).erase(target)
		"decline":
			if not protocol_offers(target).has(pid) or is_party_member(peer_id):
				return false
			(protocols[target]["offers"] as Dictionary).erase(pid)
			(protocols[target]["declined"] as Dictionary)[pid] = round_number
		"accept":
			if protocol_accept_block_reason(peer_id, target) != "":
				return false
			var given: Array = protocols[target]["offers"][pid]
			(protocols[target]["offers"] as Dictionary).erase(pid)
			# 0.0.380: başka protokoldeyse oradan çıkar (makamları eski sahibine döner).
			var previous := protocol_owner_of(pid)
			if previous != -1:
				(protocols[previous]["members"] as Dictionary).erase(pid)
				text = L.t("%s, %s protokolünden ayrıldı.") % [_party_name(pid), _party_name(previous)] + " "
			(protocols[target]["members"] as Dictionary)[pid] = given
			# Başka sahiplerin bu partiye teklifleri ve partinin kendi teklifleri düşer.
			for owner in protocols:
				(protocols[owner]["offers"] as Dictionary).erase(pid)
			protocols.erase(pid)
			text += L.t("%s, %s protokolüne katıldı: başkanlıkta %s adayını destekliyor.") % [_party_name(pid), _party_name(target), _party_name(target)]
		"leave":
			if not can_leave_protocol(peer_id):
				return false
			var owner := protocol_owner_of(pid)
			(protocols[owner]["members"] as Dictionary).erase(pid)
			text = L.t("%s, %s protokolünden çekildi.") % [_party_name(pid), _party_name(owner)]
		_:
			return false
	_push_state({"type": "protocol", "message": text, "peer_id": pid})
	return true

## Seçim sonrası kabine kuruldu: protokoller sıfırlanır (host).
func reset_protocols() -> void:
	if not _is_authority():
		return
	protocols.clear()
	_push_state({"type": "protocol"})

func _posts_text(posts: Array) -> String:
	var names: Array = []
	for post in posts:
		names.append(GovernmentPresets.post_title(String(post)))
	return ", ".join(names)

## Oyundan çıkan / seçime girmeyen partilerin protokol kayıtları silinir.
func _clean_protocols() -> void:
	var alive := _group_profiles()
	for owner in protocols.keys():
		if not alive.has(int(owner)):
			protocols.erase(owner)
	for owner in protocols:
		var entry: Dictionary = protocols[owner]
		for bucket in ["members", "offers", "declined"]:
			if not entry.has(bucket):
				entry[bucket] = {}
			var map: Dictionary = entry[bucket]
			for pid in map.keys():
				if not alive.has(int(pid)):
					map.erase(pid)

## Kayıttan / ağdan gelen protokoller: anahtarlar tamsayıya çevrilir.
static func _normalize_protocols(data) -> Dictionary:
	var out := {}
	if not data is Dictionary:
		return out
	for owner in data:
		var entry := {}
		for bucket in ["members", "offers", "declined"]:
			var map := {}
			var raw = (data[owner] as Dictionary).get(bucket, {})
			if raw is Dictionary:
				for pid in raw:
					map[int(pid)] = raw[pid] if bucket == "declined" else Array(raw[pid]).map(func(p): return String(p))
			entry[bucket] = map
		out[int(owner)] = entry
	return out

## Parti anahtarı değişti: protokol kayıtları taşınır.
func rekey_protocols(old_id: int, new_id: int) -> void:
	if protocols.has(old_id):
		protocols[new_id] = protocols[old_id]
		protocols.erase(old_id)
	for owner in protocols:
		for bucket in ["members", "offers", "declined"]:
			var map: Dictionary = protocols[owner].get(bucket, {})
			if map.has(old_id):
				map[new_id] = map[old_id]
				map.erase(old_id)

## Partinin başkanlık oyu çarpanı (bkz. PRES_BOOST_EXP).
static func presidential_boost(share: float) -> float:
	return pow(maxf(share, 0.0001), PRES_BOOST_EXP)

func _count_presidential() -> void:
	_clean_protocols()
	var running := candidates()
	var night := {"kind": "runoff" if not finalists.is_empty() else "first", "round": round_number,
		"candidates": running.duplicate(), "endorsements": {}, "transfer": {}, "boost": {}, "result": {}, "winner": -1,
		"finalists": [], "reopened": false, "shares": last_vote_shares.duplicate()}
	for pid in last_vote_shares:
		night["endorsements"][pid] = endorsement(int(pid))
		night["boost"][pid] = presidential_boost(float(last_vote_shares[pid]))
	presidential_night = night
	if running.is_empty():
		night["reopened"] = true
		finalists.clear()
		presidential_result.clear()
		nominations_reopened = not _group_profiles().is_empty()
		if nominations_reopened:
			_pending_log.append({"text": L.t("Aday çıkmadı. Bir dönem daha aday gösterilebilir."), "peer_id": -1, "province": "", "kind": "government"})
		else:
			president = -1
		return
	nominations_reopened = false
	var votes := {}
	for candidate in running:
		votes[candidate] = 0.0
	for pid in last_vote_shares:
		# Partinin oyunun adaylara aktarılan oranları (seçim gecesi il il kullanır).
		# Kendi adayı ya da protokol sahibi: tamamı. Tarafsız: yarısı en yakın
		# adaylara, yarısı sandığa gitmez.
		var share_of := {}
		var preferred := endorsement(int(pid))
		if running.has(preferred):
			share_of[preferred] = 1.0
		else:
			var weights := {}
			var total := 0.0
			for candidate in running:
				var weight := VoterGroups.party_closeness(effective_groups(int(pid)), effective_groups(int(candidate)))
				weights[candidate] = weight
				total += weight
			for candidate in running:
				share_of[candidate] = 0.5 * (float(weights[candidate]) / total if total > 0 else 1.0 / running.size())
		night["transfer"][pid] = share_of
		var boost := float(night["boost"][pid])
		for candidate in share_of:
			votes[candidate] += float(last_vote_shares[pid]) * boost * float(share_of[candidate])
	var turnout := 0.0
	for count in votes.values():
		turnout += float(count)
	for candidate in votes:
		votes[candidate] = float(votes[candidate]) * 100.0 / maxf(turnout, 0.000001)
	running.sort_custom(func(a, b):
		if absf(float(votes[a]) - float(votes[b])) > 0.00000001:
			return votes[a] > votes[b]
		if last_vote_shares.get(a, 0.0) != last_vote_shares.get(b, 0.0):
			return last_vote_shares.get(a, 0.0) > last_vote_shares.get(b, 0.0)
		return int(a) < int(b))
	presidential_result = votes
	night["result"] = votes.duplicate()
	var winner := int(running[0])
	if finalists.is_empty() and running.size() > 1 and float(votes[winner]) <= 50.0000001:
		finalists = running.slice(0, 2)
		night["finalists"] = finalists.duplicate()
		_pending_log.append({"text": L.t("Başkanlık ikinci turu") + " · " + _party_name(finalists[0]) + " / " + _party_name(finalists[1]), "peer_id": -1, "province": "", "kind": "government"})
		return
	finalists.clear()
	president = winner
	night["winner"] = winner
	_pending_log.append({"text": L.t("Başkan seçildi") + " · " + _party_name(winner) + " (%" + String.num(votes[winner], 1) + ")", "peer_id": winner, "province": "", "kind": "government"})

var final_election_pending: bool = false
var _heartbeat_timer: float = 0.0
## Son hamlenin herkese duyurulacak mesajı.
var _event_message: String = ""
## Bölünme/birleşme gibi ek log kayıtları: bir sonraki state olayına iliştirilir.
var _pending_log: Array = []
var _rng := RandomNumberGenerator.new()

# --- TUR AKIŞI (0.0.231) ----------------------------------------------------------
## Sıranın başı: paket otomatik ele girer (bkz. _grant_turn_pack) → varsa
## AFET YARDIM kararı → serbest tur (il paneli, MECLİS akışı, Turu Bitir).
## Durum host'ta tutulur ve yayılır (istemci kendi kararını bundan okur):
##   turn_flow = {"serial", "peer", "drawn", "draws": [{card, result}],
##     "aid_for": bu sırada karar verilen afet id'si, "parl_closed": kapanan
##     meclis aşamaları}. Miting ve yatırımın sıra sınırı yok (0.0.323): para belirler.
## MECLİS SEKMELERİ (0.0.246) PARL_STAGES: sıra yok, oyuncu istediği sekmeden
## başlar. Bir sekmenin hamlesi yapılınca (gensoru verildi,
## yasa / anayasa / erken seçim sunuldu) o sekme bu sıra kapanır, yeniden
## açılmaz. Botlar bir sekmeyi "geç" ile de kapatabilir (_apply_parl_pass).
## enforce_turn_flow: testler eski serbest akışa dönebilsin (çekim zorunluluğu
## ve meclis sırası uygulanmaz).
const PARL_STAGES := ["censure", "law"]
## Küçük miting para başına daha verimli, büyük miting tek hamlede daha güçlü.
const MITING_TIERS := [{"cost": GameRules.MITING_FUNDS_COST, "mult": 0.7}, {"cost": 25.0, "mult": 1.4}]
const DEFAULT_MITING_TIER := 0
const LARGE_MITING_TIER := 1
## YATIRIM BÜTÇESİ: 50 / 100 (eski yatırım) / 150 milyon; etki tutarla orantılı
## (il puanı tavanı büyük yatırımın getirisini sınırlar).
const INVEST_TIERS := [{"cost": 50.0}, {"cost": 100.0}, {"cost": 150.0}]
const DEFAULT_TIER := 1
var enforce_turn_flow := true
## Testler kapatabilir: tur başında kabine toplantısı açılmaz (0.0.360).
var cabinet_meetings := true
## Seçim sonrası herkese verilen paket (orta seviye) ve son seçimde alanlar.
const ELECTION_PACK := "guclu_paket"
var last_election_packs: Array = []

## Çekimlerdeki anında para kartlarının bu oyuncunun kasasına net etkisi (testler).
func instant_funds_of(_peer_id: int, draws: Array) -> float:
	var total := 0.0
	for entry in draws:
		if String(entry.get("result", "")) == "instant":
			match String(entry.get("card", "")):
				CardPresets.FUNDS_BONUS_CARD_TYPE:
					total += GameRules.FUNDS_BONUS_AMOUNT
				CardPresets.PENALTY_CARD_TYPE:
					total -= float(entry.get("amount", 0.0))
	return total
var turn_flow: Dictionary = {}
var _turn_serial := 0
var _skip_stage_gate := false

## Çekildiği anda uygulanan kartlar (ele girmez, oynama bedeli yok).
static func is_instant_card(card_type: String) -> bool:
	# 0.0.323: popülizm artık ele girer (çift tıkla kullanılır).
	return card_type in [CardPresets.FUNDS_BONUS_CARD_TYPE,
		CardPresets.PENALTY_CARD_TYPE,
		CardPresets.SELF_TURMOIL_CARD_TYPE]

## Olumsuz şans kartı mı? (Sunumda kırmızı.)
static func is_negative_card(card_type: String) -> bool:
	return card_type in [CardPresets.PENALTY_CARD_TYPE, CardPresets.SELF_TURMOIL_CARD_TYPE]

static func miting_tier_cost(tier: int) -> float:
	return float(MITING_TIERS[clampi(tier, 0, MITING_TIERS.size() - 1)]["cost"])

static func miting_tier_mult(tier: int) -> float:
	return float(MITING_TIERS[clampi(tier, 0, MITING_TIERS.size() - 1)]["mult"])

static func invest_tier_cost(tier: int) -> float:
	return float(INVEST_TIERS[clampi(tier, 0, INVEST_TIERS.size() - 1)]["cost"])

static func valid_tier(tier: int) -> bool:
	return tier >= 0 and tier < MITING_TIERS.size()

## Yeni sıra başladı (host): akış sıfırlanır. Kart almayan üye çekim yapmaz.
func _start_turn_flow(peer_id: int) -> void:
	_turn_serial += 1
	turn_flow = {"serial": _turn_serial, "peer": peer_id, "drawn": true,
		"draws": [], "aid_for": -1, "parl_closed": []}

## Bu oyuncunun sırasının akışı (yoksa oluşturur). Sıra başında kurulmamış
## akış (eski kayıt, test) çekim hakkını kullanılmış sayar: çift kart olmaz.
func _flow_for(peer_id: int) -> Dictionary:
	if int(turn_flow.get("peer", -1)) != peer_id:
		_turn_serial += 1
		turn_flow = {"serial": _turn_serial, "peer": peer_id, "drawn": true, "draws": [],
			"aid_for": -1, "parl_closed": []}
	return turn_flow

func _flow_value(peer_id: int, key: String, default: Variant) -> Variant:
	if int(turn_flow.get("peer", -1)) != peer_id:
		return default
	return turn_flow.get(key, default)

func turn_draws(peer_id: int) -> Array:
	return _flow_value(peer_id, "draws", [])

## ENVANTER (0.0.356): elde en çok MAX_HAND_SIZE kart ve ayrıca MAX_PACKS
## açılmamış paket durur. Envanteri taşıracak her hamle önceden engellenir
## (oyuncu korunur: kart ya da paket boşa gitmez).
static func is_pack(card_type: String) -> bool:
	return CardPresets.PACKS.has(card_type)

func card_count(peer_id: int) -> int:
	return (inventories.get(peer_id, []) as Array).filter(func(c): return not is_pack(String(c))).size()

func pack_count(peer_id: int) -> int:
	return (inventories.get(peer_id, []) as Array).filter(func(c): return is_pack(String(c))).size()

## Paketin açılınca getirebileceği en çok kart (garanti kartlar + bonus).
static func pack_card_room(pack_id: String) -> int:
	return (CardPresets.PACKS[pack_id]["slots"] as Array).size() + 1

## SIRA PAKETİ (0.0.356): sıra gelince oyuncuya en düşük seviyeli paket verilir
## (kart çek / atla ekranı yok). Paket yeri doluysa (3 paket) verilmez.
func _grant_turn_pack(peer_id: int) -> void:
	if peer_id == -1 or is_party_member(peer_id) or pack_count(peer_id) >= MAX_PACKS:
		return
	if not inventories.has(peer_id):
		inventories[peer_id] = []
	# Ele uçma animasyonu (host'ta yerel; istemcilere olayla "dealt" gider).
	card_drawn.emit(peer_id, String(CardPresets.PACK_ORDER[0]))
	(inventories[peer_id] as Array).append(String(CardPresets.PACK_ORDER[0]))
	_pending_dealt = {"peer_id": peer_id, "card": String(CardPresets.PACK_ORDER[0])}

## Kart fiyatları nadirliğe göre sabittir.

func shop_price(card_type: String) -> float:
	if CardPresets.PACKS.has(card_type):
		return float(CardPresets.PACKS[card_type]["price"])
	var tier := CardPresets.rarity(card_type)
	return float(CardPresets.RARITY_PRICES[tier]) if tier >= 0 else 0.0

## Pazarda şu an satılan kartlar: meclis gerektirenler (vekil çalma, iç
## karışıklık) ilk seçimden sonra, popülizm sürerken popülizm satılmaz.
## Pazarda tek tek satılan kartlar (diğerleri yalnız paketten çıkar).
const SHOP_ORDER := ["karalama", "kaset", "isyan", "steal_weak", "steal_strong", "anket"]

func shop_cards(peer_id: int) -> Array:
	var result: Array = []
	for card_type in SHOP_ORDER:
		if card_type in ["steal_weak", "steal_strong", "isyan"] and last_seats.is_empty():
			continue
		result.append(card_type)
	return result

## Satın alma neden yapılamıyor ("" = yapılabilir). card_type boşsa yalnız
## pazarın açık olup olmadığına bakılır.
func buy_block_reason(peer_id: int, card_type: String = "") -> String:
	if peer_id != current_turn_peer_id() or is_turn_blocked() or game_finished:
		return L.t("Sıra sende değil.")
	if is_party_member(peer_id):
		return L.t("Kartları partinin genel başkanı alır.")
	if card_count(peer_id) >= MAX_HAND_SIZE and pack_count(peer_id) >= MAX_PACKS:
		return L.t("Elin ve paket yerin dolu.")
	if card_type == "":
		return ""
	if is_pack(card_type):
		if pack_count(peer_id) >= MAX_PACKS:
			return L.t("En fazla %d paket taşıyabilirsin; önce birini aç.") % MAX_PACKS
	elif card_count(peer_id) >= MAX_HAND_SIZE:
		return L.t("Elinde en fazla %d kart durabilir; önce bir kart oyna.") % MAX_HAND_SIZE
	elif not shop_cards(peer_id).has(card_type):
		return L.t("Bu kart şu an pazarda yok.")
	if funds_of(peer_id) + 0.001 < shop_price(card_type):
		return L.t("Parti kasası yetmiyor (%s gerekir).") % GameRules.cost_text(shop_price(card_type))
	return ""

func can_buy_card(peer_id: int, card_type: String) -> bool:
	return buy_block_reason(peer_id, card_type) == ""

func buy_card(card_type: String) -> void:
	var me := multiplayer.get_unique_id()
	if not can_buy_card(me, card_type):
		return
	if _is_authority():
		_apply_buy(me, card_type)
	else:
		_request_buy.rpc_id(1, card_type)

@rpc("any_peer", "reliable")
func _request_buy(card_type: String) -> void:
	if MultiplayerManager.is_host:
		_apply_buy(multiplayer.get_remote_sender_id(), card_type)

func _apply_buy(peer_id: int, card_type: String) -> void:
	if not can_buy_card(peer_id, card_type):
		return
	var price := shop_price(card_type)
	_note_main_action(peer_id)
	funds[peer_id] = funds_of(peer_id) - price
	if not inventories.has(peer_id):
		inventories[peer_id] = []
	(inventories[peer_id] as Array).append(card_type)
	stat_add(peer_id, "bought")
	_push_state({"type": "buy", "peer_id": peer_id, "card": card_type,
		"message": (L.t("%s pazardan bir paket aldı.") if CardPresets.PACKS.has(card_type) else L.t("%s pazardan bir kart aldı.")) % _party_name(peer_id)})

## PAKET AÇMA: eldeki paket istenince açılır; çıkan kartlar elin SONUNA sırayla
## eklenir (ekran onları animasyonla tek tek gösterir). "" = açılabilir.
func open_pack_block_reason(peer_id: int, hand_index: int) -> String:
	var hand: Array = inventories.get(peer_id, [])
	if hand_index < 0 or hand_index >= hand.size() or not CardPresets.PACKS.has(String(hand[hand_index])):
		return L.t("Bu bir paket değil.")
	if peer_id != current_turn_peer_id() or is_turn_blocked() or game_finished:
		return L.t("Paketi kendi sırandayken açabilirsin.")
	# Bonus kart da gelebilir: paketin getirebileceği her kart için yer olmalı.
	var need := pack_card_room(String(hand[hand_index]))
	if MAX_HAND_SIZE - card_count(peer_id) < need:
		return L.t("Bu paketi açmak için elinde %d boş kart yeri gerekli.") % need
	return ""

func open_pack(hand_index: int) -> void:
	var me := multiplayer.get_unique_id()
	if open_pack_block_reason(me, hand_index) != "":
		return
	if _is_authority():
		_apply_open_pack(me, hand_index)
	else:
		_request_open_pack.rpc_id(1, hand_index)

@rpc("any_peer", "reliable")
func _request_open_pack(hand_index: int) -> void:
	if MultiplayerManager.is_host:
		_apply_open_pack(multiplayer.get_remote_sender_id(), hand_index)

func _apply_open_pack(peer_id: int, hand_index: int) -> void:
	if open_pack_block_reason(peer_id, hand_index) != "":
		return
	var pack_id := String((inventories[peer_id] as Array)[hand_index])
	(inventories[peer_id] as Array).remove_at(hand_index)
	var draws: Array = []
	var messages: PackedStringArray = []
	_open_pack(peer_id, pack_id, draws, messages, true)
	var event := {"type": "pack_open", "peer_id": peer_id, "card": pack_id, "draws": draws}
	_push_state(event)

## Çekilen kartı sınıfına göre işler: anında kart uygulanır, saklanabilir kart ele girer.
func _resolve_draw(peer_id: int, card_type: String, draws: Array, messages: PackedStringArray, append: bool = false) -> void:
	if not is_instant_card(card_type):
		if not inventories.has(peer_id):
			inventories[peer_id] = []
		if card_count(peer_id) >= MAX_HAND_SIZE:
			draws.append({"card": "", "result": "full"})
			return
		if append:
			inventories[peer_id].append(card_type)
		else:
			inventories[peer_id].insert(inventories[peer_id].size() / 2, card_type)
		draws.append({"card": card_type, "result": "hand"})
		return
	var entry := {"card": card_type, "result": "instant"}
	var text := _apply_instant(peer_id, card_type, entry)
	draws.append(entry)
	if text != "":
		messages.append(text)
		# 0.0.359: anında kart logda kendi türüyle durur (seçim öncesi gündem
		# özeti parti içi karışıklık gibi olayları buradan bulur).
		_pending_log.append({"text": text, "peer_id": peer_id, "province": "", "kind": card_type})

## Anında kartın etkisi (bir kez). entry'ye sunum ayrıntısı (ör. ceza tutarı)
## yazılır. Dönüş: herkese duyurulan mesaj.
func _apply_instant(peer_id: int, card_type: String, entry: Dictionary = {}) -> String:
	match card_type:
		CardPresets.PENALTY_CARD_TYPE:
			stat_add(peer_id, "bad")
			var fine := maxf(0.0, funds_of(peer_id)) * CardPresets.PENALTY_SHARE
			funds[peer_id] = funds_of(peer_id) - fine
			entry["amount"] = fine
			return L.t("%s para cezasına çarptırıldı (−%s).") % [_party_name(peer_id), GameRules.cost_text(fine)]
		CardPresets.SELF_TURMOIL_CARD_TYPE:
			stat_add(peer_id, "bad")
			# İÇ KARIŞIKLIK kartının etkisi, oyuncunun kendi partisinde.
			_add_national(peer_id, -PublicOpinion.REBELLION_NATIONAL_DAMAGE)
			_add_turmoil(peer_id, PublicOpinion.TURMOIL_REBELLION)
			return L.t("%s'da iç karışıklık çıktı: parti sarsıldı, ulusal desteği düştü.") % _party_name(peer_id)
		CardPresets.FUNDS_BONUS_CARD_TYPE:
			var donation := GameRules.FUNDS_BONUS_AMOUNT
			funds[peer_id] = funds_of(peer_id) + donation
			entry["amount"] = donation
			return L.t("%s bağış kampanyası yaptı (+%s).") % [_party_name(peer_id), GameRules.cost_text(donation)]
	return ""

## ANKET KARTININ VERİSİ: şu an seçim olsa ülke geneli oy oranı ve vekil
## sayısı, sapmasız. pid -> {"percent", "seats"}.
func national_poll_snapshot(_peer_id: int) -> Dictionary:
	var votes := {}
	var seats := {}
	var total := 0.0
	var parties_now := party_ids()
	var projection := projection_all()
	for province_id in projection:
		var entry: Dictionary = projection[province_id]
		var weight := float(province_seat_count(province_id))
		for pid in parties_now:
			votes[pid] = float(votes.get(pid, 0.0)) + float(entry[pid]["percent"]) * weight
			seats[pid] = int(seats.get(pid, 0)) + int(entry[pid]["seats"])
		total += weight
	for pid in votes:
		votes[pid] = float(votes[pid]) / maxf(total, 1.0)
	var national_alloc := ElectionModel.allocate(votes, projected_eligible(), ElectionModel.NATIONAL_LIST_SEATS, true)
	var result := {}
	for pid in parties_now:
		result[pid] = {"percent": float(votes.get(pid, 0.0)), "seats": int(seats.get(pid, 0)) + int(national_alloc.get(pid, 0))}
	return result

## Bu oyuncunun son anketi (yoksa boş): {"round", "parties"}.
func my_poll(peer_id: int) -> Dictionary:
	return polls.get(peer_id, {})

## İL KARTI ANKETİ: 1. seviye teşkilattan itibaren (yoksa boş).
func province_card_poll(peer_id: int, province_id: String) -> Dictionary:
	return province_poll(peer_id, province_id)

## AFET SAHNESİ bekleniyor mu? (Kart çekildikten sonra bir kez açılır; yardım
## ya da "şimdilik atla" ile kapanır. Sonra YARDIM hamlesi tur boyunca açık.)
func aid_pending(peer_id: int) -> bool:
	return has_disaster() and not aid_decided(peer_id) and can_aid(peer_id)

## Bu sırada afet sahnesi geçildi mi (yardım yapıldı ya da "şimdilik atla")?
func aid_decided(peer_id: int) -> bool:
	return has_disaster() and int(_flow_value(peer_id, "aid_for", -1)) == int(active_disaster().get("id", 0))

func skip_aid() -> void:
	var me := multiplayer.get_unique_id()
	if not has_disaster() or me != current_turn_peer_id() or aid_decided(me):
		return
	if _is_authority():
		_apply_skip_aid(me)
	else:
		_request_skip_aid.rpc_id(1)

@rpc("any_peer", "reliable")
func _request_skip_aid() -> void:
	if MultiplayerManager.is_host:
		_apply_skip_aid(multiplayer.get_remote_sender_id())

func _apply_skip_aid(peer_id: int) -> void:
	if not has_disaster() or peer_id != current_turn_peer_id() or is_turn_blocked() or aid_decided(peer_id):
		return
	_flow_for(peer_id)["aid_for"] = int(active_disaster().get("id", 0))
	_push_state({"type": "aid_skip", "peer_id": peer_id})

## Oyuncu yardım kararı vermeden başka bir hamle yaptı: sahne geçilmiş sayılır
## (eski istemci / doğrudan çağrı kararı delemesin).
func _note_main_action(peer_id: int) -> void:
	if enforce_turn_flow and has_disaster() and peer_id == current_turn_peer_id():
		_flow_for(peer_id)["aid_for"] = int(active_disaster().get("id", 0))

## MECLİS AKIŞI: şu an açık aşama ("" = yapılacak aşama yok / akış bitti).
## Oylama ya da hükümet kurma sürerken ilk kapanmamış aşamada bekler.
func parliament_stage(peer_id: int) -> String:
	if not enforce_turn_flow or peer_id != current_turn_peer_id() or game_finished:
		return ""
	var closed: Array = _flow_value(peer_id, "parl_closed", [])
	var blocked := is_turn_blocked()
	var previous := _skip_stage_gate
	_skip_stage_gate = true
	var result := ""
	for stage in PARL_STAGES:
		if closed.has(stage):
			continue
		if blocked or _parl_stage_available(peer_id, String(stage)):
			result = String(stage)
			break
	_skip_stage_gate = previous
	return result

func _parl_stage_available(peer_id: int, stage: String) -> bool:
	match stage:
		"censure":
			return can_censure(peer_id)
		"law":
			return can_propose_law(peer_id) or can_propose_constitution(peer_id) or can_early_election(peer_id)
	return false

## Meclis hamlesi bu aşamada mı yapılabilir? (Akış kapalıyken her zaman.)
func _parl_stage_ok(peer_id: int, stage: String) -> bool:
	if not enforce_turn_flow or _skip_stage_gate:
		return true
	if not PARL_STAGES.has(stage) or peer_id != current_turn_peer_id() or game_finished:
		return false
	return not (_flow_value(peer_id, "parl_closed", []) as Array).has(stage)

## Bu sekme şu an kullanılabilir mi (kapanmamış ve hamlesi mümkün)?
func parliament_stage_available(peer_id: int, stage: String) -> bool:
	if not _parl_stage_ok(peer_id, stage):
		return false
	var previous := _skip_stage_gate
	_skip_stage_gate = true
	var ok := _parl_stage_available(peer_id, stage)
	_skip_stage_gate = previous
	return ok

## Bu sırada meclis akışında hiç aşama açıldı mı / kapandı mı?
func parliament_closed_stages(peer_id: int) -> Array:
	return _flow_value(peer_id, "parl_closed", [])

## Yalnız bu sekme bu sıra kapanır (diğerleri açık kalır).
func _parl_close(peer_id: int, stage: String) -> void:
	if peer_id != current_turn_peer_id():
		return
	var closed: Array = _flow_for(peer_id)["parl_closed"]
	if not closed.has(stage):
		closed.append(stage)

## "BU TUR GEÇ" / yasa alanında "BİTİR": aşama bu sıra kapanır.
func pass_parliament_stage(stage: String) -> void:
	var me := multiplayer.get_unique_id()
	if not _parl_stage_ok(me, stage) or is_turn_blocked():
		return
	if _is_authority():
		_apply_parl_pass(me, stage)
	else:
		_request_parl_pass.rpc_id(1, stage)

@rpc("any_peer", "reliable")
func _request_parl_pass(stage: String) -> void:
	if MultiplayerManager.is_host:
		_apply_parl_pass(multiplayer.get_remote_sender_id(), stage)

func _apply_parl_pass(peer_id: int, stage: String) -> void:
	if not PARL_STAGES.has(stage) or is_turn_blocked() or not _parl_stage_ok(peer_id, stage):
		return
	_note_main_action(peer_id)
	_parl_close(peer_id, stage)
	_push_state({"type": "parl_pass", "peer_id": peer_id, "stage": stage})

func _ready() -> void:
	election_hold_enabled = get_tree().get_script() == null
	call_deferred("_connect_log_sources")
	_rng.randomize()
	_load_province_seat_counts()

func _process(delta: float) -> void:
	# ÇEVRİM DIŞI OYUNDA DA İŞLEMELİ: eskiden room_code == "" kontrolü vardı,
	# çevrim dışında oda kodu boş olduğu için tur süresi hiç ilerlemiyordu.
	# Sadece gerçek bir oyun yokken (sahne önizlemesi) duruyor.
	if MultiplayerManager.is_standalone_preview() or not MultiplayerManager.is_host:
		return
	tick(delta)

func _is_local_only() -> bool:
	return MultiplayerManager.room_code == ""

func _is_authority() -> bool:
	return _is_local_only() or MultiplayerManager.is_host

## Testlerde rastgeleliği sabitlemek için.
func set_rng_seed(value: int) -> void:
	_rng.seed = value
	_crisis_rng.seed = value + 7919

func _election_rng(at_round: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_rng.seed, at_round, "election"])
	return rng

## Host'un zamanlayıcıları (tur süresi, heartbeat). _process çağırır; testler
## doğrudan çağırabilir.
func tick(delta: float) -> void:
	if not _is_authority():
		return
	_tick_cabinet(delta)
	var held := election_hold_left > 0.0
	if held:
		election_hold_left -= delta
		if election_hold_left <= 0.0:
			election_hold_left = 0.0
			# İstemcilerin sıra sayacı kaldığı yerden yeniden başlasın.
			_push_state({"type": "election_hold_end"})
	if not held and not turn_order.is_empty() and not game_finished and not is_turn_blocked():
		var current := current_turn_peer_id()
		_turn_time_left -= delta
		if _turn_time_left <= 0.0:
			_apply_pass(current, false)
	if not _is_local_only():
		_heartbeat_timer += delta
		if _heartbeat_timer >= HEARTBEAT_INTERVAL:
			_heartbeat_timer = 0.0
			_heartbeat.rpc(state_version, GovernmentManager.state_version, PartyManager.state_version)

## Seçim bölgeleri ve vekil sayıları haritadan (GameMap) okunur.
func _load_province_seat_counts() -> void:
	_province_seat_counts = GameMap.seat_counts()
	_province_ids = GameMap.province_ids()
	var sum := 0
	for province_id in _province_ids:
		sum += int(_province_seat_counts[province_id])
	if sum > 0:
		TOTAL_SEATS = sum + ElectionModel.NATIONAL_LIST_SEATS

# --- Sorgular ---------------------------------------------------------------

func current_turn_peer_id() -> int:
	if turn_order.is_empty():
		return -1
	return turn_order[current_turn_index % turn_order.size()]

## OYUNCU / PARTİ: sıra, para, el, puan ve güvenilirlik OYUNCUYA (peer_id);
## destek, teşkilat, vekil, seçmen grubu yakınlığı, yasa hakkı PARTİYE aittir. Parti
## anahtarı genel başkanın peer_id'sidir (bkz. PartyManager.party_of). Parti
## düzeyindeki sorgular ve yazmalar argümanı her zaman party_of'tan geçirir:
## yardımcı da kendi peer_id'siyle sorsa partisinin verisini görür.
func party_of(peer_id: int) -> int:
	return PartyManager.party_of(peer_id)

## Seçime giren partiler (bağımsızlar dahil, Bağımsızlar bloğu hariç), sıra düzeninde.
func party_ids() -> Array:
	var ids: Array = []
	for peer_id in turn_order:
		var pid := party_of(int(peer_id))
		if not ids.has(pid):
			ids.append(pid)
	return ids

## Partideki oyuncu sayısı (para ve puan bölüşümü için).
func member_count(peer_id: int) -> int:
	return PartyManager.member_count(party_of(peer_id))

## Hükümet kurulurken, mecliste bir teklif oylanırken ya da oyun bittiyse
## TUR DURUR: kimse kart çekemez, oynayamaz, pas geçemez.
## Oylamadan dönünce sıra sahibine en az bu kadar süre kalır.
const VOTE_RETURN_MIN_SECONDS := 8.0

func is_turn_blocked() -> bool:
	return game_finished \
		or election_hold_active() \
		or GovernmentManager.phase == GovernmentManager.Phase.FORMING \
		or GovernmentManager.phase == GovernmentManager.Phase.VOTING \
		or cabinet_stage() != ""

## Seçim gecesi yayını sürüyor mu (tur durur)?
func election_hold_active() -> bool:
	if _is_authority():
		return election_hold_left > 0.0
	return Time.get_ticks_msec() < _election_hold_until_ms

## Host: seçim gecesi yayını boyunca turu durdurur.
func _start_election_hold(seconds: float) -> void:
	if election_hold_enabled:
		election_hold_left = maxf(election_hold_left, seconds)

## Seçim gecesi ekranı kapandı (yerel). Yalnız TEK KİŞİLİK oyunda beklemeyi
## bitirir: çok oyunculuda başkaları hâlâ izliyor olabilir.
func release_election_hold() -> void:
	if not _is_local_only() or election_hold_left <= 0.0:
		return
	election_hold_left = 0.0
	_push_state({"type": "election_hold_end"})

func is_my_turn() -> bool:
	return current_turn_peer_id() == multiplayer.get_unique_id()

## Sıra bende VE tur akışı engellenmemiş mi? (UI bunu kullanmalı.)
func can_act() -> bool:
	return is_my_turn() and not is_turn_blocked()

func my_inventory() -> Array:
	return inventories.get(multiplayer.get_unique_id(), [])

## PARA ONDALIKLI: para cezası ve finansman paylaşımı yarım basamak üretir.
func funds_of(peer_id: int) -> float:
	return float(funds.get(peer_id, 0.0))

## Para yazısı: tam sayıysa "3", değilse "2,5".
static func funds_text(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return String.num(value, 1).replace(".", ",")

## Sıradaki oyuncunun kalan süresi (saniye).
func turn_seconds_left() -> float:
	if is_turn_blocked():
		# Engel (oylama...) sırasında sayaç DURUR.
		return maxf(0.0, _turn_time_left if _is_authority() else _turn_time_synced)
	if _is_authority():
		return maxf(0.0, _turn_time_left)
	return maxf(0.0, float(_turn_deadline_ms - Time.get_ticks_msec()) / 1000.0)

func has_province(province_id: String) -> bool:
	return _province_seat_counts.has(province_id)

func province_seat_count(province_id: String) -> int:
	return int(_province_seat_counts.get(province_id, 0))

func is_government_party(peer_id: int) -> bool:
	return GovernmentManager.government_party_ids().has(party_of(peer_id))

## Sıra bu oyuncuda ve tur akışı engellenmemiş mi? (Her hamlenin ön şartı;
## hamle sayısı sınırsız, para belirler.)
func can_choose_main_action(peer_id: int) -> bool:
	return peer_id == current_turn_peer_id() and not is_turn_blocked()

## Bu oyuncu şu an bir yasa sunabilir mi? (law_type verilirse o yasa geçerli mi.)
## law_type boşsa: grup yasası YA DA vergi yasası sunabiliyorsa true.
func can_propose_law(peer_id: int, law_type: String = "") -> bool:
	if CardPresets.is_tax_law(law_type):
		return can_propose_tax_law(peer_id, CardPresets.tax_law_level(law_type))
	if law_type == "" and can_propose_tax_law(peer_id):
		return true
	if not can_choose_main_action(peer_id) or is_party_member(peer_id) or funds_of(peer_id) < law_funds_cost(peer_id, law_type):
		return false
	if not has_seats(peer_id):
		return false  # meclis dışı parti yasa teklif edemez
	if not _parl_stage_ok(peer_id, "law"):
		return false
	# Gündem şartı yok (0.0.182): her grup için yasa sunulabilir; gündem ödüllendirir.
	if has_proposed_law_this_round(peer_id, "group"):
		return false
	if law_type != "" and not CardPresets.is_law_card(law_type):
		return false
	# İlk seçime kadar meclis yok: yasa yapılamaz (saf propaganda dönemi).
	return not last_seats.is_empty() and GovernmentManager.can_submit_law()

## VERGİ YASASI: 0.0.300'den beri HERKES sunar; gündem şartı yok ama
## partinin dönemlik yasa hakkını kullanır ve meclis oylamasından geçer.
## level verilirse (≥ 0) o kademe şu ankinden farklı olmalı.
func can_propose_tax_law(peer_id: int, level: int = -1) -> bool:
	return tax_law_block_reason(peer_id, level) == ""

## Vergi yasası neden sunulamıyor ("" = sunulabilir). Arayüz bunu gösterir.
func tax_law_block_reason(peer_id: int, level: int = -1) -> String:
	if last_seats.is_empty():
		return L.t("İlk seçime kadar meclis yok: vergi değiştirilemez.")
	if is_party_member(peer_id):
		return L.t("Yasayı partinin genel başkanı sunar.")
	if not has_seats(peer_id):
		return L.t("Mecliste vekilin yok.")
	if has_proposed_law_this_round(peer_id, "tax"):
		return L.t("Partin bu dönem zaten bir vergi yasası sundu.")
	if not GovernmentManager.can_submit_law():
		return L.t("Mecliste başka bir oylama sürüyor.")
	if not can_choose_main_action(peer_id):
		return L.t("Sıra sende değil.")
	if not _parl_stage_ok(peer_id, "law"):
		return L.t("Vergi yasası meclis akışının yasa aşamasında sunulur.")
	if funds_of(peer_id) < GameRules.LAW_FUNDS_COST:
		return L.t("Parti kasası yetmiyor (%s gerekir).") % GameRules.cost_text(GameRules.LAW_FUNDS_COST)
	if level >= 0 and (level == tax_level() or not Economy.TAX_LEVELS.has(level)):
		return L.t("Vergi zaten %s.") % Economy.tax_title(tax_level())
	return ""

## Yasanın bu partiye bedeli (her grup için aynı).
func law_funds_cost(_peer_id: int, _law_type: String = "") -> int:
	return GameRules.LAW_FUNDS_COST

## ANAYASA DEĞİŞİKLİĞİ sunulabilir mi? Yasadan farkı: GÜNDEM ŞARTI YOK
## (anayasa her dönem gündeme bakılmaksızın önerilebilir). Yasa hakkını
## kullanır: aynı dönemde ikisinden sadece biri sunulabilir.
func can_propose_constitution(peer_id: int) -> bool:
	if not can_choose_main_action(peer_id):
		return false
	if not has_seats(peer_id):
		return false
	if has_proposed_law_this_round(peer_id, "constitution"):
		return false
	if not _parl_stage_ok(peer_id, "law"):
		return false
	return not last_seats.is_empty() and GovernmentManager.can_submit_law()

## Anayasa paketi: {"threshold": %, "interval": kaç yılda bir seçim}
func propose_constitution(payload: Dictionary) -> void:
	if not can_propose_constitution(multiplayer.get_unique_id()):
		return
	if _is_authority():
		_apply_constitution_proposal(multiplayer.get_unique_id(), payload)
	else:
		_request_constitution.rpc_id(1, payload)

func _apply_constitution_proposal(peer_id: int, payload: Dictionary) -> void:
	if not can_propose_constitution(peer_id):
		return
	if payload.has("seat_method") and not ElectionModel.SEAT_METHODS.has(String(payload["seat_method"])):
		return
	_event_message = ""
	_note_main_action(peer_id)
	if not GovernmentManager.submit_constitution(peer_id, payload):
		return
	constitution_rounds[party_of(peer_id)] = round_number
	_push_state({"type": "law", "peer_id": peer_id, "law": "anayasa"})

@rpc("any_peer", "reliable")
func _request_constitution(payload: Dictionary) -> void:
	if not MultiplayerManager.is_host:
		return
	_apply_constitution_proposal(multiplayer.get_remote_sender_id(), payload)

## Yasa hakkı PARTİYE aittir (partinin iki üyesinden biri sunar). Her tür
## dönemde bir: kind "group" (seçmen grubu yasası), "tax", "constitution";
## "" = herhangi biri sunuldu mu.
func has_proposed_law_this_round(peer_id: int, kind: String = "") -> bool:
	var pid := party_of(peer_id)
	match kind:
		"group":
			return int(law_rounds.get(pid, 0)) == round_number
		"tax":
			return int(tax_rounds.get(pid, 0)) == round_number
		"constitution":
			return int(constitution_rounds.get(pid, 0)) == round_number
	return int(law_rounds.get(pid, 0)) == round_number or int(tax_rounds.get(pid, 0)) == round_number 		or int(constitution_rounds.get(pid, 0)) == round_number

# --- Afet ve YARDIM GÖTÜR (bkz. Disaster) -------------------------------------

# --- KABİNE: BAKAN DOSYALARI (0.0.379, bkz. CabinetFiles) -------------------------

## Dosya hazırlama süresi; dolunca gönderilmemiş dosyalar masada kalır.
const CABINET_DRAFT_TIMEOUT := 25.0
## Başbakanın karar süresi; dolunca karar verilmemiş dosyalar reddedilir.
const CABINET_DECIDE_TIMEOUT := 25.0
## Eski ad (testler / araçlar): iki aşamanın uzunu.
const CABINET_TIMEOUT := 25.0
## Toplantı bitince sonuç bu kadar ekranda kalır (tur durur).
const CABINET_REVEAL_SECONDS := 5.0

## "" / "draft" (bakanlar dosya seçer) / "decide" (başbakan karar verir) / "reveal".
func cabinet_stage() -> String:
	return String(cabinet.get("stage", ""))

func cabinet_files() -> Array:
	return cabinet.get("files", [])

## Toplantıdaki hükümet partileri (sıralı).
func cabinet_parties() -> Array:
	var ids: Array = (cabinet.get("parties", []) as Array).duplicate()
	ids.sort()
	return ids

## Toplantıyı yöneten (dosyaları onaylayan) parti: başbakan / başkan.
func cabinet_head() -> int:
	return int(cabinet.get("head", -1))

func cabinet_seconds_left() -> float:
	return maxf(0.0, float(cabinet.get("left", 0.0)))

## Hükümetteki koltuk (makam) sayısı.
func cabinet_seats_of(peer_id: int) -> int:
	var pid := party_of(peer_id)
	var n := 0
	for post_id in GovernmentManager.government.keys():
		if int(GovernmentManager.government[post_id]) == pid:
			n += 1
	return n

## Son toplantıda onaylanan dosyalar (muhalefet ekranı, tutanak).
func last_cabinet_approved() -> Array:
	var out: Array = []
	for file in last_cabinet.get("files", []):
		if String(file.get("decision", "")) == "approve":
			out.append(file)
	return out

## Hazırlık aşaması: bakanlığı tutan partinin genel başkanı dosyayı gönderebilir
## ya da masada bırakabilir. Başbakanın kendi dosyası gönderilince ÇIKAR
## (doğrudan onaylanır), bu yüzden hazine yetmeli.
func can_draft_cabinet_file(peer_id: int, index: int) -> bool:
	var files := cabinet_files()
	if cabinet_stage() != "draft" or index < 0 or index >= files.size() or peer_id != party_of(peer_id):
		return false
	var file: Dictionary = files[index]
	return String(file.get("step", "")) == "draft" and int(file.get("party", -1)) == party_of(peer_id)

func can_send_cabinet_file(peer_id: int, index: int) -> bool:
	if not can_draft_cabinet_file(peer_id, index):
		return false
	var file: Dictionary = cabinet_files()[index]
	if int(file["party"]) != cabinet_head():
		return true
	return CabinetFiles.cost_of(String(file["ministry"]), int(file["file"])) <= state_treasury() + 0.001

## Karar aşaması: başbakan gelen dosyayı onaylar ya da reddeder.
func can_judge_cabinet_file(peer_id: int, index: int) -> bool:
	var files := cabinet_files()
	if cabinet_stage() != "decide" or index < 0 or index >= files.size() or peer_id != party_of(peer_id):
		return false
	var file: Dictionary = files[index]
	return party_of(peer_id) == cabinet_head() and String(file.get("step", "")) == "sent" and String(file.get("decision", "")) == ""

func can_approve_cabinet_file(peer_id: int, index: int) -> bool:
	if not can_judge_cabinet_file(peer_id, index):
		return false
	var file: Dictionary = cabinet_files()[index]
	return CabinetFiles.cost_of(String(file["ministry"]), int(file["file"])) <= state_treasury() + 0.001

## send: true -> GÖNDER (başbakanın kendi dosyası: ÇIKAR), false -> masada bırak.
func draft_cabinet_file(index: int, send: bool) -> void:
	_cabinet_request(index, "send" if send else "drop")

## approve: true -> ONAYLA, false -> REDDET (yalnız başbakan).
func judge_cabinet_file(index: int, approve: bool) -> void:
	_cabinet_request(index, "approve" if approve else "reject")

func _cabinet_request(index: int, kind: String) -> void:
	if _is_authority():
		_apply_cabinet_decision(multiplayer.get_unique_id(), index, kind)
	else:
		_request_cabinet_decision.rpc_id(1, index, kind)

## Tek insan oyuncu varsa sonuç ekranını erken kapatabilir.
func skip_cabinet_reveal() -> void:
	if _is_authority() and cabinet_stage() == "reveal" and MultiplayerManager.players.size() - MultiplayerManager.bot_ids().size() <= 1:
		_close_cabinet()

## 0.0.362: toplantı tur başında değil, SIRA BAŞBAKANIN PARTİSİNE GELİNCE
## açılır (başbakan nadiren 2. ya da 3. sıradaki partiden olabilir). Seçimsiz
## her yeni turda borç yazılır; o turda başbakanın sırası gelmezse düşer.
var _cabinet_due_round := -1

func _maybe_open_cabinet() -> void:
	if not _is_authority() or _cabinet_due_round != round_number or cabinet_stage() != "":
		return
	if GovernmentManager.main_gov_peer_id == -1 or party_of(current_turn_peer_id()) != GovernmentManager.main_gov_peer_id:
		return
	_cabinet_due_round = -1
	_open_cabinet()

## Partinin bu toplantıda dosya hazırlayacağı bakanlıkları: en uzun süredir
## dosya getirmeyenler önce (ROTATION sırasıyla), en çok DRAFTS_PER_PARTY.
func _cabinet_ministries_of(pid: int, used: Dictionary) -> Array:
	var own: Array = []
	for ministry in CabinetFiles.ROTATION:
		if int(GovernmentManager.government.get(ministry, -1)) == pid:
			own.append(ministry)
	own.sort_custom(func(a, b):
		var ua := int(used.get(a, -1))
		var ub := int(used.get(b, -1))
		if ua != ub:
			return ua < ub
		return CabinetFiles.ROTATION.find(a) < CabinetFiles.ROTATION.find(b))
	return own.slice(0, CabinetFiles.DRAFTS_PER_PARTY)

## Host, sıra başbakana gelince: hükümet görevdeyse her hükümet partisinin
## bakanlıkları dosya hazırlar (DRAFT aşaması).
func _open_cabinet() -> void:
	cabinet = {}
	if not _is_authority() or not cabinet_meetings or game_finished or not GovernmentManager.has_government() \
			or GovernmentManager.phase != GovernmentManager.Phase.GOVERNING:
		return
	var parties: Array = []
	for pid in GovernmentManager.government_party_ids():
		if PartyManager.parties.has(int(pid)):
			parties.append(int(pid))
	var head := GovernmentManager.main_gov_peer_id
	if parties.is_empty() or not parties.has(head):
		return
	var last: Dictionary = cabinet_deck.get("last", {})
	var used: Dictionary = cabinet_deck.get("used", {})
	var files: Array = []
	# Başbakanın dosyaları önce, sonra ortaklar.
	var order: Array = [head]
	for pid in parties:
		if int(pid) != head:
			order.append(int(pid))
	for pid in order:
		for ministry in _cabinet_ministries_of(int(pid), used):
			var count := (CabinetFiles.FILES.get(ministry, []) as Array).size()
			if count <= 0:
				continue
			var pick := _rng.randi_range(0, count - 1)
			if count > 1 and pick == int(last.get(ministry, -1)):
				pick = (pick + 1 + _rng.randi_range(0, count - 2)) % count
			last[ministry] = pick
			used[ministry] = round_number
			files.append({"ministry": ministry, "file": pick, "party": int(pid), "step": "draft", "decision": ""})
	cabinet_deck = {"last": last, "used": used}
	if files.is_empty():
		return
	cabinet = {"round": round_number, "stage": "draft", "left": CABINET_DRAFT_TIMEOUT, "files": files, "parties": parties,
		"head": head}
	_cabinet_bot_drafts()
	if not _cabinet_advance():
		_push_state({"type": "cabinet"})

## Botların (ve bot yönetimindeki oyuncuların) gönderme kararları.
func _cabinet_bot_drafts() -> void:
	var files := cabinet_files()
	var head := cabinet_head()
	for pid in cabinet_parties():
		if not MultiplayerManager.is_ai_controlled(int(pid)):
			continue
		var own: Array = []
		for i in files.size():
			if int(files[i]["party"]) == int(pid) and String(files[i]["step"]) == "draft":
				own.append(i)
		for i in BotBrain.cabinet_order(int(pid), files, own):
			var file: Dictionary = files[i]
			var send := BotBrain.cabinet_send(int(pid), String(file["ministry"]), int(file["file"]), int(pid) == head, state_treasury())
			_apply_cabinet_decision(int(pid), int(i), "send" if send else "drop", false)

## Bot başbakanın gelen dosyalara kararı (değeri yüksek olan önce, hazine yettikçe).
func _cabinet_bot_judge() -> void:
	var head := cabinet_head()
	if not MultiplayerManager.is_ai_controlled(head):
		return
	var files := cabinet_files()
	var pending: Array = []
	for i in files.size():
		if String(files[i]["step"]) == "sent" and String(files[i]["decision"]) == "":
			pending.append(i)
	for i in BotBrain.cabinet_order(head, files, pending):
		var file: Dictionary = files[i]
		var ok := BotBrain.cabinet_approve(head, String(file["ministry"]), int(file["file"]), state_treasury())
		_apply_cabinet_decision(head, int(i), "approve" if ok else "reject", false)

## kind: "send" / "drop" (hazırlık) ya da "approve" / "reject" (karar).
func _apply_cabinet_decision(peer_id: int, index: int, kind: String, push: bool = true) -> void:
	var files := cabinet_files()
	match kind:
		"send":
			if not can_send_cabinet_file(peer_id, index):
				return
			var file: Dictionary = files[index]
			file["step"] = "sent"
			# Başbakanın kendi dosyası: çıkarır, doğrudan onaylanır.
			if int(file["party"]) == cabinet_head():
				economy["treasury"] = state_treasury() - CabinetFiles.cost_of(String(file["ministry"]), int(file["file"]))
				file["decision"] = "approve"
		"drop":
			if not can_draft_cabinet_file(peer_id, index):
				return
			files[index]["step"] = "kept"
		"approve":
			if not can_approve_cabinet_file(peer_id, index):
				return
			var file: Dictionary = files[index]
			economy["treasury"] = state_treasury() - CabinetFiles.cost_of(String(file["ministry"]), int(file["file"]))
			file["decision"] = "approve"
		"reject":
			if not can_judge_cabinet_file(peer_id, index):
				return
			files[index]["decision"] = "reject"
		_:
			return
	if push and not _cabinet_advance():
		_push_state({"type": "cabinet"})

## Aşama geçişi: bütün dosyalar gönderildi / bırakıldıysa karar aşaması (gelen
## dosya yoksa doğrudan sonuç); bütün gelenler karara bağlandıysa sonuç.
## Toplantı sonuçlandıysa true.
func _cabinet_advance() -> bool:
	var stage := cabinet_stage()
	if stage == "draft":
		for file in cabinet_files():
			if String(file.get("step", "")) == "draft":
				return false
		cabinet["stage"] = "decide"
		cabinet["left"] = CABINET_DECIDE_TIMEOUT
		_cabinet_bot_judge()
		stage = "decide"
	if stage == "decide":
		for file in cabinet_files():
			if String(file.get("step", "")) == "sent" and String(file.get("decision", "")) == "":
				return false
		_resolve_cabinet()
		return true
	return false

func _tick_cabinet(delta: float) -> void:
	var stage := cabinet_stage()
	if stage == "":
		return
	var before := ceili(cabinet_seconds_left())
	cabinet["left"] = cabinet_seconds_left() - delta
	if cabinet_seconds_left() <= 0.0:
		match stage:
			"draft":
				# Süre doldu: gönderilmemiş dosyalar masada kalır.
				for file in cabinet_files():
					if String(file.get("step", "")) == "draft":
						file["step"] = "kept"
				if not _cabinet_advance():
					_push_state({"type": "cabinet"})
			"decide":
				# Süre doldu: karar verilmemiş dosyalar reddedilmiş sayılır.
				for file in cabinet_files():
					if String(file.get("step", "")) == "sent" and String(file.get("decision", "")) == "":
						file["decision"] = "timeout"
				_resolve_cabinet()
			_:
				_close_cabinet()
	elif stage in ["draft", "decide"] and ceili(cabinet_seconds_left()) != before and before % 5 == 0:
		_push_state({"type": "cabinet"})

## Kararların etkisi (artı ya da eksi): dosyayı gönderen partiye en büyük
## (SENDER), başbakana orta (HEAD), koalisyonun geri kalanına küçük (COALITION)
## oranda. Onay dosyanın grup etkisini, ret kazandıracağı grupların kaybını yazar.
func _resolve_cabinet() -> void:
	var parties := cabinet_parties()
	var head := cabinet_head()
	var signed: PackedStringArray = []
	var rejected: PackedStringArray = []
	for file in cabinet_files():
		if String(file.get("step", "")) != "sent":
			continue
		var ministry := String(file["ministry"])
		var index := int(file["file"])
		var title := L.t(String(CabinetFiles.file_data(ministry, index).get("title", "")))
		var approved := String(file["decision"]) == "approve"
		if approved:
			signed.append(title)
		else:
			rejected.append(title)
		var effects: Dictionary = CabinetFiles.sign_effects(ministry, index) if approved else CabinetFiles.reject_effects(ministry, index)
		for pid in parties:
			var mult := CabinetFiles.share_for(int(pid), int(file["party"]), head)
			var scaled := {}
			for group in effects.keys():
				scaled[group] = float(effects[group]) * mult
			_cabinet_apply(int(pid), scaled)
	_national_cache_frame = -1
	cabinet["stage"] = "reveal"
	var watchers := MultiplayerManager.players.size() - MultiplayerManager.bot_ids().size()
	cabinet["left"] = CABINET_REVEAL_SECONDS
	last_cabinet = {"round": round_number, "files": cabinet_files().duplicate(true), "head": head}
	var text := L.t("Kabine toplandı.")
	if not signed.is_empty():
		text += " " + L.t("Onaylanan: %s.") % ", ".join(signed)
	if not rejected.is_empty():
		text += " " + L.t("Reddedilen: %s.") % ", ".join(rejected)
	if signed.is_empty() and rejected.is_empty():
		text += " " + L.t("Dosya çıkmadı.")
	_pending_log.append({"text": text, "peer_id": -1, "province": "", "kind": "government"})
	_push_state({"type": "cabinet"})
	if watchers <= 0:
		_close_cabinet()

func _cabinet_apply(pid: int, effects: Dictionary) -> void:
	for group in effects.keys():
		_vb_national_group(pid, String(group), _own_effect(pid, float(effects[group])))

func _cabinet_party_name(pid: int) -> String:
	return String(PartyManager.data_of(pid).get("name", "?"))

func _close_cabinet() -> void:
	cabinet = {}
	_push_state({"type": "cabinet"})
	on_block_state_changed(false)

# --- HÜKÜMET ONAYI ----------------------------------------------------------------

func has_approval() -> bool:
	return GovernmentManager.has_government() and approval.has("value")

func approval_value() -> float:
	return float(approval.get("value", PublicOpinion.APPROVAL_NEUTRAL))

## Son tur sonu güncellemesinin farkı (göstergedeki artış/azalış etiketi).
func approval_delta() -> float:
	return float(approval.get("delta", 0.0))

## Onayın bu hükümet partisine her tur sonunda yazdığı ülke geneli seçmen
## etkisi (puan, 0.0.360'tan beri yalnız KAYIP): %50'nin altındaki uzaklık ×
## APPROVAL_NATIONAL_MAX, bakanlık payına göre. Çekilen ortak bu kayıptan kurtulur.
func approval_national(pid: int) -> float:
	if not has_approval() or approval_value() >= PublicOpinion.APPROVAL_NEUTRAL:
		return 0.0
	return PublicOpinion.APPROVAL_NATIONAL_MAX * (approval_value() - PublicOpinion.APPROVAL_NEUTRAL) \
		/ PublicOpinion.APPROVAL_NEUTRAL * quota_share(pid)

## Şimdi seçim olsa partinin ulusal oy oranı (yüzde, gürültüsüz).
func expected_national_percent(peer_id: int) -> float:
	_national_cache_frame = -1
	return float(_expected_national().get(party_of(peer_id), 0.0)) * 100.0

## GÖREV ONAYI (0.0.360): ortakların kuruluştan bu yana ulusal oy oranı
## değişimlerinin toplamı × APPROVAL_PER_VOTE_POINT, %50 üstüne.
func _approval_from_votes() -> float:
	var base: Dictionary = approval.get("base", {})
	var change := 0.0
	for pid in GovernmentManager.government_party_ids():
		if not base.has(int(pid)):
			base[int(pid)] = expected_national_percent(int(pid))
		change += expected_national_percent(int(pid)) - float(base[int(pid)])
	approval["base"] = base
	return clampf(snappedf(PublicOpinion.APPROVAL_NEUTRAL + change * PublicOpinion.APPROVAL_PER_VOTE_POINT, 0.1), 0.0, 100.0)

## Hükümet güvenoyu aldı: onay %50'den başlar; ortakların o anki ulusal oy
## oranları taban olarak saklanır.
func start_approval() -> void:
	if not _is_authority():
		return
	var base := {}
	for pid in GovernmentManager.government_party_ids():
		base[int(pid)] = expected_national_percent(int(pid))
	var value := PublicOpinion.APPROVAL_NEUTRAL
	approval = {"value": value, "delta": 0.0, "history": [value], "pending": [], "base": base}
	_pending_log.append({"text": L.t("Hükümet onayı %%%s ile başladı.") % L.dec(value, 0), "peer_id": -1, "province": "", "kind": "government"})
	invest_requests = {}
	_ensure_invest_requests()

# --- YATIRIM İSTEKLERİ ------------------------------------------------------------

func invest_request(province_id: String) -> Dictionary:
	return invest_requests.get(province_id, {})

## İsteğin karşılanmamış kısmı (0.0.338: yatırımlar birikir; 100'lük isteği
## iki 50'lik yatırım da, farklı partilerden gelse de, tamamlar).
func invest_request_remaining(province_id: String) -> float:
	var req: Dictionary = invest_requests.get(province_id, {})
	if req.is_empty() or bool(req.get("done", false)):
		return 0.0
	return maxf(0.0, float(req["amount"]) - float(req.get("paid", 0.0)))

## Yatırım isteklerini yalnız HÜKÜMET partileri görür (0.0.321): muhalefet ve
## koalisyondan düşen parti haritada ve il menüsünde görmez.
func sees_invest_requests(peer_id: int) -> bool:
	return has_approval() and is_government_party(peer_id)

## İsteğin süresi: oynama sırasında kalan sıra sayısı (bu sıra dahil) / tur
## başındaki sıra sayısı. Haritadaki pasta bu kadar dilimden oluşur.
func request_turns() -> Vector2i:
	var total := maxi(1, turn_order.size())
	return Vector2i(clampi(total - current_turn_index, 1, total), total)

## Yeni tur: hükümet varken il sayısı / REQUEST_PROVINCES_PER (en az REQUEST_MIN)
## il, vekil sayısına göre küçük ya da büyük yatırım ister.
func _roll_invest_requests() -> void:
	invest_requests = {}
	if not has_approval() or _province_ids.is_empty():
		return
	var count := maxi(PublicOpinion.REQUEST_MIN, int(roundf(float(_province_ids.size()) / float(PublicOpinion.REQUEST_PROVINCES_PER))))
	var pool: Array = _province_ids.duplicate()
	for province_id in active_disaster().get("provinces", []):
		pool.erase(province_id)
	_shuffle(pool)
	var average := average_province_seats()
	for province_id in pool.slice(0, mini(count, pool.size())):
		var tier := 1 if province_seat_count(String(province_id)) > average else 0
		invest_requests[String(province_id)] = {"amount": invest_tier_cost(tier), "done": false}

## Hükümet kurulunca bu turun istekleri hemen seçilir (tur başını beklemez).
func _ensure_invest_requests() -> void:
	if invest_requests.is_empty():
		_roll_invest_requests()

func _fulfil_invest_request(province_id: String, amount: float) -> void:
	var req: Dictionary = invest_requests.get(province_id, {})
	if req.is_empty() or bool(req.get("done", false)) or amount <= 0.0:
		return
	req["paid"] = float(req.get("paid", 0.0)) + amount
	if float(req["paid"]) + 0.001 < float(req["amount"]):
		_pending_log.append({"text": L.t("%s yatırım isteği: %s / %s karşılandı.") % [_province_name(province_id),
			Economy.money_full(float(req["paid"])), Economy.money_full(float(req["amount"]))],
			"peer_id": -1, "province": province_id, "kind": "invest"})
		return
	req["done"] = true
	_approval_add(L.t("%s yatırım isteği karşılandı") % _province_name(province_id), PublicOpinion.APPROVAL_REQUEST_DONE)
	_pending_log.append({"text": L.t("%s yatırım isteği karşılandı: hükümet onayı tur sonunda artacak.") % _province_name(province_id),
		"peer_id": -1, "province": province_id, "kind": "invest"})

## Tur bitti: karşılanmayan her istek onayı düşürür; hükümet ortakları o ilde
## bakanlık paylarına göre il puanı kaybeder.
func _settle_invest_requests() -> void:
	if not has_approval():
		invest_requests = {}
		return
	var missed: PackedStringArray = []
	for province_id in invest_requests.keys():
		if bool(invest_requests[province_id].get("done", false)) or not has_province(String(province_id)):
			continue
		missed.append(_province_name(String(province_id)))
		_approval_add(L.t("%s yatırım isteği karşılanmadı") % _province_name(String(province_id)), PublicOpinion.APPROVAL_REQUEST_MISSED)
		for pid in GovernmentManager.government_party_ids():
			_add_local(String(province_id), int(pid), PublicOpinion.REQUEST_MISSED_LOCAL * quota_share(int(pid)))
	if not missed.is_empty():
		_pending_log.append({"text": L.t("Karşılanmayan yatırım istekleri: %s. Hükümet bu illerde oy kaybetti.") % ", ".join(missed),
			"peer_id": -1, "province": "", "kind": "invest"})

## Tur içindeki bir olayın onaya etkisi: tur sonunda topluca OY olarak yazılır
## (olay puanı × APPROVAL_EVENT_NATIONAL × bakanlık payı); onay oy değişiminden
## hesaplandığı için ona da yansır. target verilirse yalnız o parti etkilenir.
func _approval_add(text: String, amount: float, target: int = -1) -> void:
	if not has_approval() or is_zero_approx(amount):
		return
	var pending: Array = approval.get("pending", [])
	pending.append({"text": text, "amount": amount, "peer": target})
	approval["pending"] = pending

func _settle_approval() -> void:
	if not has_approval():
		return
	var before := approval_value()
	var parts: PackedStringArray = []
	var gov_ids := GovernmentManager.government_party_ids()
	for item in approval.get("pending", []):
		var amount := float(item["amount"])
		var target := int(item.get("peer", -1))
		for pid in gov_ids:
			if target == -1 or int(pid) == target:
				_add_national(int(pid), amount * PublicOpinion.APPROVAL_EVENT_NATIONAL * quota_share(int(pid)))
		parts.append(String(item["text"]))
	# Onay %50'nin altındaysa hükümette kalmak oy kaybettirir (önceki onayla).
	for pid in gov_ids:
		_add_national(int(pid), approval_national(int(pid)))
	approval["pending"] = []
	var value := _approval_from_votes()
	var history: Array = approval.get("history", [])
	history.append(value)
	while history.size() > PublicOpinion.APPROVAL_HISTORY:
		history.pop_front()
	approval["value"] = value
	approval["delta"] = value - before
	approval["history"] = history
	var text := L.t("Hükümet onayı %%%s (%s).") % [L.dec(value, 0), _signed_points(value - before)]
	if not parts.is_empty():
		text = L.t("Hükümet onayı %%%s (%s): %s.") % [L.dec(value, 0), _signed_points(value - before), ", ".join(parts)]
	_pending_log.append({"text": text, "peer_id": -1, "province": "", "kind": "government"})

static func _signed_points(amount: float) -> String:
	return ("+" if amount >= 0.0 else "−") + L.dec(absf(amount), 0)

## Krizli grubun yasası: geçerse onay artar; HAYIR diyen hükümet partisi
## bakanlık payı oranında ağır kaybettirir; hükümetin HAYIR'ıyla düşerse ek eksi.
func _crisis_law_approval(votes: Dictionary, passed: bool, gov_ids: Array) -> void:
	if not has_approval():
		return
	if passed:
		_approval_add(L.t("Kriz yasası geçti"), PublicOpinion.APPROVAL_CRISIS_LAW_PASSED)
	var said_no := false
	for voter in votes.keys():
		var pid := party_of(int(voter))
		if int(voter) != pid or not gov_ids.has(pid):
			continue
		if GovernmentManager.normalize_vote(votes[voter]) == GovernmentManager.VOTE_NO:
			said_no = true
			_approval_add(L.t("%s kriz yasasına HAYIR dedi") % _party_name(pid), PublicOpinion.APPROVAL_CRISIS_LAW_NO, pid)
	if said_no and not passed:
		_approval_add(L.t("Kriz yasası hükümet oylarıyla düştü"), PublicOpinion.APPROVAL_CRISIS_LAW_FAILED)

func active_disaster() -> Dictionary:
	return disaster.get("active", {})

func has_disaster() -> bool:
	return not active_disaster().is_empty()

## Bu oyuncunun partisinin bu afete şimdiye kadar yaptığı yardım (milyon ¤).
func disaster_aid_of(peer_id: int) -> float:
	return float((active_disaster().get("aid", {}) as Dictionary).get(party_of(peer_id), 0.0))

## Yardım tutarlarının üst sınırları: {"party_max", "state_max", "state_allowed"}
## (AID_STEP'e yuvarlanmış). Devlet payı hükümet partisinin hazine kotasıyla sınırlı.
func aid_limits(peer_id: int) -> Dictionary:
	# 0.0.238: devlet hazinesi yalnız yatırım içindir; afet yardımı parti kasasından.
	return {"party_max": Disaster.snap_amount(funds_of(peer_id)), "state_max": 0.0, "state_allowed": false}

## Yardım neden yapılamıyor ("" = yapılabilir). Tutarlar verilmezse (< 0)
## sadece "en az AID_MIN ödenebiliyor mu" bakılır.
func aid_block_reason(peer_id: int, party_m: float = -1.0, state_m: float = -1.0) -> String:
	if not has_disaster():
		return L.t("Şu an yardım bekleyen bir afet yok.")
	if not can_choose_main_action(peer_id):
		return L.t("Sıra sende değil.")
	var lim := aid_limits(peer_id)
	if party_m < 0.0 or state_m < 0.0:
		if float(lim["party_max"]) + float(lim["state_max"]) < Disaster.AID_MIN:
			return L.t("Yardım için en az %s gerekir.") % Economy.money_full(Disaster.AID_MIN)
		return ""
	if party_m + state_m < Disaster.AID_MIN - 0.001:
		return L.t("Yardım için en az %s gerekir.") % Economy.money_full(Disaster.AID_MIN)
	if not is_equal_approx(Disaster.snap_amount(party_m + 0.001), party_m) or not is_equal_approx(Disaster.snap_amount(state_m + 0.001), state_m):
		return L.t("Tutar %s adımlarla seçilir.") % Economy.money_full(Disaster.AID_STEP)
	if state_m > 0.0 and not bool(lim["state_allowed"]):
		return L.t("Afet yardımı parti kasasından yapılır; devlet hazinesi yalnız yatırım içindir.")
	if state_m > state_treasury() + 0.001:
		return L.t("Devlet hazinesi yetmiyor (%s var).") % Economy.money_full(state_treasury())
	if state_m > state_quota(peer_id) + 0.001:
		return L.t("Bu dönemki hazine kotan yetmiyor (%s kaldı).") % Economy.money_full(state_quota(peer_id))
	if party_m > funds_of(peer_id) + 0.001:
		return L.t("Parti kasası yetmiyor (%s gerekir).") % GameRules.cost_text(party_m)
	return ""

func can_aid(peer_id: int, party_m: float = -1.0, state_m: float = -1.0) -> bool:
	return aid_block_reason(peer_id, party_m, state_m) == ""

## YARDIM GÖTÜR: party_m parti kasasından, state_m devlet hazinesinden (milyon ¤).
func aid(party_m: float, state_m: float) -> void:
	if not can_aid(multiplayer.get_unique_id(), party_m, state_m):
		return
	if _is_authority():
		_apply_aid_move(multiplayer.get_unique_id(), party_m, state_m)
	else:
		_request_aid.rpc_id(1, party_m, state_m)

@rpc("any_peer", "reliable")
func _request_aid(party_m: float, state_m: float) -> void:
	if not MultiplayerManager.is_host:
		return
	_apply_aid_move(multiplayer.get_remote_sender_id(), party_m, state_m)

func _apply_aid_move(peer_id: int, party_m: float, state_m: float) -> void:
	if not can_aid(peer_id, party_m, state_m):
		return
	var active := active_disaster()
	if peer_id == current_turn_peer_id():
		_flow_for(peer_id)["aid_for"] = int(active.get("id", 0))
	var provinces: Array = active.get("provinces", [])
	var total := party_m + state_m
	funds[peer_id] = funds_of(peer_id) - party_m
	var before := state_treasury()
	if state_m > 0.0:
		_spend_quota(peer_id, state_m)
		economy["treasury"] = before - state_m
	var pid := party_of(peer_id)
	stat_add(peer_id, "aid", total)
	var aid_map: Dictionary = active.get("aid", {})
	var prev := float(aid_map.get(pid, 0.0))
	aid_map[pid] = prev + total
	active["aid"] = aid_map
	var gain := Disaster.local_gain(prev, prev + total, provinces.size())
	for province_id in provinces:
		# 0.0.327: ildeki teşkilat yardımın etkisini büyütür (×1,5 / ×3).
		_add_local(String(province_id), peer_id, gain * PublicOpinion.org_action_mult(organization_level(String(province_id), peer_id)))
		_log_province(String(province_id), L.t("%s yardımı — %s getirdi (%s)") % [
			Disaster.title(String(active["kind"])), _party_name(peer_id), Economy.money_full(total)])
	_add_national(peer_id, Disaster.national_gain(prev, prev + total))
	var message := L.t("%s, afet bölgesi %s iline %s yardım götürdü.") % [_party_name(peer_id), _province_name(String(provinces[0])), Economy.money_full(total)] 		if provinces.size() == 1 else L.t("%s, afetteki %d ile %s yardım götürdü.") % [_party_name(peer_id), provinces.size(), Economy.money_full(total)]
	var event := {"type": "aid", "peer_id": peer_id, "province": String(provinces[0]), "message": message,
		"fx": {"provinces": provinces.duplicate()}}
	if state_m > 0.0:
		event["econ"] = {"kind": "invest", "peer_id": peer_id, "province": String(provinces[0]), "cost": state_m,
			"party_cost": party_m, "before": before, "after": state_treasury()}
	_push_state(event)

## Tur başı (host): TUR OLAYI zarı (bkz. _crisis_due). Kriz, _schedule_agenda'da açılır.
func _roll_round_event(after_election: bool) -> void:
	_crisis_due = false
	var roll := _rng.randi_range(0, 2)
	if after_election and roll == 1:
		roll = 0 if _rng.randf() < 0.5 else 2
	if roll == 1 and last_election_round > 0:
		start_disaster(Disaster.pick_kind(_rng))
	elif roll == 2:
		_crisis_due = true

## Afeti başlatır (testler de doğrudan çağırır). Dönüş: etkilenen iller.
func start_disaster(kind: String, provinces: Array = []) -> Array:
	if last_election_round <= 0:
		return []
	if provinces.is_empty():
		provinces = Disaster.pick_region(kind, _rng, GameMap.province_ids())
	if provinces.is_empty():
		return []
	var id := int(disaster.get("next_id", 1))
	disaster["next_id"] = id + 1
	disaster["active"] = {"id": id, "kind": kind, "provinces": provinces, "round": round_number, "aid": {}}
	var names: Array = []
	for province_id in provinces:
		names.append(_province_name(String(province_id)))
		_log_province(String(province_id), L.t("%s afeti") % Disaster.title(kind))
	_pending_log.append({"text": L.t("AFET: %s — %s. Bu tur boyunca YARDIM hamlesiyle bölgeye istendiği kadar yardım edilebilir.") % [
		Disaster.title(kind), ", ".join(PackedStringArray(names))], "peer_id": -1, "province": String(provinces[0]), "kind": "disaster"})
	_pending_disaster_fx = {"id": id, "kind": kind, "provinces": provinces}
	return provinces

## Tur bitti: afet sona erer, kimin ne kadar yardım ettiği loga düşer.
func _end_disaster() -> void:
	var active := active_disaster()
	if active.is_empty():
		return
	var aid_map: Dictionary = active.get("aid", {})
	var text := ""
	if aid_map.is_empty():
		text = L.t("%s afeti sona erdi: bölgeye hiçbir parti yardım götürmedi.") % Disaster.title(String(active["kind"]))
	else:
		var parts: Array = []
		var ids: Array = aid_map.keys()
		ids.sort_custom(func(a, b): return float(aid_map[a]) > float(aid_map[b]))
		for pid in ids:
			parts.append("%s %s" % [_party_name(int(pid)), Economy.money_full(float(aid_map[pid]))])
		text = L.t("%s afeti sona erdi. Yardımlar: %s.") % [Disaster.title(String(active["kind"])), ", ".join(PackedStringArray(parts))]
	_pending_log.append({"text": text, "peer_id": -1, "province": String((active.get("provinces", [""]) as Array)[0]), "kind": "disaster"})
	disaster["active"] = {}
	# Hükümet ortaklarının toplam yardımı muhalefetinkinden fazlaysa onay artar, değilse düşer.
	if has_approval():
		var gov_ids := GovernmentManager.government_party_ids()
		var gov_aid := 0.0
		var opp_aid := 0.0
		for pid in aid_map.keys():
			if gov_ids.has(int(pid)):
				gov_aid += float(aid_map[pid])
			else:
				opp_aid += float(aid_map[pid])
		if gov_aid > opp_aid:
			_approval_add(L.t("Afet yardımı"), PublicOpinion.APPROVAL_DISASTER_MORE)
		elif gov_aid < opp_aid or gov_aid <= 0.0:
			_approval_add(L.t("Afet yardımı yetersiz"), PublicOpinion.APPROVAL_DISASTER_LESS)

## Yatırım hamlesi: sadece hükümet partileri; tamamı DEVLET HAZİNESİNDEN
## (partinin bu dönemki hazine kotası yetmezse yapılamaz).
## state: devletin payı (0..1); -1 = uygun bir paylaşım var mı.
func can_invest(peer_id: int, province_id: String = "", state: float = -1.0, tier: int = DEFAULT_TIER) -> bool:
	if not (can_choose_main_action(peer_id) and is_government_party(peer_id) and not is_party_member(peer_id)
			and (province_id == "" or has_province(province_id))):
		return false
	if tier < 0 or tier >= INVEST_TIERS.size():
		return false
	return _funding_ok(funding_range(peer_id, "invest", invest_tier_cost(tier)), state)

# --- Finansman paylaşımı ------------------------------------------------------

## Hamlenin finansmanı: MİTİNG her zaman parti kasasından. YATIRIM (0.0.314)
## devlet hazinesi (partinin hazine kotası, bakanlık payına göre) ile parti
## kasası arasında bölünebilir; varsayılan: kotanın izin verdiği en yüksek
## devlet payı. {"kind", "total", "min", "max" (devlet payı), "default",
## "state_allowed"}. min > max ise ödenemez.
func funding_range(peer_id: int, kind: String, total: float = -1.0) -> Dictionary:
	if total <= 0.0:
		total = Economy.INVEST_COST if kind == "invest" else float(GameRules.MITING_FUNDS_COST)
	if kind == "invest":
		var state_allowed := is_government_party(peer_id) and not is_party_member(peer_id) and not PartyManager.is_independent(peer_id)
		if not state_allowed:
			return {"kind": kind, "total": total, "min": 1.0, "max": 0.0, "default": 1.0, "state_allowed": false}
		# Devlet payı kotayı aşamaz (aşağı yuvarlanır); kalan parti kasasından
		# ödenir, kasanın yetmediği kadar devlet payı şart (yukarı yuvarlanır).
		var step := Economy.FUND_STEP
		var hi := floorf(minf(1.0, state_quota(peer_id) / total) / step + 0.001) * step
		var lo := ceilf(maxf(0.0, 1.0 - funds_of(peer_id) / total) / step - 0.001) * step
		return {"kind": kind, "total": total, "min": clampf(lo, 0.0, 1.0), "max": clampf(hi, 0.0, 1.0),
			"default": clampf(hi, 0.0, 1.0), "state_allowed": true}
	var affordable := funds_of(peer_id) >= total - 0.001
	return {"kind": kind, "total": total, "min": 0.0 if affordable else 1.0, "max": 0.0, "default": 0.0, "state_allowed": false}

static func _funding_ok(r: Dictionary, state: float) -> bool:
	if float(r["min"]) > float(r["max"]) + 0.0001:
		return false
	if state < 0.0:
		return true
	var s := Economy.snap_share(state)
	return s >= float(r["min"]) - 0.0001 and s <= float(r["max"]) + 0.0001

## Paylaşım neden ödenemiyor ("" = ödenebilir).
func funding_block_reason(peer_id: int, kind: String, state: float, total: float = -1.0) -> String:
	var r := funding_range(peer_id, kind, total)
	var split := Economy.split_cost(float(r["total"]), state)
	if float(split["state"]) > state_treasury() + 0.001:
		return L.t("Devlet hazinesi yetmiyor (%s var).") % Economy.money_full(state_treasury())
	if float(split["state"]) > state_quota(peer_id) + 0.001:
		return L.t("Bu dönemki hazine kotan yetmiyor (%s kaldı).") % Economy.money_full(state_quota(peer_id))
	if float(split["state"]) > 0.0 and not bool(r["state_allowed"]):
		return L.t("Devlet hazinesini sadece hükümet partileri kullanabilir.")
	if float(split["party"]) > funds_of(peer_id) + 0.001:
		return L.t("Parti kasası yetmiyor (%s gerekir).") % GameRules.cost_text(float(split["party"]))
	return ""

## Mecliste en az bir vekili var mı? (Vekilsiz parti oy veremez, yasa ve
## gensoru veremez, vekil çalamaz.)
func has_seats(peer_id: int) -> bool:
	return int(last_seats.get(party_of(peer_id), 0)) > 0

## Gensoru hamlesi: muhalefet, hükümet görevdeyken HER ZAMAN (0.0.360'a kadar
## hükümetin salt çoğunluğu kaybetmesi gerekiyordu).
func can_censure(peer_id: int) -> bool:
	if president != -1 or not finalists.is_empty():
		return false
	return can_choose_main_action(peer_id) and not is_party_member(peer_id) and funds_of(peer_id) >= GameRules.CENSURE_FUNDS_COST and has_seats(peer_id) \
		and GovernmentManager.phase == GovernmentManager.Phase.GOVERNING and GovernmentManager.has_government() \
		and not is_government_party(peer_id) and _parl_stage_ok(peer_id, "censure")

## ERKEN SEÇİM hamlesi: meclis gerekir, oylama açık olmamalı, zaten erken
## seçim kararı yoksa.
func can_early_election(peer_id: int) -> bool:
	return can_choose_main_action(peer_id) and not is_party_member(peer_id) and funds_of(peer_id) >= GameRules.EARLY_ELECTION_FUNDS_COST \
		and has_seats(peer_id) and not early_election_pending and GovernmentManager.can_submit_law() 		and not early_request_used(peer_id) and not election_this_round() and _parl_stage_ok(peer_id, "law")

## Seçim zaten BU turun sonunda mı? (Son turda erken seçim önergesi anlamsız.)
func election_this_round() -> bool:
	return nominations_reopened or not finalists.is_empty() or GameRules.is_election_round(round_number) or round_number >= GameRules.MAX_ROUNDS

## Partisi bu seçim aralığında erken seçim önergesi verdi mi?
func early_request_used(peer_id: int) -> bool:
	var last := int(early_requests.get(party_of(peer_id), -999))
	return round_number - last < GameRules.ELECTION_INTERVAL

func early_election() -> void:
	if not can_early_election(multiplayer.get_unique_id()):
		return
	if _is_authority():
		_apply_early_election_move(multiplayer.get_unique_id())
	else:
		_request_early_election.rpc_id(1)

func _apply_early_election_move(peer_id: int) -> void:
	if not can_early_election(peer_id):
		return
	_note_main_action(peer_id)
	funds[peer_id] = funds_of(peer_id) - GameRules.EARLY_ELECTION_FUNDS_COST
	early_requests[party_of(peer_id)] = round_number
	_push_state({"type": "early_election", "peer_id": peer_id,
		"message": L.t("%s erken seçim önergesi verdi: meclis oylaması başladı.") % _party_name(peer_id)})
	GovernmentManager.submit_early_election(peer_id)

@rpc("any_peer", "reliable")
func _request_early_election() -> void:
	if MultiplayerManager.is_host:
		_apply_early_election_move(multiplayer.get_remote_sender_id())

## Popülizm etkin mi (1 / 0)? 0.0.380: SIRA BAŞINA: kartı oynayan partinin
## sırası bitince söner (bkz. _advance_turn). Ad eski çağrılar için duruyor.
func populism_rounds_left(peer_id: int) -> int:
	return 1 if populism.has(party_of(peer_id)) else 0

## Popülizmi o sırada etkin partiler (sol paneldeki parlayan kartlar).
func populism_active(pid: int) -> bool:
	return populism.has(pid)

## Miting hamlesi: seçilen ilde güç (provokasyon riskiyle).
## state: devlet payı; 0.0.238'den beri miting hep parti kasasından (yalnız
## 0 geçerli); -1 = ödenebilir mi.
func can_miting(peer_id: int, province_id: String = "", state: float = -1.0, tier: int = DEFAULT_MITING_TIER, smear_target: int = -1) -> bool:
	if not can_choose_main_action(peer_id) or not valid_tier(tier):
		return false
	if smear_target != -1 and (province_id == "" or not can_smear(peer_id, smear_target, province_id)):
		return false
	if not _funding_ok(funding_range(peer_id, "miting", miting_tier_cost(tier)), state):
		return false
	# BAĞIMSIZ siyasetçinin teşkilatı yoktur: her ilde miting yapabilir.
	if PartyManager.is_independent(peer_id):
		return province_id == "" or has_province(province_id)
	# 0.0.269: miting için ilde TEŞKİLAT şart (eskiden teşkilatsız miting az getiriyordu).
	return province_id == "" or (has_province(province_id) and organization_level(province_id, peer_id) > 0)

## MİTİNG HEDEFİ (0.0.282): seçmen grubu seçmek ZORUNLU ve teşkilattan
## bağımsız. İllerin vekil sayısı ortalaması en yakın tam sayıya yuvarlanır;
## ortalamanın altında vekil çıkaran ilde 1, ortalama ve üstünde 2 grup hedeflenir.
func miting_focus_slots(_peer_id: int, province_id: String) -> int:
	return 2 if province_seat_count(province_id) >= average_province_seats() else 1

func miting_preset_focus(peer_id: int, province_id: String, reinforce: bool) -> Array:
	var groups := VoterGroups.groups_by_population(province_profile(province_id))
	if not reinforce:
		# 0.0.398: "yeni seçmen" de ideolojiye yaslanır: ildeki seçmen ×
		# partinin o gruptaki kimlik çarpanı (zıt gruba miting az tutar).
		var profile := province_profile(province_id)
		var value := {}
		for group in groups:
			value[group] = VoterGroups.group_count(profile, group) * miting_identity_mult(party_of(peer_id), group)
		groups.sort_custom(func(a, b): return float(value[a]) > float(value[b]))
	if reinforce:
		_vb_ensure()
		var pid := party_of(peer_id)
		var pi := int(_vb_index.get(province_id, -1))
		if pi >= 0 and voter_base.has(pid):
			var arr: PackedFloat32Array = voter_base[pid]
			var value := {}
			for group in groups:
				var i := _vb_i(pi, VoterGroups.GROUP_IDS.find(group), 0)
				var rates := miting_loyalty_rates(pid, province_id, group, miting_focus_slots(peer_id, province_id))
				value[group] = arr[i] * rates.x + arr[i + 1] * rates.y * 2.0
			groups.sort_custom(func(a, b): return float(value[a]) > float(value[b]))
	return groups.slice(0, miting_focus_slots(peer_id, province_id))

func average_province_seats() -> int:
	if _province_seat_counts.is_empty():
		return 0
	var total := 0
	for province_id in _province_seat_counts:
		total += int(_province_seat_counts[province_id])
	return int(roundf(float(total) / float(_province_seat_counts.size())))

## Hedef grupları tam mı (mitingi düzenlemek için şart).
func miting_focus_complete(peer_id: int, province_id: String, focus: Array) -> bool:
	return _clean_focus(peer_id, province_id, focus).size() == miting_focus_slots(peer_id, province_id)

func _complete_focus(peer_id: int, province_id: String, focus: Array) -> Array:
	var result := _clean_focus(peer_id, province_id, focus)
	var slots := miting_focus_slots(peer_id, province_id)
	for group in BotBrain.miting_focus(peer_id, province_id, slots + result.size()):
		if result.size() >= slots:
			break
		if not result.has(group):
			result.append(group)
	return result

## Odak listesini temizler: geçerli, tekrarsız, en çok hedef sayısı kadar.
func _clean_focus(peer_id: int, province_id: String, focus: Array) -> Array:
	var result: Array = []
	for group in focus:
		if VoterGroups.is_group(String(group)) and not result.has(String(group)) \
				and result.size() < miting_focus_slots(peer_id, province_id):
			result.append(String(group))
	return result

## Ülkedeki grup seçmen sayıları.
func national_group_counts() -> Dictionary:
	return VoterGroups.national_counts(province_voters())

## Mitingin bu ildeki grup kazançları (ham; yorgunluk dahil, azalan getiri hariç).
func miting_group_gains(peer_id: int, province_id: String, focus: Array = [], tier_mult: float = 1.0) -> Array:
	var pid := party_of(peer_id)
	var fatigue: Dictionary = miting_fatigue.get(pid, {})
	var result: Array = []
	for effect in PublicOpinion.miting_gains(province_profile(province_id), national_group_counts(),
			_miting_mult(peer_id, province_id) * tier_mult, focus):
		var group := String(effect["group"])
		result.append({"group": group, "gain": float(effect["gain"]) * PublicOpinion.miting_fatigue_mult(float(fatigue.get(group, 0.0)))
			* miting_identity_mult(pid, group)})
	return result

## Mitingin bu gruptaki ideolojik kimlik çarpanı (PublicOpinion.identity_mult).
func miting_identity_mult(pid: int, group: String) -> float:
	return PublicOpinion.identity_mult(PartyManager.groups_of(pid), group, PartyManager.data_of(pid).get("core", []))

func _miting_mult(peer_id: int, province_id: String) -> float:
	var mult := PublicOpinion.miting_org_mult(organization_level(province_id, peer_id))
	return mult

## Partinin herhangi bir ilde teskilati var mi? (miting/karalama on sarti)
func has_organization_anywhere(peer_id: int) -> bool:
	peer_id = party_of(peer_id)
	for province_id in organizations.keys():
		if organization_level(String(province_id), peer_id) > 0:
			return true
	return false

func can_build_organization(peer_id: int, province_id: String) -> bool:
	if PartyManager.is_independent(peer_id) or is_party_member(peer_id):
		return false  # bağımsızın teşkilatı olmaz; üye teşkilat kuramaz
	return can_choose_main_action(peer_id) and funds_of(peer_id) >= org_cost_for(peer_id, province_id) \
		and has_province(province_id) and organization_level(province_id, peer_id) < GameRules.ORG_MAX_LEVEL

## Bir partiden vekil çalınabilir mi? Kendinden çalınamaz, meclis dışı partiden
## çalınamaz ve hedefin en az 2 vekili olmalı (1'in altına DÜŞÜRÜLEMEZ).
func is_valid_steal_target(peer_id: int, target_peer_id: int) -> bool:
	if target_peer_id == -1 or party_of(target_peer_id) == party_of(peer_id):
		return false
	# Meclis dışı parti de vekil çalabilir (ilk seçimden sonra), ama etkisi
	# YARI YARIYA (bkz. steal_efficiency) ve bu ceza sonraki seçime kadar sürer.
	if last_seats.is_empty():
		return false
	# Hedefin vekili çalınacak sayıdan azsa hepsi gidebilir (0'a iner).
	return has_seats(target_peer_id)

## SEÇİMDE BARAJ ALTINDA KALAN parti çaldığı vekillerin yarısını alır. Kart
## sayesinde meclise girse bile ceza sonraki seçime kadar devam eder — ölçüt
## son SEÇİMDEKİ sonuç (election_seats), o anki vekil sayısı değil.
func steal_efficiency(peer_id: int) -> float:
	if int(election_seats.get(party_of(peer_id), 0)) > 0:
		return 1.0
	return PublicOpinion.STEAL_OUTSIDER_EFFICIENCY

## Bu parti son seçimde meclis dışında mı kaldı?
func is_outside_parliament(peer_id: int) -> bool:
	return int(election_seats.get(party_of(peer_id), 0)) <= 0

## Bu kart şu an bu hedeflerle oynanabilir mi? (Host doğrulaması ve UI.)
func can_play_card(peer_id: int, card_type: String, target_peer_id: int = -1, target_province: String = "") -> bool:
	if is_party_member(peer_id) or CardPresets.PACKS.has(card_type):
		return false
	if card_type == CardPresets.EARLY_ELECTION_CARD_TYPE:
		return false  # artık hamle (bkz. can_early_election)
	if CardPresets.needs_target(card_type):
		return is_valid_steal_target(peer_id, target_peer_id)
	# Hedef PARTİ: kendi partin olamaz.
	var other_party := target_peer_id != -1 and party_ids().has(party_of(target_peer_id)) \
		and not PartyManager.same_party(target_peer_id, peer_id)
	if card_type == CardPresets.EPIC_ORGANIZATION:
		return has_province(target_province) and organization_level(target_province, peer_id) == GameRules.ORG_MAX_LEVEL
	if card_type == CardPresets.REPUTATION_CARD_TYPE:
		return other_party
	if card_type == CardPresets.REBELLION_CARD_TYPE:
		return other_party and has_seats(target_peer_id)
	if card_type == CardPresets.PROPAGANDA_CARD_TYPE:
		# 0.0.237: karalama yine tek başına oynanır (karta dokun / sürükle → il → parti).
		return can_smear(peer_id, target_peer_id, target_province)
	if CardPresets.needs_province_target(card_type):
		if not has_province(target_province):
			return false
		if card_type == CardPresets.MITING_CARD_TYPE:
			# Miting kartı da teşkilat ister.
			return organization_level(target_province, peer_id) > 0
		return true
	if card_type == CardPresets.INVEST_CARD_TYPE or CardPresets.is_censure_card(card_type):
		return false  # artık hamle (bkz. invest / censure)
	return true

## KARALAMA (mitingin içinde): kart elde, hedef başka parti,
## ilde teşkilat (bağımsızın teşkilatı yoktur, her ilde yapabilir).
func can_smear(peer_id: int, target_peer_id: int, province_id: String) -> bool:
	if not (inventories.get(peer_id, []) as Array).has(CardPresets.PROPAGANDA_CARD_TYPE) or is_party_member(peer_id):
		return false
	if target_peer_id == -1 or not party_ids().has(party_of(target_peer_id)) or PartyManager.same_party(target_peer_id, peer_id):
		return false
	return has_province(province_id) and (organization_level(province_id, peer_id) > 0 or PartyManager.is_independent(peer_id))

## Bu ilde karalama yapılabilecek partiler (kart eldeyse).
func smear_targets(peer_id: int, province_id: String) -> Array:
	var result: Array = []
	for pid in party_ids():
		if can_smear(peer_id, int(pid), province_id):
			result.append(int(pid))
	return result

# --- Güç sorguları ------------------------------------------------------------

## GİDİŞAT: şimdi seçim olsa beklenen ulusal oy − son seçimdeki oy (yüzde
## puanı). Seçim yoksa beklenen oy − 0. Botlar erken seçim kararında kullanır.
func vote_trend(peer_id: int) -> float:
	var pid := party_of(peer_id)
	if last_vote_shares.is_empty():
		return 0.0
	return float(_expected_national().get(pid, 0.0)) * 100.0 - float(last_vote_shares.get(pid, 0.0))

func _release_secret_news() -> void:
	if _secret_news.is_empty():
		return
	var news := _secret_news.duplicate(true)
	_secret_news.clear()
	# Sunum sırası oyun RNG'sini ve oyun kurallarını etkilemez.
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in range(news.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var item = news[i]
		news[i] = news[j]
		news[j] = item
	_push_state({"type": "secret_news", "news": news})


## İllerin seçmen profilleri (oyun başında üretilir). Oyun kurulmamışsa
## (testler, editör) örnek profillere düşer.
func province_voters() -> Dictionary:
	if province_profiles.is_empty():
		return ElectionModel.load_province_voters()
	return province_profiles

func province_profile(province_id: String) -> Dictionary:
	return province_voters().get(province_id, {})

## Partinin seçimde kullanılan grup yakınlıkları.
func effective_groups(peer_id: int) -> Dictionary:
	return PartyManager.groups_of(party_of(peer_id))

## Partinin bu ildeki GRUP UYUMU (0..100, 50 nötr).
func appeal_of(province_id: String, peer_id: int) -> float:
	return VoterGroups.appeal(effective_groups(peer_id), province_profile(province_id))

# --- Ekonomi sorguları ---------------------------------------------------------

func tax_level() -> int:
	return int(economy.get("tax", Economy.START_TAX))

func state_treasury() -> float:
	return float(economy.get("treasury", 0.0))

## HAZİNE KOTASI: hükümet partileri devlet hazinesini BAKANLIK PUANLARIYLA
## ORANTILI paylaşır. Her parti bir dönemde, dönem başındaki hazinenin
## (puanı / hükümetteki toplam puan) kadarını harcayabilir; aşanını kendi
## kasasından öder. Sırada önce oynayan ortak hazineyi tek başına bitiremez.
## Harcanmayan kota dönem sonunda yanar (hazine olduğu gibi devreder).
func state_quota(peer_id: int) -> float:
	if not is_government_party(peer_id) or is_party_member(peer_id) or PartyManager.is_independent(peer_id):
		return 0.0
	var pid := party_of(peer_id)
	var left := quota_base() * quota_share(pid) - float(_quota_spent().get(pid, 0.0))
	return clampf(left, 0.0, state_treasury())

## Partinin hazinedeki payı: bakanlık puanı / hükümet partilerinin toplam puanı.
func quota_share(pid: int) -> float:
	var ids := GovernmentManager.government_party_ids()
	if not ids.has(pid):
		return 0.0
	var total := 0
	for gid in ids:
		total += GovernmentManager.round_points_of(int(gid))
	if total <= 0:
		return 1.0 / float(ids.size())
	return float(GovernmentManager.round_points_of(pid)) / float(total)

## Kotanın hesaplandığı hazine: bu dönem ilk harcamadan önceki tutar.
func quota_base() -> float:
	if int(economy.get("quota_round", -1)) == round_number:
		return float(economy.get("quota_base", 0.0))
	return state_treasury()

func _quota_spent() -> Dictionary:
	if int(economy.get("quota_round", -1)) == round_number:
		return economy.get("quota_spent", {})
	return {}

## Devlet hazinesinden harcamayı partinin kotasına yazar (hazineden düşmeden ÖNCE).
func _spend_quota(peer_id: int, amount: float) -> void:
	if amount <= 0.0:
		return
	if int(economy.get("quota_round", -1)) != round_number:
		economy["quota_round"] = round_number
		economy["quota_base"] = state_treasury()
		economy["quota_spent"] = {}
	var spent: Dictionary = economy["quota_spent"]
	var pid := party_of(peer_id)
	spent[pid] = float(spent.get(pid, 0.0)) + amount

## Bu tur sonunda hazineye girecek vergi geliri.
func expected_revenue(level: int = -1) -> float:
	return Economy.revenue(tax_level() if level < 0 else level)

## VERGİ ÇARPANI (0.0.259): seçim döngüsünde bu tur kaçıncı tur (1..aralık).
## Seçime yaklaştıkça vergi seçmene daha çok yansır.
func tax_cycle_mult() -> int:
	var interval := maxi(1, GameRules.ELECTION_INTERVAL)
	var left := maxi(0, next_election_round() - round_number)
	return clampi(interval - left, 1, interval)

## Tur sonunda hükümete yazılan toplam vergi etkisi (ulusal puan).
func tax_turn_effect(level: int = -1) -> float:
	return Economy.tax_turn_effect(tax_level() if level < 0 else level, tax_cycle_mult())

## Bu partinin tur sonundaki vergi payı (hükümette değilse 0): bakanlık puanı
## payı.
func tax_turn_effect_of(peer_id: int, level: int = -1) -> float:
	var pid := party_of(peer_id)
	if not GovernmentManager.has_government() or not GovernmentManager.government_party_ids().has(pid):
		return 0.0
	return tax_turn_effect(level) * quota_share(pid)

## Tur sonunda, seçimden önce, vergi hükümet partilerine bir kez yazılır.
func _apply_tax_tick() -> void:
	if not GovernmentManager.has_government():
		return
	for pid in GovernmentManager.government_party_ids():
		var amount := tax_turn_effect_of(int(pid))
		if amount != 0.0:
			_add_national(int(pid), amount)

## Partinin bekleyen (henüz gerçekleşmemiş) yatırım dilimleri: [{province,
## amount, rounds_left}] — sadece kendi payı.
func pending_investments(peer_id: int) -> Array:
	var pid := party_of(peer_id)
	var result: Array = []
	for entry in economy.get("investments", []):
		var amounts: Dictionary = entry.get("amounts", {})
		if amounts.has(pid):
			result.append({"province": String(entry["province"]), "amount": float(amounts[pid]),
				"rounds_left": int(entry["rounds_left"]), "investor": int(entry.get("party", -1))})
	return result

## İki partinin seçmen grubu yakınlığı: 1 aynı profil, 0 çok farklı.
func group_closeness(a: int, b: int) -> float:
	return VoterGroups.party_closeness(PartyManager.groups_of(party_of(a)), PartyManager.groups_of(party_of(b)))

func organization_level(province_id: String, peer_id: int) -> int:
	return int(organizations.get(province_id, {}).get(party_of(peer_id), 0))

## İL BİLGİSİ TEŞKİLATA BAĞLI (0.0.327; sadece o partinin arayüzü gösterir):
##   1. seviye: ilin SEÇMEN GRUPLARI görünür (seçmen haritası, profil),
##   2. seviye: GÜÇ de görünür — partilerin ve kendi oy oranın (anket, güç
##   haritası). Teşkilatsız ilde ikisi de kapalı.
func sees_province_groups(peer_id: int, province_id: String) -> bool:
	return organization_level(province_id, peer_id) >= 1 or PartyManager.is_independent(peer_id)

func sees_province_strength(peer_id: int, province_id: String) -> bool:
	return organization_level(province_id, peer_id) >= 1

## Anket sapması (−1: anket yok). İlk seviye teşkilat sapmasız anket verir.
func poll_error(peer_id: int, province_id: String) -> float:
	return GameRules.POLL_ERROR_HIGH if sees_province_strength(peer_id, province_id) else -1.0

## Anlık, sapmasız il tahmini. Anket henüz açılmadıysa boş sözlük.
func province_poll(peer_id: int, province_id: String) -> Dictionary:
	if not sees_province_strength(peer_id, province_id):
		return {}
	return province_projection(province_id)

## Tahminlerde (güç haritası, anket) barajı geçmesi beklenen partiler: gürültüsüz
## beklenen ulusal oyu baraj ve üstü olanlar (seçimle aynı kural; kimse
## geçemezse herkes).
func projected_eligible() -> Array:
	var national := {}
	var total := 0.0
	_vb_ensure()
	var parties := _election_parties()
	for province_id in _province_ids:
		var seats := float(province_seat_count(province_id))
		var shares := _expected_province_shares(province_id, parties)
		for peer_id in shares.keys():
			national[peer_id] = float(national.get(peer_id, 0.0)) + float(shares[peer_id]) * seats
		total += seats
	var eligible: Array = []
	for peer_id in parties:
		if total > 0.0 and float(national.get(peer_id, 0.0)) / total >= MultiplayerManager.election_threshold:
			eligible.append(peer_id)
	if eligible.is_empty():
		eligible = parties
	return eligible

## Gürültüsüz beklenen il payları (peer -> yüzde): bağlı seçmen + kararsızların
## sandığa giden kısmı eşit bölünür (bkz. ElectionModel.voter_shares).
func expected_province_shares(province_id: String) -> Dictionary:
	_vb_ensure()
	return _expected_province_shares(province_id, _election_parties())

func _election_parties() -> Array:
	return _vb_parties()

func _expected_province_shares(province_id: String, parties: Array) -> Dictionary:
	var shares := ElectionModel.voter_shares(_vb_province_state(province_id, parties), parties, {})
	for pid in shares.keys():
		shares[pid] = float(shares[pid]) * 100.0
	return shares

## Gürültüsüz beklenen ulusal paylar (toplam 1). Aynı kare içinde önbellekli:
## bir harita çizimi 67 kez sormasın.
var _national_cache_frame := -1
var _national_cache: Dictionary = {}
func _expected_national() -> Dictionary:
	if _national_cache_frame == Engine.get_process_frames() and not _national_cache.is_empty():
		return _national_cache
	var profiles := {}
	var seats := {}
	for province_id in _province_ids:
		profiles[province_id] = province_profile(province_id)
		seats[province_id] = province_seat_count(province_id)
	var national := {}
	var total := 0.0
	for province_id in _province_ids:
		var n := float(province_profile(province_id).get("_electorate", province_seat_count(province_id)))
		var shares := expected_province_shares(province_id)
		for peer_id in shares.keys():
			national[peer_id] = float(national.get(peer_id, 0.0)) + float(shares[peer_id]) / 100.0 * n
		total += n
	if total > 0.0:
		for peer_id in national.keys():
			national[peer_id] = float(national[peer_id]) / total
	_national_cache = national
	_national_cache_frame = Engine.get_process_frames()
	return _national_cache

## Şimdi seçim olsa bu ilde: peer_id -> {"percent", "seats"} (gürültüsüz beklenen
## oylar, ildeki vekiller D'Hondt ile; baraj yok sayılır). Gözcü raporu için.
func province_projection(province_id: String) -> Dictionary:
	var shares := expected_province_shares(province_id)
	var alloc := ElectionModel.allocate(shares, projected_eligible(), province_seat_count(province_id))
	var result := {}
	for peer_id in party_ids():
		result[peer_id] = {"percent": float(shares.get(peer_id, 0.0)), "seats": int(alloc.get(peer_id, 0))}
	return result

## Güç haritası: bu partinin ANKETİ olan illerde (teşkilat 1+) anlık seçim
## tahmini: province_id -> {peer_id -> {"percent", "seats", "quotient"},
## "seat_count"}. quotient: ildeki son kazanan D'Hondt bölümü (bir vekile ne
## kadar yakın olunduğunu ölçmek için). viewer = -1: tüm iller, gürültüsüz.
func projection_all(viewer: int = -1) -> Dictionary:
	var eligible: Array = []
	var result := {}
	var parties_now := party_ids()
	for province_id in _province_ids:
		if viewer != -1 and not sees_province_strength(viewer, province_id):
			continue
		if eligible.is_empty():
			eligible = projected_eligible()
		var seat_count := province_seat_count(province_id)
		var shares := expected_province_shares(province_id)
		var alloc := ElectionModel.allocate(shares, eligible, seat_count)
		var last_quotient := INF
		for peer_id in parties_now:
			var won := int(alloc.get(peer_id, 0))
			if won > 0:
				last_quotient = minf(last_quotient, float(shares.get(peer_id, 0.0)) / float(won))
		var entry := {}
		for peer_id in parties_now:
			entry[peer_id] = {"percent": float(shares.get(peer_id, 0.0)), "seats": int(alloc.get(peer_id, 0)),
				"quotient": last_quotient}
		entry["seat_count"] = seat_count
		result[province_id] = entry
	return result

## Ülke genelinde yarışan partilerin seçimdeki grup yakınlıkları.
## BAĞIMSIZLAR dahil değil: sadece en güçlü oldukları ilde aday olurlar
## (bkz. _add_independent_seats).
func _group_profiles() -> Dictionary:
	var result := {}
	for peer_id in party_ids():
		if PartyManager.is_independent(peer_id):
			continue
		result[peer_id] = effective_groups(peer_id)
	return result

# --- Olay logu -----------------------------------------------------------------

## Loga kayıt ekler. peer_id: hamleyi yapan parti (-1: sistem), province:
## olayın geçtiği il ("" = yok), kind: olay türü (odak simgesi seçilir).
## Oyuncuların gördüğü logda gösterilmeyen olay türleri (konsolda görünür).
## SEÇİMİN SİYASİ ANLAMI (bir parti için, tek cümle): oy oranının bir önceki
## seçime göre değişimi ve birinci çıktığı il sayısı GERÇEK sonuçlardan
## okunur, sözcüğe çevrilir. İlk seçimde karşılaştırma yoktur.
func election_trend(pid: int) -> String:
	if not last_vote_shares.has(pid) or PartyManager.is_independent(pid):
		return ""
	var name := _party_name(pid)
	var now := float(last_vote_shares.get(pid, 0.0))
	var wins := 0
	for province_id in last_province_results.keys():
		var results: Dictionary = last_province_results[province_id]
		var best := -1
		var best_share := -1.0
		for other in results.keys():
			var share := float((results[other] as Dictionary).get("percent", 0.0))
			if share > best_share:
				best_share = share
				best = int(other)
		if best == pid:
			wins += 1
	var where := ""
	if wins >= 10:
		where = L.t(" ve birçok ilde birinci")
	elif wins > 0:
		where = L.t(" ve %d ilde birinci") % wins
	if not previous_vote_shares.has(pid):
		return L.t("%s ilk seçiminde %%%s oy aldı%s.") % [name, String.num(now, 1).replace(".", ","), where]
	var diff := now - float(previous_vote_shares[pid])
	if absf(diff) < 1.0:
		return L.t("%s oy oranını korudu%s.") % [name, where]
	if diff > 0.0:
		return "%s %s%s." % [name, L.t("güçlü bir yükseliş yakaladı") if diff >= 5.0 else L.t("halk desteğini artırdı"), where]
	return "%s %s%s." % [name, L.t("ağır bir kan kaybı yaşadı") if diff <= -5.0 else "geriledi", where]

## Eski sürüm kayıtlarındaki kart adları ve yeni karşılıkları.
const OLD_CARD_TYPES := {"mana_bonusu": "bagis_kampanyasi", "mana_bonusu_guclu": "bagis_kampanyasi", "bagis_kampanyasi_guclu": "bagis_kampanyasi"}
## Oyundan kaldırılan kartlar: eski kayıttaki ellerden düşer (0.0.232: bonus kart).
## 0.0.356: teşkilat bonusu ve yerel örgütlenme kartları kaldırıldı.
const REMOVED_CARD_TYPES := ["bonus_kart", "teskilat_bonusu", "yerel_orgutlenme", "parti_engeli"]
const PLAYER_HIDDEN_LOG_KINDS := ["bagis_kampanyasi"]
## Olaylar konsola da yazılsın mı (yalnız geliştirme / test sürümünde).
var log_to_console := OS.is_debug_build()

## fx: haritadaki hamle animasyonunun ayrıntısı (yatırım kademesi, teşkilat
## seviyesi, birden çok il...); logdaki odak düğmesi aynı animasyonu oynatır.
func log_event(text: String, peer_id: int = -1, province: String = "", kind: String = "system", fx: Dictionary = {}) -> void:
	if text.strip_edges() == "":
		return
	# ANA (geliştirici) LOG: her şey konsola ve indirilebilir oyun günlüğüne yazılır.
	# 0.0.385: yayın sürümünde konsola yazılmaz (her olayda dosya günlüğüne
	# yazmak hamle anında takılma yapıyordu); full_log yine tutulur.
	if log_to_console:
		print("[LOG r%d] %s" % [round_number, text])
	full_log.append("[%s] %s" % [GameRules.period_label(maxi(1, round_number)), text])
	# Oyuncu logunda gereksiz olanlar (bağış kampanyası) gösterilmez.
	if kind in PLAYER_HIDDEN_LOG_KINDS:
		return
	var entry := {"text": text, "peer_id": peer_id, "province": province, "kind": kind, "round": round_number}
	if not fx.is_empty():
		entry["fx"] = fx
	event_log.append(entry)
	while event_log.size() > EVENT_LOG_LIMIT:
		event_log.pop_front()
	event_logged.emit(entry)

func clear_event_log() -> void:
	event_log.clear()

## Meclis sonuçları ve koalisyon olayları da loga düşer (GovernmentManager
## CardManager'dan sonra yüklendiği için bağlantı ertelenir).
func _connect_log_sources() -> void:
	GovernmentManager.proposal_resolved.connect(func(_accepted: bool, kind: String, proposer: int):
		log_event(GovernmentManager.last_resolution_reason, proposer, "", "vote_" + kind))
	GovernmentManager.coalition_changed.connect(func(text: String):
		log_event(text, -1, "", "coalition"))

## Olay türünden log türü: kart oynandıysa kartın türü.
static func _log_kind(event: Dictionary) -> String:
	var type := String(event.get("type", ""))
	if type == "played":
		return String(event.get("card", "played"))
	return type

# --- Oyun başlangıcı --------------------------------------------------------

## Sadece host çağırır (Parti Kurulum bitip GameScreen'e geçilirken): tüm oyun
## durumunu sıfırlar, illerin seçmen profillerini üretir, oynama sırasını rastgele
## belirler, herkese yayınlar.
func init_game() -> void:
	if not _is_authority():
		return
	_broadcast_snapshot.clear()
	_received_snapshot.clear()
	inventories.clear()
	event_log.clear()
	BotBrain.reset_skills()
	funds = {}
	approval = {}
	invest_requests = {}
	cabinet = {}
	last_cabinet = {}
	cabinet_deck = {}
	_cabinet_due_round = -1
	for peer_id in MultiplayerManager.players.keys():
		inventories[peer_id] = []
		funds[peer_id] = GameRules.FUNDS_START
	turn_order = MultiplayerManager.players.keys().duplicate()
	turn_order.shuffle()
	current_turn_index = 0
	_grant_turn_income()
	law_rounds = {}
	tax_rounds = {}
	constitution_rounds = {}
	early_requests = {}
	previous_vote_shares = {}
	populism = {}
	turmoil = {}
	agenda = {}
	crisis = {}
	_agenda_pairs = []
	miting_fatigue = {}
	election_groups = {}
	axis_history = {}
	game_stats = {}
	economy = Economy.start_state()
	disaster = {}
	_pending_disaster_fx = {}
	national_list = {}
	round_number = 1
	last_election_round = 0
	elections_held = 0
	last_election_was_early = false
	last_vote_shares = {}
	last_seats = {}
	last_province_results = {}
	passed_threshold = []
	election_seats = {}
	early_election_pending = false
	election_anchor = 0
	GameRules.set_election_anchor(0)
	# Erken seçimle uzamış oyun: lobideki uzunluğa dön.
	max_rounds_override = 0
	GameRules.set_max_rounds_override(0)
	_secret_news.clear()
	province_events = {}
	# Her oyunda üretilen ülke herkese tam durumla gönderilir.
	# Lobide tohum girildiyse o ülke, yoksa rastgele (1..999 999 999) bir tohum.
	var map_seed := fixed_map_seed
	# Oyun başlarken (siyasetçi profilinden önce) kesinleşen harita.
	if map_seed == 0:
		map_seed = MultiplayerManager.game_map_seed
	if map_seed == 0 and MultiplayerManager.map_seed != "":
		map_seed = int(MultiplayerManager.map_seed)
	if map_seed == 0:
		map_seed = _rng.randi_range(1, 999999999)
	GameMap.generate_new(map_seed)
	_load_province_seat_counts()
	province_profiles = VoterGroups.generate_profiles(_rng, _province_ids, _province_seat_counts, GameMap.electorate_counts())
	organizations = {}
	# SEÇMEN TABANI: başlangıç hitabından (çekirdek gruplar, geçmiş) kurulur.
	voter_base = {}
	_vb_ready = false
	_vb_ensure()
	credibility = {}
	for peer_id in MultiplayerManager.players.keys():
		credibility[peer_id] = CREDIBILITY_START
	_pick_music_track()
	game_finished = false
	final_ranking = []
	game_end_reason = ""
	_turn_time_left = GameRules.TURN_TIMEOUT
	election_hold_left = 0.0
	_election_hold_until_ms = 0
	_round_end_pending = false
	president = -1
	protocols.clear()
	finalists.clear()
	presidential_result.clear()
	presidential_night = {}
	election_night_mode = "full"
	nominations_reopened = false
	final_election_pending = false
	GovernmentManager.reset()
	# Yeni oyun: sayım yöntemi lobide seçilendir (0.0.361; önceden D'Hondt'a
	# sıfırlanıyor, lobi seçimi yok sayılıyordu).
	MultiplayerManager._set_seat_method(MultiplayerManager.seat_method)
	if not _is_local_only():
		MultiplayerManager._sync_seat_method.rpc(MultiplayerManager.seat_method)
	_push_state({"type": "full"}, true)

## SİYASETÇİ PROFİLİ (bkz. PoliticianPresets): iş insanı ek para, belediye
## başkanı rastgele illerde teşkilat alır. (Memleket 0.0.319'da kalktı.)
## Oyun başı: başlangıç teşkilatları (belediye başkanı) o illerde seçmen
## olarak yazılır (teşkilat kurmakla aynı kural, bkz. _apply_organization).
## Belediye başkanı: il sayısının MAYOR_ORG_SHARE'i kadar (en az 1) rastgele
## ilde 1. seviye teşkilat (teşkilatlı iller hariç).
func _pick_music_track() -> void:
	var tracks: Array = AudioManager.GAME_TRACKS
	music_track = String(tracks[_rng.randi() % tracks.size()])

func credibility_of(peer_id: int) -> float:
	return float(credibility.get(peer_id, CREDIBILITY_START))

## Bir önceki seçime göre oy kaybeden partinin genel başkanı güven kaybeder
## (ilk seçimde kıyas yok). Oy yüzdeleri puan cinsinden (ör. 23.4).
static func credibility_drop(old_share: float, new_share: float) -> float:
	var loss := old_share - new_share
	if loss <= 0.0:
		return 0.0
	return CREDIBILITY_DROP_BASE + CREDIBILITY_DROP_PER_POINT * loss

func _update_credibility(old_shares: Dictionary, new_shares: Dictionary) -> void:
	for peer_id in new_shares.keys():
		if not old_shares.has(peer_id):
			continue
		var drop := credibility_drop(float(old_shares[peer_id]), float(new_shares[peer_id]))
		if drop > 0.0:
			credibility[peer_id] = clampf(credibility_of(int(peer_id)) - drop, 0.0, CREDIBILITY_MAX)

## Oyundan ayrılınca YEREL oyun durumunu temizler (ağ yayını yok).
func abandon_game() -> void:
	inventories = {}
	event_log = []
	turn_order = []
	current_turn_index = 0
	round_number = 1
	last_election_round = 0
	elections_held = 0
	last_election_was_early = false
	last_vote_shares = {}
	last_seats = {}
	last_province_results = {}
	passed_threshold = []
	election_seats = {}
	early_election_pending = false
	election_anchor = 0
	GameRules.set_election_anchor(0)
	max_rounds_override = 0
	GameRules.set_max_rounds_override(0)
	_secret_news.clear()
	province_events = {}
	province_profiles = {}
	miting_fatigue = {}
	election_groups = {}
	economy = Economy.start_state()
	organizations = {}
	turmoil = {}
	credibility = {}
	funds = {}
	game_finished = false
	final_ranking = []
	game_end_reason = ""
	_round_end_pending = false

# --- Oyuncu eylemleri -------------------------------------------------------

## Bu oyuncu için desteden çekilebilecek kartlar ve ağırlıkları.
##   - karalama her zaman,
##   - popülizm ve bağış kampanyası her zaman,
##   - vekil çalma ilk seçimden (meclis oluştuktan) sonra.
func _draw_weights(peer_id: int = -1) -> Dictionary:
	var weights := {}
	for pool in CardPresets.RARITY_POOLS:
		for card_type in pool:
			if last_seats.is_empty() and card_type in ["steal_weak", "steal_strong", "isyan"]:
				continue
			if card_type == "populizm" and peer_id != -1 and populism_rounds_left(peer_id) > 0:
				continue
			weights[card_type] = 1.0
	return weights

func _pick_pack_card(peer_id: int, rarity_weights: Array) -> String:
	var possible := _draw_weights(peer_id)
	var weights := {}
	for tier in rarity_weights.size():
		if rarity_weights[tier] <= 0:
			continue
		var available: Array = CardPresets.RARITY_POOLS[tier].filter(func(card): return possible.has(card))
		for card in available:
			weights[card] = float(rarity_weights[tier]) / available.size()
	return CardPresets.weighted_pick(weights, _rng)

func _open_pack(peer_id: int, pack_id: String, draws: Array, messages: PackedStringArray, append: bool = false) -> void:
	var pack: Dictionary = CardPresets.PACKS[pack_id]
	var slots: Array = pack["slots"].duplicate()
	if pack.has("bonus") and _rng.randf() < 0.5:
		slots.append(pack["bonus"])
	for slot in slots:
		if card_count(peer_id) >= MAX_HAND_SIZE:
			break
		_resolve_draw(peer_id, _pick_pack_card(peer_id, slot), draws, messages, append)

## Geriye uyumluluk / testler: desteye girebilecek kart türleri.
func _draw_pool(peer_id: int = -1) -> Array:
	return _draw_weights(peer_id).keys()

## Sırası gelen oyuncu elindeki bir kartı oynar (hand_index: my_inventory()
## içindeki sırası).
##   target_peer_id  : vekil çalma ve karalamada hedef parti.
##   target_province : il kartlarında ZORUNLU.
func play_card(hand_index: int, target_peer_id: int = -1, target_province: String = "") -> void:
	if _is_local_only() and turn_order.is_empty():
		var id := multiplayer.get_unique_id()
		var hand: Array = inventories.get(id, [])
		if hand_index < 0 or hand_index >= hand.size():
			return
		var card_type: String = hand[hand_index]
		if not can_play_card(id, card_type, target_peer_id, target_province):
			return
		card_played.emit(-1 if is_anonymous_card(card_type) and id != multiplayer.get_unique_id() else id, card_type)
		hand.remove_at(hand_index)
		_apply_card_effect(id, card_type, target_peer_id, target_province)
		inventories_updated.emit()
		return
	if not can_act():
		return
	if _is_authority():
		_apply_play(multiplayer.get_unique_id(), hand_index, target_peer_id, target_province)
	else:
		_request_play.rpc_id(1, hand_index, target_peer_id, target_province)

## Yasa tasarla: law_type = CardPresets.law_type(seçmen grubu).
func propose_law(law_type: String) -> void:
	if not can_propose_law(multiplayer.get_unique_id(), law_type):
		return
	if _is_authority():
		_apply_law(multiplayer.get_unique_id(), law_type)
	else:
		_request_law.rpc_id(1, law_type)

## Seçilen ilde il başkanlığı kur / geliştir.
func build_organization(province_id: String) -> void:
	if not can_build_organization(multiplayer.get_unique_id(), province_id):
		return
	if _is_authority():
		_apply_organization(multiplayer.get_unique_id(), province_id)
	else:
		_request_organization.rpc_id(1, province_id)

## Yatırım hamlesi: seçilen ile hükümet yatırımı (INVEST_FUNDS_COST).
func invest(province_id: String, state: float = 1.0, tier: int = DEFAULT_TIER) -> void:
	if not can_invest(multiplayer.get_unique_id(), province_id, state, tier):
		return
	if _is_authority():
		_apply_invest_move(multiplayer.get_unique_id(), province_id, state, tier)
	else:
		_request_invest.rpc_id(1, province_id, state, tier)

## Gensoru hamlesi (CENSURE_FUNDS_COST): meclis oylaması açılır.
func censure() -> void:
	if not can_censure(multiplayer.get_unique_id()):
		return
	if _is_authority():
		_apply_censure_move(multiplayer.get_unique_id())
	else:
		_request_censure.rpc_id(1)

## Miting hamlesi: seçilen ilde miting (MITING_FUNDS_COST). focus: odak gruplar
## (en çok ildeki teşkilat seviyesi kadar).
func miting(province_id: String, state: float = 0.0, focus: Array = [], tier: int = DEFAULT_MITING_TIER, smear_target: int = -1) -> void:
	if not can_miting(multiplayer.get_unique_id(), province_id, state, tier, smear_target):
		return
	if _is_authority():
		_apply_miting_move(multiplayer.get_unique_id(), province_id, state, focus, tier, smear_target)
	else:
		_request_miting.rpc_id(1, province_id, state, focus, tier, smear_target)

## "Turu Bitir": sırayı bir sonraki oyuncuya devreder.
func pass_turn() -> void:
	if turn_order.is_empty() or not can_act():
		return
	if _is_authority():
		_apply_pass(multiplayer.get_unique_id(), true)
	else:
		_request_pass.rpc_id(1)

## İstemci: tam durumu host'tan ister (heartbeat sürüm uyuşmazlığında).
func request_full_sync() -> void:
	if _is_authority():
		return
	_request_full_sync.rpc_id(1)

# --- Host tarafı: uygulama --------------------------------------------------

func _apply_play(peer_id: int, hand_index: int, target_peer_id: int = -1, target_province: String = "") -> void:
	if is_turn_blocked() or peer_id != current_turn_peer_id():
		return
	var hand: Array = inventories.get(peer_id, [])
	if hand_index < 0 or hand_index >= hand.size():
		return
	var card_type: String = hand[hand_index]
	# Geçersiz hedefle / şartsız oynanan kart elde kalır, boşa harcanmaz.
	if not can_play_card(peer_id, card_type, target_peer_id, target_province):
		return
	_note_main_action(peer_id)
	var anonymous := is_anonymous_card(card_type)
	if not anonymous:
		card_played.emit(peer_id, card_type)
	hand.remove_at(hand_index)
	_event_message = ""
	_card_fx = {}
	var seats_changed_now := _apply_card_effect(peer_id, card_type, target_peer_id, target_province)
	var event := {"type": "played", "peer_id": peer_id, "card": card_type,
		"target": target_peer_id, "province": target_province,
		"seats_changed": seats_changed_now}
	if not _card_fx.is_empty():
		event["fx"] = _card_fx
	if _event_message != "":
		event["message"] = _event_message
	if anonymous:
		event["peer_id"] = target_peer_id
		event["actor_hidden"] = true
		_secret_news.append(event)
		# Herkese giden olayda kart, hedef ve mesaj bulunmaz.
		event = {"type": "sync"}
		if peer_id == multiplayer.get_unique_id():
			card_played.emit(peer_id, card_type)
		elif peer_id > 0 and not _is_local_only():
			_secret_play_confirmed.rpc_id(peer_id, card_type)
	# Hiçbir kart sırayı devretmez; tur sadece "Turu Bitir" ya da süreyle biter.
	_push_state(event, seats_changed_now)
	
## Turu bitir (voluntary=false: süre doldu). Bağış kampanyası yok.
func _apply_pass(peer_id: int, voluntary: bool = true) -> void:
	if is_turn_blocked() or peer_id != current_turn_peer_id():
		return
	var wrapped := _advance_turn()
	_push_state({"type": "passed", "peer_id": peer_id})
	_finish_round_if_needed(wrapped)

## Bu oyuncunun partisinden bu dönem sırası henüz gelmemiş bir üye var mı?
func _party_member_later_this_round(peer_id: int) -> bool:
	for i in range(current_turn_index + 1, turn_order.size()):
		var other := int(turn_order[i])
		if other != peer_id and PartyManager.same_party(other, peer_id):
			return true
	return false

func _apply_law(peer_id: int, law_type: String) -> void:
	if not can_propose_law(peer_id, law_type):
		return
	_event_message = ""
	_note_main_action(peer_id)
	if not GovernmentManager.submit_law(peer_id, law_type):
		return
	# 0.0.300: yasa sekmesi kapanmaz; her yasa türü (grup, vergi, anayasa,
	# erken seçim) turda birer kez sunulur.
	funds[peer_id] = funds_of(peer_id) - law_funds_cost(peer_id, law_type)
	if CardPresets.is_tax_law(law_type):
		tax_rounds[party_of(peer_id)] = round_number
	else:
		law_rounds[party_of(peer_id)] = round_number
	var event := {"type": "law", "peer_id": peer_id, "law": law_type}
	if _event_message != "":
		event["message"] = _event_message
	_push_state(event)

func _apply_organization(peer_id: int, province_id: String) -> void:
	if not can_build_organization(peer_id, province_id):
		return
	_note_main_action(peer_id)
	funds[peer_id] = funds_of(peer_id) - org_cost_for(peer_id, province_id)
	var level := organization_level(province_id, peer_id) + 1
	_set_organization_level(peer_id, province_id, level)
	_push_state({"type": "organization", "peer_id": peer_id, "province": province_id, "fx": {"level": level},
		"message": L.t("%s, %s teşkilatını %d. seviyeye çıkardı.") % [_actor_name(peer_id), _province_name(province_id), level]})

func _set_organization_level(peer_id: int, province_id: String, level: int) -> void:
	var entry: Dictionary = organizations.get(province_id, {})
	entry[party_of(peer_id)] = level
	organizations[province_id] = entry
	_national_cache_frame = -1
	_log_province(province_id, L.t("%s teşkilatı · Seviye %d") % [_party_name(peer_id), level])
	if level == 1:
		_add_local(province_id, peer_id, PublicOpinion.org_activity(level), true)
		_ease_turmoil(peer_id, PublicOpinion.TURMOIL_EASE_ORG)

## state: devletin payı (varsayılan tamamı devletten, eski kural). Bedel
## TEK SEFER düşer: devlet payı hazineden, parti payı (+ sabit hamle bedeli)
## parti kasasından; gerçek paylaşım kayda geçer.
func _apply_invest_move(peer_id: int, province_id: String, state: float = 1.0, tier: int = DEFAULT_TIER) -> void:
	if not can_invest(peer_id, province_id, state, tier):
		return
	var amount := invest_tier_cost(tier)
	_note_main_action(peer_id)
	_flow_for(peer_id)
	var split := Economy.split_cost(amount, state)
	funds[peer_id] = funds_of(peer_id) - float(split["party"])
	_spend_quota(peer_id, float(split["state"]))
	var before := state_treasury()
	economy["treasury"] = before - float(split["state"])
	_event_message = ""
	_apply_investment(peer_id, province_id, amount)
	_fulfil_invest_request(province_id, amount)
	_push_state({"type": "invest", "peer_id": peer_id, "province": province_id, "message": _event_message, "fx": {"tier": tier},
		"econ": {"kind": "invest", "peer_id": peer_id, "province": province_id, "cost": float(split["state"]),
			"party_cost": float(split["party"]), "before": before, "after": state_treasury()}})

func _apply_censure_move(peer_id: int) -> void:
	if not can_censure(peer_id):
		return
	stat_add(peer_id, "censures")
	_note_main_action(peer_id)
	_parl_close(peer_id, "censure")
	funds[peer_id] = funds_of(peer_id) - GameRules.CENSURE_FUNDS_COST
	_push_state({"type": "censure", "peer_id": peer_id,
		"message": L.t("%s hükümete gensoru verdi: meclis oylaması başladı.") % _party_name(peer_id)})
	GovernmentManager.submit_censure(peer_id)

## tier: bütçe kademesi (MITING_TIERS); smear_target: mitingte karalanacak
## parti (-1 = yok). Karalama ayrı hak tüketmez; kart ancak miting
## gerçekleşince düşer (kartların bedeli yok).
func _apply_miting_move(peer_id: int, province_id: String, state: float = 0.0, focus: Array = [],
		tier: int = DEFAULT_MITING_TIER, smear_target: int = -1) -> void:
	if not can_miting(peer_id, province_id, state, tier, smear_target):
		return
	# Arayüz hedef seçimini zorunlu tutar; eksik gelirse (eski istemci, test)
	# kalan yerler partinin en uygun gruplarıyla dolar: her miting hedeflidir.
	focus = _complete_focus(peer_id, province_id, focus)
	_note_main_action(peer_id)
	_flow_for(peer_id)
	var total := miting_tier_cost(tier)
	var split := Economy.split_cost(total, state)
	funds[peer_id] = funds_of(peer_id) - float(split["party"])
	_spend_quota(peer_id, float(split["state"]))
	var before := state_treasury()
	economy["treasury"] = before - float(split["state"])
	if float(split["state"]) > 0.0:
		economy_event.emit({"kind": "invest", "cost": float(split["state"]), "before": before, "after": state_treasury()})
	_event_message = ""
	_apply_miting(peer_id, province_id, focus, miting_tier_mult(tier))
	var miting_message := _event_message
	if smear_target != -1:
		var hand: Array = inventories.get(peer_id, [])
		hand.erase(CardPresets.PROPAGANDA_CARD_TYPE)
		_event_message = ""
		_apply_propaganda(peer_id, smear_target, province_id)
		miting_message += " " + L.t("Kürsüden %s'a yüklendi.") % _party_name(smear_target)
		_event_message = miting_message
	# Bağımsızın ve üyenin mitingi kendi güvenilirliğini de artırır.
	if PartyManager.is_independent(peer_id) or is_party_member(peer_id):
		credibility_add(peer_id, MITING_CREDIBILITY)
	_push_state({"type": "miting", "peer_id": peer_id, "province": province_id, "message": _event_message,
		"tier": tier, "smear": smear_target})

## ANONİM KARTLAR: kaset ve iç karışıklık. Oynayanın adı mesajda, log
## simgesinde ve kart animasyonunda gizlidir (hedef görünür).
static func is_anonymous_card(card_type: String) -> bool:
	return card_type in [CardPresets.REPUTATION_CARD_TYPE, CardPresets.REBELLION_CARD_TYPE]

## Kartın haritadaki animasyon ayrıntısı (destansı teşkilat: seviye 3).
var _card_fx := {}

## Kartın etkisini uygular. Milletvekili dağılımı değiştiyse true döner.
## Herkese duyurulacak bir sonuç varsa _event_message'a yazar.
func _apply_card_effect(peer_id: int, card_type: String, target_peer_id: int = -1, target_province: String = "") -> bool:
	if CardPresets.needs_target(card_type):
		return _apply_steal(peer_id, target_peer_id, card_type)
	match card_type:
		CardPresets.REPUTATION_CARD_TYPE:
			_apply_reputation(peer_id, target_peer_id)
		CardPresets.REBELLION_CARD_TYPE:
			stat_add(target_peer_id, "bad")
			_stat_deed("isyan", peer_id, target_peer_id)
			_add_national(target_peer_id, -PublicOpinion.REBELLION_NATIONAL_DAMAGE)
			_add_turmoil(target_peer_id, PublicOpinion.TURMOIL_REBELLION)
			var moved := _redistribute_rebellion(peer_id, target_peer_id)
			_event_message = L.t("%s iç karışıklık nedeniyle destek kaybetti. %d milletvekili diğer partilere dağıldı.") % [_party_name(target_peer_id), moved]
			return moved > 0
		CardPresets.EPIC_ORGANIZATION:
			_set_organization_level(peer_id, target_province, GameRules.ORG_EPIC_LEVEL)
			_card_fx = {"level": GameRules.ORG_EPIC_LEVEL}
			_event_message = L.t("%s, %s ilinde destansı teşkilat kurdu.") % [_actor_name(peer_id), _province_name(target_province)]
		CardPresets.EARLY_ELECTION_CARD_TYPE:
			GovernmentManager.submit_early_election(peer_id)
			_event_message = L.t("%s erken seçim önergesi verdi.") % _party_name(peer_id)
		CardPresets.POPULISM_CARD_TYPE:
			populism[party_of(peer_id)] = peer_id
			_event_message = L.t("%s popülizme başladı: bu sıra hamleleri daha etkili.") % _party_name(peer_id)
		CardPresets.FUNDS_BONUS_CARD_TYPE:
			var donation := GameRules.FUNDS_BONUS_AMOUNT
			funds[peer_id] = funds_of(peer_id) + donation
			_event_message = L.t("%s bağış kampanyası yaptı (+%s).") % [_party_name(peer_id), GameRules.cost_text(donation)]
		CardPresets.PROPAGANDA_CARD_TYPE:
			_apply_propaganda(peer_id, target_peer_id, target_province)
		CardPresets.POLL_CARD_TYPE:
			# 0.0.300: anket elde bekler, oyuncu istediği an kullanır.
			polls[peer_id] = {"round": round_number, "parties": national_poll_snapshot(peer_id)}
			_event_message = L.t("%s ülke geneli bir anket yaptırdı.") % _party_name(peer_id)
	return false

func _party_name(peer_id: int) -> String:
	return PartyManager.data_of(peer_id).get("name", "?")

## Olay metinlerinde hamleyi yapan: "Takma ad (Parti)" (0.0.365).
func _actor_name(peer_id: int) -> String:
	var nick := PoliticianPresets.display_name(peer_id)
	if nick == "" or nick == "?":
		return _party_name(peer_id)
	return "%s (%s)" % [nick, _party_name(peer_id)]

func _province_name(province_id: String) -> String:
	return GameMap.name_of(province_id)

## Miting: ildeki grupların bir kısmı seçmen olarak kazanılır (nüfusla
## orantılı, kalıcı). 0.0.285: provokasyon riski kalktı, miting hep işler.
func _apply_miting(peer_id: int, province_id: String, focus: Array = [], tier_mult: float = 1.0) -> void:
	stat_add(peer_id, "mitings")
	var moved := _apply_miting_positioning(peer_id, province_id, focus, tier_mult)
	_log_province(province_id, L.t("%s miting yaptı") % _party_name(peer_id))
	_ease_turmoil(peer_id, PublicOpinion.TURMOIL_EASE_MITING)
	_event_message = L.t("%s, %s'da miting yaptı.") % [_actor_name(peer_id), _province_name(province_id)]
	if moved != "":
		_event_message += L.t(" Hitabı %s.") % moved

## MİTİNGİN SİYASİ HİTABI: ildeki her grubun nüfusla orantılı bir kısmı
## kazanılır (odak gruplarda daha çok), diğer partilerden ve kararsızlardan
## alınır. Yorgunluk (aynı gruba art arda miting), azalan getiri ve çekirdek
## çarpanı uygulanır. Popülizm kazancı büyütür.
## Dönüş: kısa özet ("odak: Emekliler") ya da "".
func _apply_miting_positioning(peer_id: int, province_id: String, focus: Array = [], tier_mult: float = 1.0) -> String:
	var pid := party_of(peer_id)
	if PartyManager.is_independent(pid):
		return _apply_miting_positioning_legacy(peer_id, province_id, focus, tier_mult)
	var fatigue: Dictionary = miting_fatigue.get(pid, {})
	# SEÇMEN TABANI (0.0.228): ildeki seçmenin bir kısmı çekilir (bkz. _vb_miting).
	var gains := _vb_miting(pid, province_id, focus, _miting_mult(peer_id, province_id) * tier_mult * _own_effect(pid, 1.0), tier_mult)
	var national := national_group_counts()
	for group in gains.keys():
		var points := float(gains[group]) / maxf(1.0, float(national.get(group, 1.0))) * 100.0
		if points > 0.0:
			fatigue[group] = float(fatigue.get(group, 0.0)) + points
	if not fatigue.is_empty():
		miting_fatigue[pid] = fatigue
	if focus.is_empty():
		return ""
	var names: PackedStringArray = []
	for group in focus:
		names.append(VoterGroups.title(String(group)))
	return L.t("odak: %s") % ", ".join(names)

## Bağımsız siyasetçi seçmen tabanına girmez: eski hitap hesabı.
func _apply_miting_positioning_legacy(peer_id: int, province_id: String, focus: Array = [], tier_mult: float = 1.0) -> String:
	var pid := party_of(peer_id)
	var changes: Array = []
	for effect in miting_group_gains(peer_id, province_id, focus, tier_mult):
		changes.append({"peer": pid, "group": String(effect["group"]), "amount": _own_effect(pid, float(effect["gain"]))})
	PartyManager.apply_group_deltas(changes)
	return ""

## "1,8" gibi kısa sayı.
static func _num(value: float) -> String:
	return String.num(snappedf(value, 0.1), 1).replace(".", ",")

## Yatırım: getiren parti daha çok, hükümet ortakları daha az kazanır.
## İldeki bütün gruplardan seçmen; grup yakınlığına (ideolojiye) dokunmaz.
## Popülizm yatırımı büyütmez. Etkinin INVEST_IMMEDIATE'i hemen, kalanı
## sonraki INVEST_DELAY_ROUNDS tur sonunda dilim dilim gelir (bekleyen
## dilimler economy["investments"]'ta; seçimde sadece gelmiş olan sayılır).
## Yatırımın parti başına payı (toplam 1): INVEST_OWN_SHARE getirene, kalanı
## hükümet partilerine makam puanlarıyla orantılı. Makam puanı yoksa hepsi getirene.
func investment_shares(investor: int) -> Dictionary:
	var total := 1.0
	var shares := {investor: total * PublicOpinion.INVEST_OWN_SHARE}
	var rest := total - float(shares[investor])
	var points := {}
	var sum := 0
	for pid in GovernmentManager.government_party_ids():
		var p := GovernmentManager.round_points_of(int(pid))
		if p > 0:
			points[int(pid)] = p
			sum += p
	if sum <= 0:
		shares[investor] = total
		return shares
	for pid in points:
		shares[pid] = float(shares.get(pid, 0.0)) + rest * float(points[pid]) / float(sum)
	return shares

func _apply_investment(peer_id: int, province_id: String, amount: float = Economy.INVEST_COST) -> void:
	stat_add(peer_id, "invest", amount)
	var investor := party_of(peer_id)
	var scale := Economy.invest_scale(amount)
	var shares := investment_shares(investor)
	# SEÇMEN: yatırım ideolojiye bakmaz; ildeki BÜTÜN gruplardan seçmeni
	# getirene ve makam sahiplerine çeker. INVEST_IMMEDIATE kadarı hemen, kalanı
	# (varsa) sonraki dönemlerde eşit dilimlerle gelir (later: parti -> dilim ölçeği).
	var parts := {}
	var share_total := 0.0
	for pid in shares.keys():
		share_total += float(shares[pid])
	var later := {}
	for pid in shares.keys():
		# 0.0.327: her partinin ildeki teşkilatı payını büyütür (×1,5 / ×3).
		parts[int(pid)] = float(shares[pid]) / maxf(0.0001, share_total) 			* PublicOpinion.org_action_mult(organization_level(province_id, int(pid)))
		later[pid] = float(parts[int(pid)]) * scale * (1.0 - Economy.INVEST_IMMEDIATE) / float(Economy.INVEST_DELAY_ROUNDS)
	_vb_invest(province_id, parts, scale * Economy.INVEST_IMMEDIATE)
	if Economy.INVEST_IMMEDIATE < 1.0:
		var pending: Array = economy.get("investments", [])
		pending.append({"province": province_id, "party": investor, "round": round_number,
			"rounds_left": Economy.INVEST_DELAY_ROUNDS, "amounts": later})
		economy["investments"] = pending
	_ease_turmoil(peer_id, PublicOpinion.TURMOIL_EASE_INVEST * minf(1.0, scale))
	_log_province(province_id, L.t("Hükümet yatırımı — %s getirdi (%s)") % [_party_name(peer_id), Economy.money_full(amount)])
	_event_message = L.t("%s, %s'a hükümet yatırımı getirdi: %s.") % [_party_name(peer_id),
		_province_name(province_id), Economy.money_full(amount)]

## Yatırımın ildeki grup kazançları (ham): [{"group", "gain"}], tutarla orantılı.
func investment_group_gains(province_id: String, amount: float = Economy.INVEST_COST) -> Array:
	var result: Array = []
	var national := national_group_counts()
	var profile := province_profile(province_id)
	for group in VoterGroups.GROUP_IDS:
		var here := VoterGroups.group_count(profile, group)
		var total := float(national.get(group, 0.0))
		if here <= 0.0 or total <= 0.0:
			continue
		result.append({"group": group, "gain": PublicOpinion.INVEST_CONVERT * amount / Economy.INVEST_COST * here / total * VoterGroups.AFFINITY_MAX})
	return result

## Partinin her gruptaki TAHMİNİ OY PAYI (0..100): ildeki her grubun oyu
## partiler arasında hitap + kararsızların eşit payı × kamuoyu (ulusal + il)
## çarpanıyla paylaşılır, iller grup seçmeni ağırlığıyla toplanır. Grupların
## (büyüklükleriyle ağırlıklı) ortalaması ülke geneli oy oranına yaklaşır.
## 0.0.363: grubun ülke genelinde KULLANILAN oylarının yüzde kaçı bu partiye
## gider (sandıktaki gibi: bağlı seçmen + sandığa giden kararsızların eşit
## payı). Bir grupta bütün partilerin toplamı %100.
func group_vote_estimates(peer_id: int) -> Dictionary:
	if not PartyManager.is_independent(party_of(peer_id)):
		_vb_ensure()
		var pid_vb := party_of(peer_id)
		var result_vb := {}
		if not voter_base.has(pid_vb):
			return result_vb
		var parties := _vb_parties()
		for gi in VB_GROUPS:
			var mine := 0.0
			var attached_all := 0.0
			var electorate := 0.0
			for pi in _province_ids.size():
				electorate += _vb_count(pi, gi)
				for other in parties:
					if voter_base.has(other):
						var n := _vb_cell(voter_base[other], pi, gi)
						attached_all += n
						if other == pid_vb:
							mine += n
			var turnout := maxf(0.0, electorate - attached_all) * ElectionModel.UNDECIDED_TURNOUT
			var cast := attached_all + turnout
			var share := (mine + turnout / float(maxi(1, parties.size()))) / cast * 100.0 if cast > 0.0 else 0.0
			result_vb[VoterGroups.GROUP_IDS[gi]] = share
		return result_vb
	var pid := party_of(peer_id)
	var parties := _group_profiles()
	var result := {}
	if not parties.has(pid):
		return result
	var profiles := province_voters()
	for group in VoterGroups.GROUP_IDS:
		var votes := 0.0
		var total := 0.0
		for province_id in profiles.keys():
			var count := VoterGroups.group_count(profiles[province_id], group)
			if count <= 0.0:
				continue
			votes += count * float(ElectionModel.shares_in_group(parties, group).get(pid, 0.0))
			total += count
		result[group] = votes / total * 100.0 if total > 0.0 else 0.0
	return result

## TUR SONU (host, tur başına TEK SEFER, seçimden önce): vergi geliri
## hazineye, bekleyen yatırım dilimleri illere gelir. Dönüş: log satırı.
func _advance_economy() -> String:
	Economy.advance(economy)
	var still: Array = []
	for entry in economy.get("investments", []):
		var province_id := String(entry["province"])
		var amounts: Dictionary = entry.get("amounts", {})
		for pid in amounts.keys():
			if PartyManager.parties.has(int(pid)):
				_vb_invest(province_id, {int(pid): 1.0}, float(amounts[pid]))
		entry["rounds_left"] = int(entry["rounds_left"]) - 1
		if int(entry["rounds_left"]) > 0:
			still.append(entry)
		else:
			_log_province(province_id, L.t("%s yatırımı tamamlandı") % _party_name(int(entry.get("party", -1))))
	economy["investments"] = still
	return L.t("Hazineye %s vergi geliri girdi (vergi %s). Hazine: %s.") % [Economy.money_full(float(economy["revenue"])),
		Economy.tax_title(tax_level()), Economy.money_full(state_treasury())]

## KARALAMA: hedefin bu ildeki seçmeninin PROPAGANDA_DEMOTE kadarı bir seviye
## düşer (en zayıf bağlılar kararsızlaşır); karalayan ilde PROPAGANDA_GAIN kadar
## seçmen kazanır. Teşkilat çarpanı uygulanır.
func _apply_propaganda(peer_id: int, target_peer_id: int, province_id: String) -> void:
	stat_add(target_peer_id, "bad")
	var org_mult := PublicOpinion.org_action_mult(organization_level(province_id, peer_id))
	var demote := clampf(PublicOpinion.PROPAGANDA_DEMOTE * org_mult \
		* (PublicOpinion.POPULISM_GOOD_MULT if populism_rounds_left(peer_id) > 0 else 1.0), 0.0, 1.0)
	var before := float(vb_province_state(province_id)["attached"].get(party_of(target_peer_id), 0.0))
	_vb_scandal(target_peer_id, province_id, demote)
	var lost := before - float(vb_province_state(province_id)["attached"].get(party_of(target_peer_id), 0.0))
	_add_local(province_id, peer_id, PublicOpinion.PROPAGANDA_GAIN * org_mult, true)
	_log_province(province_id, L.t("%s, %s karşıtı kampanya yaptı (%s ildeki seçmeninin %%%s'ini kaybetti)") % [
		_party_name(peer_id), _party_name(target_peer_id), _party_name(target_peer_id), L.dec(lost / maxf(before, 0.0001) * 100.0, 0)])
	_event_message = L.t("%s, %s'da %s karşıtı karalama kampanyası yaptı.") % [
		_actor_name(peer_id), _province_name(province_id), _party_name(target_peer_id)]

## GovernmentManager, bir yasa oylaması sonuçlanınca (host) çağırır. Etkiler
## ULUSAL GRUP YAKINLIĞINA yazılır (bkz. PublicOpinion yasa kuralları):
##   sunan  : hedef grup +GAIN (kabul / ret), karşıt grup −GAIN × backlash,
##   oy veren genel başkanlar: EVET hedefe, HAYIR karşıt gruba yaklaşır.
##   votes  : peer_id -> GovernmentManager.VOTE_*
##   gov_ids: yasa meclise geldiği andaki hükümet partileri
func apply_law_result(proposer: int, law_type: String, votes: Dictionary, passed: bool, gov_ids: Array) -> void:
	if not _is_authority():
		return
	if passed:
		stat_add(proposer, "laws")
	if CardPresets.is_tax_law(law_type):
		_apply_tax_stance(proposer, CardPresets.tax_law_level(law_type), votes)
		_apply_tax_result(proposer, CardPresets.tax_law_level(law_type), passed)
		return
	var law := CardPresets.law_data(law_type)
	if law.is_empty():
		return
	var group: String = law["group"]
	var opposite: String = law["opposite"]
	var backlash := float(VoterGroups.data(group).get("law_backlash", 0.4))
	# Yasayı OYUNCU sunar, etkiler PARTİSİNE yazılır.
	var proposer_party := party_of(proposer)
	var proposer_in_gov := gov_ids.has(proposer_party)
	var party_votes := _party_vote_shares(votes)
	var gain := (PublicOpinion.LAW_GROUP_GAIN_PASSED if passed else PublicOpinion.LAW_GROUP_GAIN_REJECTED)
	var loss := gain
	# GÜNDEM: gündemdeki gruba yasa sunanın kazancı büyür, kaybı aynı (+9 / −7).
	if crisis_group() == group:
		gain = PublicOpinion.LAW_CRISIS_GAIN_PASSED if passed else PublicOpinion.LAW_CRISIS_GAIN_REJECTED
	var changes: Array = [
		{"peer": proposer_party, "group": group, "amount": _own_effect(proposer_party, gain)},
		{"peer": proposer_party, "group": opposite, "amount": -loss * backlash},
	]
	var crisis_parties: Array = []
	if crisis_group() == group:
		crisis_parties.append(proposer_party)
	# Oy veren partiler (genel başkanın oyu parti çizgisidir).
	for voter in votes.keys():
		var voter_party := party_of(int(voter))
		if voter_party == proposer_party or int(voter) != voter_party:
			continue
		match GovernmentManager.normalize_vote(votes[voter]):
			GovernmentManager.VOTE_YES:
				changes.append({"peer": voter_party, "group": group, "amount": _own_effect(voter_party, PublicOpinion.LAW_VOTE_YES_GAIN)})
				changes.append({"peer": voter_party, "group": opposite, "amount": _own_effect(voter_party, -PublicOpinion.LAW_VOTE_YES_GAIN * backlash)})
				if crisis_group() == group and not crisis_parties.has(voter_party):
					crisis_parties.append(voter_party)
				# İktidar partisi muhalefetin yasasına EVET: gündemi kaptırdı.
				if gov_ids.has(voter_party) and not proposer_in_gov:
					_add_national(voter_party, PublicOpinion.LAW_GOV_YES_ON_OPPOSITION, true)
			GovernmentManager.VOTE_NO:
				changes.append({"peer": voter_party, "group": opposite, "amount": _own_effect(voter_party, PublicOpinion.LAW_VOTE_NO_GAIN)})
				changes.append({"peer": voter_party, "group": group, "amount": _own_effect(voter_party, -PublicOpinion.LAW_VOTE_NO_GAIN * backlash)})
	_shift_law_groups(changes)
	# KOALİSYON UYUMU: başbakanın partisinin yasasına hükümet ortağının oyu
	# ulusal puana yansır (kısmi).
	var pm_party := GovernmentManager.main_gov_peer_id
	if proposer_party == pm_party and pm_party != -1:
		for pid in party_votes.keys():
			var partner := int(pid)
			if partner == proposer_party or not gov_ids.has(partner):
				continue
			for entry in party_votes[pid]:
				var weight := float(entry["weight"])
				match int(entry["choice"]):
					GovernmentManager.VOTE_YES:
						_add_national(partner, PublicOpinion.LAW_PARTNER_YES_NATIONAL * weight)
					GovernmentManager.VOTE_NO:
						_add_national(partner, PublicOpinion.LAW_PARTNER_NO_NATIONAL * weight)
						_add_national(pm_party, PublicOpinion.LAW_PM_PARTNER_NO_NATIONAL * weight)
	var notes := ""
	if crisis_group() == group:
		_crisis_law_approval(votes, passed, gov_ids)
	# KRİZE YANIT: krizin istediği gruba yasa sunan ya da EVET diyen kısmi ulusal destek kazanır.
	if not crisis_parties.is_empty():
		var names: PackedStringArray = []
		for pid in crisis_parties:
			_add_national(int(pid), PublicOpinion.CRISIS_RESPONSE_NATIONAL)
			names.append(_party_name(int(pid)))
		notes += L.t(" Krize yanıt verdi (seçmen kazandı): %s.") % ", ".join(names)
	if passed:
		notes += L.t(" %s +%d puan.") % [_actor_name(proposer), law_pass_score(proposer_in_gov)]
		_ease_turmoil(proposer_party, PublicOpinion.TURMOIL_EASE_LAW)
	_push_state({"type": "opinion", "peer_id": proposer, "message": L.t("%s %s — %s, %s seçmeninde güçlendi%s; %s seçmeninde biraz kaybetti.%s") % [
		law["title"], L.t("KABUL EDİLDİ") if passed else L.t("reddedildi"), _party_name(proposer), law["group_title"],
		"" if passed else L.t(" (vaat olarak, az)"), VoterGroups.title(opposite), notes]})

## VERGİ YASASI TUTUMU (0.0.321): yasa geçse de geçmese de, SUNAN parti o
## kademenin vergi etkisini TAX_PROPOSER_TURNS sıra hükümetteymiş gibi (tek
## başına iktidar sayılır) hemen yaşar. EVET diyenler aynı etkiyi
## TAX_VOTER_TURNS sıra, HAYIR diyenler ters kademenin (yüksek <-> düşük)
## etkisini TAX_VOTER_TURNS sıra yaşar. Çekimser etkilenmez. Ulusal puandır;
## seçime yaklaştıkça büyür (tax_cycle_mult). 0.0.380: oy verenin etkisi
## 1 sıradan 2 sıraya çıktı (evet / hayır demek daha çok hissedilir).
const TAX_PROPOSER_TURNS := 3
const TAX_VOTER_TURNS := 2

func tax_stance_effect(_peer_id: int, level: int, turns: float) -> float:
	return tax_turn_effect(level) * float(turns)

func _apply_tax_stance(proposer: int, level: int, votes: Dictionary) -> void:
	var proposer_party := party_of(proposer)
	_add_national(proposer_party, tax_stance_effect(proposer_party, level, TAX_PROPOSER_TURNS))
	var mirror := Economy.TAX_HIGH - level
	var party_votes := _party_vote_shares(votes)
	for pid in party_votes.keys():
		if int(pid) == proposer_party:
			continue
		var amount := 0.0
		for vote in party_votes[pid]:
			match int(vote["choice"]):
				GovernmentManager.VOTE_YES:
					amount += tax_stance_effect(int(pid), level, TAX_VOTER_TURNS) * float(vote["weight"])
				GovernmentManager.VOTE_NO:
					amount += tax_stance_effect(int(pid), mirror, TAX_VOTER_TURNS) * float(vote["weight"])
		if amount != 0.0:
			_add_national(int(pid), amount)

## VERGİ YASASI sonucu. Kabul: kademe değişir; gelir bir sonraki tur sonundan
## itibaren yeni kademeyle; seçmen etkisi de tur sonunda hükümete yazılır.
func _apply_tax_result(proposer: int, level: int, passed: bool) -> void:
	var old := tax_level()
	var title := CardPresets.card_title(CardPresets.tax_law_type(level))
	if not passed or level == old:
		_push_state({"type": "opinion", "peer_id": proposer, "message": L.t("%s reddedildi — vergiler %s kalıyor.") % [
			title, Economy.tax_title(old)]})
		return
	economy["tax_from"] = old
	economy["tax"] = level
	economy["tax_round"] = round_number
	_ease_turmoil(party_of(proposer), PublicOpinion.TURMOIL_EASE_LAW)
	_push_state({"type": "opinion", "peer_id": proposer, "econ": {"kind": "tax", "from": old, "to": level},
		"message": L.t("%s KABUL EDİLDİ — vergiler %s » %s. Dönem geliri %s » %s. %s +%d puan.") % [
		title, Economy.tax_title(old), Economy.tax_title(level), Economy.money_full(expected_revenue(old)),
		Economy.money_full(expected_revenue(level)), _actor_name(proposer), law_pass_score(true)]})

## Oylar (oyuncu -> oy) partiye göre: parti -> [{"choice", "weight"}]; weight,
## oyuncunun partinin vekillerinden yönettiği pay (tek kişilik partide 1).
func _party_vote_shares(votes: Dictionary) -> Dictionary:
	var result := {}
	for voter in votes.keys():
		var pid := party_of(int(voter))
		var seats := GovernmentManager.seats_of(pid)
		var weight := 1.0 if seats <= 0 or member_count(pid) < 2 else float(GovernmentManager.vote_weight(int(voter))) / seats
		var list: Array = result.get(pid, [])
		list.append({"choice": GovernmentManager.normalize_vote(votes[voter]), "weight": weight})
		result[pid] = list
	return result

## Kabul edilen yasanın getiren partiye yazdığı puan.
static func law_pass_score(proposer_in_gov: bool) -> int:
	return GameRules.LAW_PASS_SCORE_GOV if proposer_in_gov else GameRules.LAW_PASS_SCORE

# --- Gündem ------------------------------------------------------------------------

## Eski ayrı KRİZ kaldırıldı (0.0.182: gündemle birleşti); hep "".
func crisis_type() -> String:
	return ""

## Süren siyasi krizin seçmen grubu ya da "".
func crisis_group() -> String:
	return String(CardPresets.agenda_data(agenda_type()).get("group", ""))

## Süren siyasi kriz ("kriz_<grup>") ya da "".
func agenda_type() -> String:
	if agenda.is_empty() or round_number >= int(agenda.get("until", 0)):
		return ""
	return String(agenda.get("type", ""))

func agenda_rounds_left() -> int:
	return maxi(0, int(agenda.get("until", 0)) - round_number) if agenda_type() != "" else 0

## Gündemin ödüllendirdiği grup (tek elemanlı; gündem yoksa boş).
func agenda_groups() -> Array:
	var group := crisis_group()
	return [] if group == "" else [group]

## Bu yasa gündemdeki grup için mi?
func law_on_agenda(law_type: String) -> bool:
	var law := CardPresets.law_data(law_type)
	return not law.is_empty() and agenda_groups().has(String(law["group"]))

## Yeni turun gündemi takvimden: ilk seçimden sonraki turdan itibaren
## AGENDA_ROUNDS tur gündem (her tur farklı çift), AGENDA_GAP tur ara.
func _schedule_agenda() -> void:
	var k := round_number - (GameRules.FIRST_ELECTION_ROUND + 1)
	if k < 0 or last_seats.is_empty() or not _crisis_due:
		agenda = {}
		return
	var pos := k % (GameRules.AGENDA_ROUNDS + GameRules.AGENDA_GAP)
	if pos >= GameRules.AGENDA_ROUNDS:
		var was_active := not agenda.is_empty()
		agenda = {}
		if was_active and pos == GameRules.AGENDA_ROUNDS:
			_push_state({"type": "agenda", "message": L.t("Kriz yatıştı: %d dönem sakin, sonra yeni krizler.") % GameRules.AGENDA_GAP})
		return
	# Çiftler karıştırılmış bir sıradan tüketilir: arka arkaya gelen iki gündem
	# hep farklı çiftten olur.
	if _agenda_pairs.is_empty():
		_agenda_pairs = VoterGroups.PAIR_IDS.duplicate()
		for i in range(_agenda_pairs.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var tmp = _agenda_pairs[i]
			_agenda_pairs[i] = _agenda_pairs[j]
			_agenda_pairs[j] = tmp
		if _agenda_pairs.size() > 1 and String(_agenda_pairs[0]) == _last_agenda_pair:
			_agenda_pairs.push_back(_agenda_pairs.pop_front())
	var pair: String = String(_agenda_pairs.pop_front())
	_last_agenda_pair = pair
	var groups: Array = VoterGroups.PAIRS[pair]
	var type := "kriz_%s" % groups[_rng.randi() % 2]
	agenda = {"type": type, "until": round_number + 1, "index": pos + 1}
	var data := CardPresets.agenda_data(type)
	crisis = {}
	var message := L.t("SİYASİ KRİZ: %s — %s.") % [data["title"], CardPresets.agenda_effect_text(type)]
	_push_state({"type": "agenda", "message": message})

## GovernmentManager, reddedilen gensorudan sonra (host) çağırır: getiren parti
## ulusal destek kaybeder. Durum GovernmentManager'ın yayınıyla birlikte gider.
func apply_censure_rejected(peer_id: int) -> void:
	if not _is_authority():
		return
	_add_national(peer_id, PublicOpinion.CENSURE_REJECTED_NATIONAL, true)
	_push_state({"type": "opinion"})

## Popülizm süren partinin kendi hamlesinin etkisi: iyisi büyür, kötüsü küçülür.
func _own_effect(peer_id: int, amount: float) -> float:
	if populism_rounds_left(peer_id) <= 0:
		return amount
	return amount * (PublicOpinion.POPULISM_GOOD_MULT if amount > 0.0 else PublicOpinion.POPULISM_BAD_MULT)

## Başka bir sistemin (ör. GovernmentManager) ülke geneli seçmen etkisi için.
func add_national_points(peer_id: int, amount: float) -> void:
	_add_national(peer_id, amount)

## ÜLKE GENELİ SEÇMEN ETKİSİ (bkz. _shift_voters). own=true: parti bu etkiyi
## KENDİ hamlesiyle aldı (popülizm uygulanır).
func _add_national(peer_id: int, amount: float, own: bool = false) -> void:
	_shift_voters(peer_id, "", amount, own)

## Partinin bağlı seçmeni (province_id "" = bütün iller). Testler ve botlar için.
func voter_total(peer_id: int, province_id: String = "") -> float:
	_vb_ensure()
	var pid := party_of(peer_id)
	if not voter_base.has(pid):
		return 0.0
	var arr: PackedFloat32Array = voter_base[pid]
	var total := 0.0
	for pi in _province_ids.size():
		if province_id != "" and String(_province_ids[pi]) != province_id:
			continue
		for gi in VB_GROUPS:
			total += _vb_cell(arr, pi, gi)
	return total

## Partinin bağlı seçmeninin seçmen gruplarına dağılımı (ülke geneli): grup ->
## seçmen sayısı (VoterGroups.GROUP_IDS sırasıyla). Koalisyon ekranı gösterir.
func voter_group_totals(peer_id: int) -> Dictionary:
	_vb_ensure()
	var pid := party_of(peer_id)
	var out := {}
	for gi in VB_GROUPS:
		out[String(VoterGroups.GROUP_IDS[gi])] = 0.0
	if not voter_base.has(pid):
		return out
	var arr: PackedFloat32Array = voter_base[pid]
	for pi in _province_ids.size():
		for gi in VB_GROUPS:
			var group := String(VoterGroups.GROUP_IDS[gi])
			out[group] = float(out[group]) + _vb_cell(arr, pi, gi)
	return out

## İldeki seçmenin yüzde kaçı bu partiye bağlı (0..100). Partinin kendi
## bildiği değer (anket değil): il panelinde gösterilir.
func attached_share(peer_id: int, province_id: String) -> float:
	_vb_ensure()
	var pi := _province_ids.find(province_id)
	if pi < 0:
		return 0.0
	var total := 0.0
	for gi in VB_GROUPS:
		total += _vb_count(pi, gi)
	return voter_total(peer_id, province_id) / total * 100.0 if total > 0.0 else 0.0

## Bir ildeki bütün gruplarda seçmen etkisi (bkz. _shift_voters).
func _add_local(province_id: String, peer_id: int, amount: float, own: bool = false) -> void:
	_shift_voters(peer_id, province_id, amount, own)

## OY KAZANMA / KAYBETME (0.0.284, tek kural): oy = seçmen. Bütün etkiler
## partinin seçmen tabanını değiştirir; ayrı bir kamuoyu puanı yoktur.
##   puan > 0: her (il, grup) hücresinde grubun seçmeninin puan × VOTER_GAIN
##             kadarı kararsızlardan partiye 1. seviyeden bağlanır (kararsız
##             yetmezse yettiği kadar).
##   puan < 0: aynı hücredeki seçmene |puan| × VOTER_LOSS oranında baskı.
##             Etkilenen seçmen bir seviye düşer.
## province_id "" = bütün iller.
func _shift_voters(peer_id: int, province_id: String, points: float, own: bool = false) -> void:
	if own:
		points = _own_effect(peer_id, points)
	if is_zero_approx(points) or peer_id == -1:
		return
	_vb_ensure()
	var pid := party_of(peer_id)
	if not voter_base.has(pid):
		return
	for pi in _province_ids.size():
		if province_id != "" and String(_province_ids[pi]) != province_id:
			continue
		for gi in VB_GROUPS:
			var arr: PackedFloat32Array = voter_base[pid]
			var i := _vb_i(pi, gi, 0)
			if points > 0.0:
				arr[i] += minf(_vb_count(pi, gi) * points * PublicOpinion.VOTER_GAIN, _vb_undecided(pi, gi))
				voter_base[pid] = arr
			else:
				var pressure := _vb_cell(arr, pi, gi) * minf(1.0, -points * PublicOpinion.VOTER_LOSS)
				_vb_demote_own(pid, pi, gi, pressure)
	_vb_sync_groups(pid)

func _log_province(province_id: String, text: String) -> void:
	var events: Array = province_events.get(province_id, [])
	events.append({"round": round_number, "text": text})
	while events.size() > PROVINCE_EVENT_LIMIT:
		events.pop_front()
	province_events[province_id] = events

# --- SEÇMEN TABANI (0.0.228) ----------------------------------------------------
## Her il × seçmen grubu × parti için SADAKAT SEVİYESİNE göre seçmen sayısı:
## 1, 2, 3. seviye partiye bağlı seçmen; partilere bağlı olmayan geri kalan
## seçmen 0. seviye = KARARSIZ (oyuncuya gösterilmez). Seçimde bağlı seçmen
## partisine oy verir; kararsızların UNDECIDED_TURNOUT'u sandığa gider ve
## partilere kamuoyu (ulusal + il puanı) ağırlığıyla dağılır.
## Miting, yatırım ve grup yasaları yeni seçmeni 1. seviyeden bağlar.
## Rakip baskısı yalnız 1. seviyeyi transfer eder; daha bağlı seçmen bir
## kademe düşebilir. 3. seviye baskıya karşı ayrıca dirençlidir.
## Miting, hedef gruptaki mevcut tabanı yerel kitle büyüklüğü ve parti
## çekirdeğine göre yükseltir. İlde karşıt gruba gelen tepki de kademelidir.
## Grup yasası ve kabine ülke genelinde benzer grup etkileri yaratır.
## Genel destek kayıpları, skandal ve karşıt tepki bir kademe düşürür.
## Seçmen kendiliğinden seviye kaybetmez.
## Saklama: party -> PackedFloat32Array, indeks ((il * 8 + grup) * 3 + seviye-1).
## Partinin eski "hitap" değeri (groups) artık bundan TÜRETİLİR: grubun ülke
## genelindeki bağlı payı (bkz. _vb_sync_groups).
const VB_GROUPS := 8
const VB_LEVELS := 3
const MITING_PULL := 0.04
const MITING_FOCUS_WEIGHT := 3.0
const VB_FROM_UNDECIDED := 0.5
## İlk değer 1. seviye transferi, kalan ikisi 2. ve 3. seviye için ek baskı.
const MITING_STEAL := [1.0, 0.12, 0.03]
const MITING_DEMOTE := [1.5, 1.2]
## Mitingin hedefteki mevcut tabanı yükseltme oranları: [1->2, 2->3].
const MITING_PROMOTE := [0.25, 0.1]
const INVEST_PULL := 0.14
const INVEST_STEAL := [1.0, 0.5, 0.15]
const INVEST_DEMOTE := [0.3, 0.2]
## Ülke çapı (yasa): eski hitap puanı başına grubun bu kadar yüzdesi.
const NATIONAL_PULL_MULT := 1.5
const NATIONAL_STEAL := [1.0, 0.1, 0.02]
const NATIONAL_DEMOTE := [0.4, 0.1]
const NATIONAL_PROMOTE := [0.15, 0.05]
## Kazanılan seçmen başına karşıt gruba uygulanan temel baskı. Yasa
## etkisi daha yüksek; mevcut tabanın sadakati gerçek kaybı belirler.
const OPPOSITE_LOSS := 3.0 / 5.0
const LAW_OPPOSITE_LOSS := 1.0
## KEMİK KİTLE (0.0.362): 3. seviye seçmenin çalınması ve seviye düşmesi
## bu kadarına iner (yaklaşık üç kat zor kaybedilir).
const VB_CORE_HOLD := 0.35
## Teşkilat kendi seçmeninin seviye düşüşünü bu oranda azaltır (seviye 0, 1, 2).
const VB_ORG_SHIELD := [0.0, 0.3, 0.55]
## İL BÜYÜKLÜĞÜ (0.0.232): seviye ATLAMA hızı ilin vekil sayısıyla TERS, seviye
## DÜŞME hızı DOĞRU orantılı (çarpan = il vekili / ortalama il vekili, bu
## aralıkta). Küçük ilde az mitingle 3. seviyeye çıkılır ve seçmen zor düşer;
## kalabalık ilde seçmen kolay kararsızlaşır, oradan da başkasına çekilir.
## Kaset / karalama gibi skandalların "bir seviye düşür" payı değişmez.
const VB_SIZE_MIN := 0.35
const VB_SIZE_MAX := 3.0

var voter_base: Dictionary = {}
var _vb_index: Dictionary = {}
var _vb_counts := PackedFloat32Array()
var _vb_size := PackedFloat32Array()
var _vb_ready := false

func _vb_setup() -> void:
	_vb_index.clear()
	_vb_counts = PackedFloat32Array()
	_vb_counts.resize(_province_ids.size() * VB_GROUPS)
	var voters := province_voters()
	for i in _province_ids.size():
		var id := String(_province_ids[i])
		_vb_index[id] = i
		for g in VB_GROUPS:
			_vb_counts[i * VB_GROUPS + g] = VoterGroups.group_count(voters.get(id, {}), String(VoterGroups.GROUP_IDS[g]))
	# İl büyüklüğü çarpanı: vekil sayısı / ortalama.
	_vb_size = PackedFloat32Array()
	_vb_size.resize(_province_ids.size())
	var mean := 0.0
	for id in _province_ids:
		mean += float(province_seat_count(String(id)))
	mean = maxf(1.0, mean / maxf(1.0, float(_province_ids.size())))
	for i in _province_ids.size():
		_vb_size[i] = clampf(float(province_seat_count(String(_province_ids[i]))) / mean, VB_SIZE_MIN, VB_SIZE_MAX)
	_vb_ready = true

## İlin büyüklük çarpanı (1 = ortalama il).
func vb_size_factor(pi: int) -> float:
	return float(_vb_size[pi]) if pi >= 0 and pi < _vb_size.size() else 1.0

func _vb_check() -> void:
	if not _vb_ready or _vb_counts.size() != _province_ids.size() * VB_GROUPS:
		_vb_setup()

## Seçmen tabanına katılan partiler (bağımsız ve blok hariç).
func _vb_parties() -> Array:
	var result: Array = []
	for pid in party_ids():
		if not PartyManager.is_independent(int(pid)) and int(pid) != PartyManager.BLOC_ID:
			result.append(int(pid))
	return result

func _vb_arr(pid: int) -> PackedFloat32Array:
	var arr: PackedFloat32Array = voter_base.get(pid, PackedFloat32Array())
	if arr.size() != _province_ids.size() * VB_GROUPS * VB_LEVELS:
		arr = PackedFloat32Array()
		arr.resize(_province_ids.size() * VB_GROUPS * VB_LEVELS)
	return arr

static func _vb_i(pi: int, gi: int, level: int) -> int:
	return (pi * VB_GROUPS + gi) * VB_LEVELS + level

func _vb_count(pi: int, gi: int) -> float:
	return _vb_counts[pi * VB_GROUPS + gi]

func _vb_cell(arr: PackedFloat32Array, pi: int, gi: int) -> float:
	var i := _vb_i(pi, gi, 0)
	return arr[i] + arr[i + 1] + arr[i + 2]

func _vb_undecided(pi: int, gi: int) -> float:
	var used := 0.0
	for pid in _vb_parties():
		if voter_base.has(pid):
			used += _vb_cell(voter_base[pid], pi, gi)
	return maxf(0.0, _vb_count(pi, gi) - used)

## Eksik partilerin tabanı açılır (hitabından, yalnız kararsızlardan), oyundan
## çıkan partilerin tabanı silinir (seçmeni kararsızlaşır).
func _vb_ensure() -> void:
	_vb_check()
	var parties := _vb_parties()
	for pid in voter_base.keys():
		if not parties.has(int(pid)):
			voter_base.erase(pid)
	for pid in parties:
		if not voter_base.has(pid) or (voter_base[pid] as PackedFloat32Array).size() != _province_ids.size() * VB_GROUPS * VB_LEVELS:
			_vb_init_party(pid)

## Partinin tabanını eski hitap değerinden kurar: her ilde grubun hitap kadarı
## (kararsızlar yetmezse yettiği kadar). ÇEKİRDEK gruplarının seçmeni 3.
## seviyeden (0.0.316), diğerleri 1. seviyeden başlar. (Hepsi 1. seviye
## olsaydı tek kaset tabanı silerdi.)
func _vb_init_party(pid: int) -> void:
	var arr := PackedFloat32Array()
	arr.resize(_province_ids.size() * VB_GROUPS * VB_LEVELS)
	voter_base[pid] = arr
	var groups := PartyManager.groups_of(pid)
	var core: Array = PartyManager.data_of(pid).get("core", [])
	for pi in _province_ids.size():
		for gi in VB_GROUPS:
			var group := String(VoterGroups.GROUP_IDS[gi])
			var want := _vb_count(pi, gi) * clampf(float(groups.get(group, 0.0)) / 100.0, 0.0, 1.0)
			var take := minf(want, _vb_undecided(pi, gi))
			var level := 2 if core.has(group) else 0
			arr[_vb_i(pi, gi, mini(level, VB_LEVELS - 1))] += take
			voter_base[pid] = arr
	_vb_sync_groups(pid)

## Türetilmiş hitap: grubun ülke genelinde partiye bağlı yüzdesi (0..100).
func _vb_sync_groups(pid: int) -> void:
	if not PartyManager.parties.has(pid) or not voter_base.has(pid):
		return
	var arr: PackedFloat32Array = voter_base[pid]
	var groups: Dictionary = (PartyManager.parties[pid].get("groups", {}) as Dictionary).duplicate()
	for gi in VB_GROUPS:
		var mine := 0.0
		var total := 0.0
		for pi in _province_ids.size():
			mine += _vb_cell(arr, pi, gi)
			total += _vb_count(pi, gi)
		groups[VoterGroups.GROUP_IDS[gi]] = mine / total * 100.0 if total > 0.0 else 0.0
	PartyManager.parties[pid]["groups"] = groups

func _vb_sync_all() -> void:
	for pid in voter_base.keys():
		_vb_sync_groups(int(pid))

## Rakiplerin baskısı: çal / düşür. Dönüş: çalınan seçmen.
func _vb_press_rivals(pid: int, pi: int, gi: int, pressure: float, steal: Array, demote: Array) -> float:
	var rivals := {}
	var rival_total := 0.0
	for other in _vb_parties():
		if other == pid or not voter_base.has(other):
			continue
		var t := _vb_cell(voter_base[other], pi, gi)
		if t > 0.0:
			rivals[other] = t
			rival_total += t
	if rival_total <= 0.0 or pressure <= 0.0:
		return 0.0
	var stolen := 0.0
	for other in rivals:
		var p: float = pressure * float(rivals[other]) / rival_total
		var arr: PackedFloat32Array = voter_base[other]
		var shield: float = float(VB_ORG_SHIELD[clampi(organization_level(String(_province_ids[pi]), other), 0, 2)])
		var size := vb_size_factor(pi)
		var i := _vb_i(pi, gi, 0)
		var s1 := minf(arr[i], p * float(steal[0]) * _vb_upgrade_loss_mult(other, pi))
		arr[i] -= s1
		var left := maxf(0.0, p - s1)
		# 0.0.399 SENTEZ: 2. seviye seçmen az da olsa doğrudan çalınır (eski
		# kural); kalan baskı bir seviye düşürür. 3. seviye (kemik kitle)
		# çalınmaz, yalnız ağır baskıyla 2'ye iner.
		var s2 := minf(arr[i + 1], left * float(steal[1]) * (1.0 - shield))
		arr[i + 1] -= s2
		var d2 := minf(arr[i + 1], left * float(demote[0]) * (1.0 - shield) * size)
		var d3 := minf(arr[i + 2], left * (float(demote[1]) + float(steal[2])) * (1.0 - shield) * size * VB_CORE_HOLD)
		arr[i] += d2
		arr[i + 1] += d3 - d2
		arr[i + 2] -= d3
		voter_base[other] = arr
		stolen += s1 + s2
	return stolen

## Bir il-grup hücresinden amount seçmen çeker (önce kısmen kararsızlardan,
## sonra rakiplerden; rakipten alınamayan kısım kararsızlardan tamamlanır).
## Gelen seçmen 1. seviyedir. Dönüş: çekilen seçmen.
func _vb_pull(pid: int, pi: int, gi: int, amount: float, steal: Array, demote: Array) -> float:
	if amount <= 0.0:
		return 0.0
	var undecided := _vb_undecided(pi, gi)
	var gained := minf(undecided, amount * VB_FROM_UNDECIDED)
	undecided -= gained
	gained += _vb_press_rivals(pid, pi, gi, amount - gained, steal, demote)
	if gained < amount:
		gained += minf(undecided, amount - gained)
	var arr := _vb_arr(pid)
	arr[_vb_i(pi, gi, 0)] += gained
	voter_base[pid] = arr
	return gained

## Kendi seçmeninden amount kadarı bir seviye düşer (seviyelere orantılı;
## 1. seviyeden düşen kararsızlaşır). Teşkilat düşüşü yavaşlatır.
func _vb_demote_own(pid: int, pi: int, gi: int, amount: float, shielded: bool = true) -> void:
	if amount <= 0.0 or not voter_base.has(pid):
		return
	var arr: PackedFloat32Array = voter_base[pid]
	var i := _vb_i(pi, gi, 0)
	var total := arr[i] + arr[i + 1] + arr[i + 2]
	if total <= 0.0:
		return
	if shielded:
		# Teşkilat yavaşlatır; kalabalık ilde seçmen daha kolay düşer (skandal hariç).
		amount *= (1.0 - float(VB_ORG_SHIELD[clampi(organization_level(String(_province_ids[pi]), pid), 0, 2)])) * vb_size_factor(pi)
	var frac := minf(1.0, amount / total)
	var m1 := arr[i] * frac
	var m2 := arr[i + 1] * frac
	var m3 := arr[i + 2] * frac * VB_CORE_HOLD
	arr[i] += m2 - m1
	arr[i + 1] += m3 - m2
	arr[i + 2] -= m3
	voter_base[pid] = arr

## Doğrudan seçmen kaybı ve skandallarda ikinci seviye koruması.
func _vb_upgrade_loss_mult(pid: int, pi: int) -> float:
	return 1.0 - VB_ORG_SHIELD[2] if organization_level(String(_province_ids[pi]), pid) >= 2 else 1.0

## Bir hücrenin seçmeninin frac kadarı bir seviye düşer (skandal).
func _vb_demote_fraction(pid: int, pi: int, gi: int, frac: float) -> void:
	if not voter_base.has(pid):
		return
	var arr: PackedFloat32Array = voter_base[pid]
	var i := _vb_i(pi, gi, 0)
	_vb_demote_own(pid, pi, gi, (arr[i] + arr[i + 1] + arr[i + 2]) * frac * _vb_upgrade_loss_mult(pid, pi), false)

## Kendi seçmenini bir kademe yükseltir: r1 kadar 1->2, r2 kadar 2->3.
func _vb_promote(pid: int, pi: int, gi: int, r1: float, r2: float) -> void:
	if not voter_base.has(pid):
		return
	var arr: PackedFloat32Array = voter_base[pid]
	var i := _vb_i(pi, gi, 0)
	# Küçük ilde seviye atlamak kolay, kalabalık ilde zor.
	var size := vb_size_factor(pi)
	var up1 := arr[i] * clampf(r1 / size, 0.0, 1.0)
	var up2 := arr[i + 1] * clampf(r2 / size, 0.0, 1.0)
	arr[i] -= up1
	arr[i + 1] += up1 - up2
	arr[i + 2] += up2
	voter_base[pid] = arr

func _vb_opposite(gi: int) -> int:
	return VoterGroups.GROUP_IDS.find(VoterGroups.opposite(String(VoterGroups.GROUP_IDS[gi])))

## Karşıt gruba baskı: bağlı seçmen bir defada en çok bir kademe düşer.
func _vb_opposite_loss(pid: int, pi: int, gi: int, gained: float, ratio: float = OPPOSITE_LOSS) -> void:
	var opposite := _vb_opposite(gi)
	if opposite >= 0:
		_vb_demote_own(pid, pi, opposite, gained * ratio)

## MİTİNG. mult: teşkilat × geçmiş × popülizm. Dönüş: grup -> çekilen seçmen.
func _vb_miting(pid: int, province_id: String, focus: Array, mult: float, tier_mult: float = 1.0) -> Dictionary:
	_vb_ensure()
	var pi: int = _vb_index.get(province_id, -1)
	var result := {}
	if pi < 0 or not voter_base.has(pid):
		return result
	var electorate := 0.0
	var weights := []
	var weight_total := 0.0
	for gi in VB_GROUPS:
		var n := _vb_count(pi, gi)
		electorate += n
		var w := n * (MITING_FOCUS_WEIGHT if focus.has(VoterGroups.GROUP_IDS[gi]) else 1.0)
		weights.append(w)
		weight_total += w
	if weight_total <= 0.0:
		return result
	# Önce mevcut tabanı güçlendir. Bu mitingde kazanılanlar 1. seviyede başlar.
	for group in focus:
		var gi := VoterGroups.GROUP_IDS.find(group)
		if gi < 0:
			continue
		var rates := miting_loyalty_rates(pid, province_id, String(group), focus.size(), tier_mult)
		_vb_promote(pid, pi, gi, rates.x * vb_size_factor(pi), rates.y * vb_size_factor(pi))
	var total := electorate * MITING_PULL * mult
	var fatigue: Dictionary = miting_fatigue.get(pid, {})
	for gi in VB_GROUPS:
		var group := String(VoterGroups.GROUP_IDS[gi])
		var amount: float = total * float(weights[gi]) / weight_total * PublicOpinion.miting_fatigue_mult(float(fatigue.get(group, 0.0))) 			* miting_identity_mult(pid, group)
		result[group] = _vb_pull(pid, pi, gi, amount, MITING_STEAL, MITING_DEMOTE)
	# 0.0.316: önce bütün kazançlar, sonra zıt grup kayıpları: zıt iki grup
	# birlikte hedeflenince sıra fark etmez (işveren 5 / işçi 5 -> ikisinde +2).
	for gi in VB_GROUPS:
		_vb_opposite_loss(pid, pi, gi, float(result[String(VoterGroups.GROUP_IDS[gi])]))
	_vb_sync_all()
	return result

## Eşit konuşma süresi, küçük grubun daha büyük bir bölümüne erişir.
## Parti kurulurken seçilen çekirdek, yeni seçmen sayısından bağımsız bir
## sadakat avantajıdır. Çekirdek dışındaki grupları yasalar da güçlendirebilir.
func miting_loyalty_rates(pid: int, province_id: String, group: String, slots: int, tier_mult: float = 1.0) -> Vector2:
	var profile := province_profile(province_id)
	var population := VoterGroups.group_count(profile, group)
	if population <= 0.0 or PartyManager.is_independent(pid):
		return Vector2.ZERO
	var mean := float(profile.get("_electorate", 0.0)) / VB_GROUPS
	var reach := clampf(mean / population, 0.35, 2.5) / maxi(1, slots)
	var core: Array = PartyManager.data_of(pid).get("core", [])
	var alignment := 1.5 if core.has(group) else (0.25 if core.has(VoterGroups.opposite(group)) else 0.65)
	var promotion := reach * alignment * (1.0 + 0.3 * organization_level(province_id, pid))
	promotion *= tier_mult / vb_size_factor(int(_vb_index.get(province_id, -1)))
	return Vector2(minf(0.85, promotion * MITING_PROMOTE[0]), minf(0.55, promotion * MITING_PROMOTE[1]))

## YATIRIM: ideolojiden bağımsız, ildeki bütün gruplardan nüfusla orantılı.
## parts: party -> pay (0..1, toplam 1). Dönüş: çekilen toplam seçmen.
func _vb_invest(province_id: String, parts: Dictionary, scale: float) -> float:
	_vb_ensure()
	var pi: int = _vb_index.get(province_id, -1)
	if pi < 0:
		return 0.0
	var gained := 0.0
	for gi in VB_GROUPS:
		var amount := _vb_count(pi, gi) * INVEST_PULL * scale
		for pid in parts.keys():
			if voter_base.has(int(pid)):
				gained += _vb_pull(int(pid), pi, gi, amount * float(parts[pid]), INVEST_STEAL, INVEST_DEMOTE)
	_vb_sync_all()
	return gained

## ÜLKE ÇAPI GRUP ETKİSİ (yasa, geçmiş): eski hitap puanı amount
## grubun seçmeninin yaklaşık amount × NATIONAL_PULL_MULT yüzdesine denk gelir.
## amount < 0: kendi seçmeninden o kadarı bir seviye düşer. promote: [r1, r2].
## Dönüş: grubun ülke geneli payındaki değişim (puan).
func _vb_national_group(pid: int, group: String, amount: float, promote: Array = NATIONAL_PROMOTE, opposite: bool = true,
		loss_ratio: float = OPPOSITE_LOSS) -> float:
	_vb_ensure()
	var gi := VoterGroups.GROUP_IDS.find(group)
	if gi < 0 or not voter_base.has(pid):
		return 0.0
	var before := float(PartyManager.groups_of(pid).get(group, 0.0))
	for pi in _province_ids.size():
		if amount > 0.0:
			var got := _vb_pull(pid, pi, gi, _vb_count(pi, gi) * amount / 100.0 * NATIONAL_PULL_MULT, NATIONAL_STEAL, NATIONAL_DEMOTE)
			if opposite:
				_vb_opposite_loss(pid, pi, gi, got, loss_ratio)
			_vb_promote(pid, pi, gi, float(promote[0]), float(promote[1]))
		elif amount < 0.0:
			_vb_demote_own(pid, pi, gi, _vb_cell(voter_base[pid], pi, gi) * -amount / 100.0 * NATIONAL_PULL_MULT)
	_vb_sync_groups(pid)
	for other in voter_base.keys():
		if int(other) != pid:
			_vb_sync_groups(int(other))
	return float(PartyManager.groups_of(pid).get(group, 0.0)) - before

## SKANDAL: partinin seçmeninin frac'ı bir seviye düşer (province "" = bütün iller).
func _vb_scandal(target: int, province_id: String = "", frac: float = 1.0) -> void:
	_vb_ensure()
	var pid := party_of(target)
	if not voter_base.has(pid):
		return
	for pi in _province_ids.size():
		if province_id != "" and String(_province_ids[pi]) != province_id:
			continue
		for gi in VB_GROUPS:
			_vb_demote_fraction(pid, pi, gi, frac)
	_vb_sync_groups(pid)

## İldeki bağlı seçmen (parti -> sayı) ve kararsızlar: seçim modelinin girdisi.
func vb_province_state(province_id: String) -> Dictionary:
	_vb_ensure()
	return _vb_province_state(province_id, _vb_parties())

## Callers scanning the country validate the base once, outside the province loop.
func _vb_province_state(province_id: String, parties: Array) -> Dictionary:
	var pi: int = _vb_index.get(province_id, -1)
	var attached := {}
	var undecided := 0.0
	if pi < 0:
		return {"attached": attached, "undecided": 0.0}
	var used := 0.0
	var electorate := 0.0
	var protected_parties: Array = []
	for gi in VB_GROUPS:
		electorate += _vb_count(pi, gi)
	var all_parties := parties
	for pid in all_parties:
		var n := 0.0
		if voter_base.has(pid):
			for gi in VB_GROUPS:
				n += _vb_cell(voter_base[pid], pi, gi)
		if parties.has(pid):
			attached[pid] = n
			if organization_level(province_id, int(pid)) == GameRules.ORG_EPIC_LEVEL:
				protected_parties.append(pid)
		used += n
	undecided = maxf(0.0, electorate - used)
	return {"attached": attached, "undecided": undecided, "protected": protected_parties}

func vb_election_state() -> Dictionary:
	_vb_ensure()
	var parties := _vb_parties()
	var state := {}
	for province_id in _province_ids:
		state[province_id] = _vb_province_state(String(province_id), parties)
	return state

## Partinin her gruptaki ülke geneli seçmen payı seviyelere ayrılmış:
## grup -> [1. seviye %, 2. seviye %, 3. seviye %] (grubun bütün seçmenine oranla).
func group_level_shares(peer_id: int) -> Dictionary:
	_vb_ensure()
	var pid := party_of(peer_id)
	var result := {}
	if not voter_base.has(pid):
		return result
	var arr: PackedFloat32Array = voter_base[pid]
	for gi in VB_GROUPS:
		var levels := [0.0, 0.0, 0.0]
		var total := 0.0
		for pi in _province_ids.size():
			total += _vb_count(pi, gi)
			for level in VB_LEVELS:
				levels[level] = float(levels[level]) + arr[_vb_i(pi, gi, level)]
		for level in VB_LEVELS:
			levels[level] = float(levels[level]) / total * 100.0 if total > 0.0 else 0.0
		result[VoterGroups.GROUP_IDS[gi]] = levels
	return result

## Ağ ve kayıt: tabanı (parti -> dizi) paketle.
func _vb_pack() -> Dictionary:
	return voter_base.duplicate()

func _vb_unpack(data) -> void:
	voter_base = {}
	if data is Dictionary:
		for pid in data:
			voter_base[int(pid)] = PackedFloat32Array(data[pid])
	_vb_ready = false

# --- Grup yakınlıkları -------------------------------------------------

## Partilerin grup yakınlıklarını değiştirir (bkz. PartyManager.apply_group_deltas).
## changes: [{"peer", "group", "amount"}]. Dönüş: gerçekleşen [{"peer", "group", "delta"}].
## 0.0.228: partiler için seçmen tabanına yazılır (bkz. _vb_national_group):
## pozitif değer grubun ülke genelindeki seçmeninden çeker (zıt grupta yarısı
## kadar seviye kaybı otomatik); aynı partinin aynı listedeki zıt grup EKSİSİ
## bu yüzden atlanır. Bağımsızlar eski hitap hesabıyla.
func _shift_groups(changes: Array, loss_ratio: float = OPPOSITE_LOSS) -> Array:
	var positive := {}
	for change in changes:
		if float(change["amount"]) > 0.0:
			positive["%d|%s" % [party_of(int(change["peer"])), String(change["group"])]] = true
	var result: Array = []
	for change in changes:
		var pid := party_of(int(change["peer"]))
		var group := String(change["group"])
		var amount := float(change["amount"])
		if PartyManager.is_independent(pid) or not PartyManager.parties.has(pid):
			result.append_array(PartyManager.apply_group_deltas([change]))
			continue
		if amount < 0.0 and positive.has("%d|%s" % [pid, VoterGroups.opposite(group)]):
			continue
		result.append({"peer": pid, "group": group, "delta": _vb_national_group(pid, group, amount, NATIONAL_PROMOTE, true, loss_ratio)})
	return result

## GRUP YASASI etkileri (0.0.399): artı kazanç (zıt gruba otomatik kayıp
## YOK), eksi aynı ölçekte GERÇEK kayıp: hedef ve karşıt grup eşit değişir.
func _shift_law_groups(changes: Array) -> Array:
	var result: Array = []
	for change in changes:
		var pid := party_of(int(change["peer"]))
		var group := String(change["group"])
		var amount := float(change["amount"])
		if PartyManager.is_independent(pid) or not PartyManager.parties.has(pid):
			result.append_array(PartyManager.apply_group_deltas([change]))
			continue
		if amount > 0.0:
			result.append({"peer": pid, "group": group, "delta": _vb_national_group(pid, group, amount, NATIONAL_PROMOTE, false)})
		elif amount < 0.0:
			result.append({"peer": pid, "group": group, "delta": _vb_national_loss(pid, group, -amount)})
	return result

## Ülke genelinde grubun seçmeninin amount × NATIONAL_PULL_MULT yüzdesi kadar
## kendi seçmeni partiyi bırakır (önce 1., sonra 2., 3. seviye). Kazançla
## aynı ölçek (_vb_national_group). Dönüş: grubun ülke payındaki değişim.
func _vb_national_loss(pid: int, group: String, amount: float) -> float:
	_vb_ensure()
	var gi := VoterGroups.GROUP_IDS.find(group)
	if gi < 0 or not voter_base.has(pid) or amount <= 0.0:
		return 0.0
	var before := float(PartyManager.groups_of(pid).get(group, 0.0))
	var arr: PackedFloat32Array = voter_base[pid]
	for pi in _province_ids.size():
		var i := _vb_i(pi, gi, 0)
		var lose := _vb_count(pi, gi) * amount / 100.0 * NATIONAL_PULL_MULT
		for level in VB_LEVELS:
			var take := minf(arr[i + level], lose)
			arr[i + level] -= take
			lose -= take
	voter_base[pid] = arr
	_vb_sync_groups(pid)
	return float(PartyManager.groups_of(pid).get(group, 0.0)) - before

## Tur sonu: miting yorgunluğu söner.
func _decay_group_effects(next_round: int) -> void:
	for pid in miting_fatigue.keys():
		var entry: Dictionary = miting_fatigue[pid]
		for group in entry.keys():
			var value := float(entry[group]) * PublicOpinion.MITING_FATIGUE_DECAY
			if value < 0.05:
				entry.erase(group)
			else:
				entry[group] = value
		if entry.is_empty():
			miting_fatigue.erase(pid)

# --- Karışıklık ve bölünme ------------------------------------------------------------

## HAMLE SIRASI FARK ETMESİN (0.0.187): tur İÇİNDE karışıklık ham toplam
## olarak tutulur (eksiye düşebilir), okunurken 0'ın altı 0 sayılır; 0'a
## kırpma yalnız TUR SONUNDA yapılır. Böylece "miting (−0,3) sonra kaset
## (+1,5)" ile "kaset sonra miting" aynı sonucu (1,2) verir; eskiden önce
## gelen miting 0'da boşa gidiyordu.
func turmoil_of(peer_id: int) -> float:
	return maxf(0.0, float(turmoil.get(party_of(peer_id), 0.0)))

func _add_turmoil(peer_id: int, amount: float) -> void:
	if peer_id == -1 or not _is_authority():
		return
	peer_id = party_of(peer_id)
	var value := float(turmoil.get(peer_id, 0.0)) + amount
	if is_zero_approx(value):
		turmoil.erase(peer_id)
	else:
		turmoil[peer_id] = value

## Olumlu bir hamle parti içini toparlar.
func _ease_turmoil(peer_id: int, amount: float) -> void:
	_add_turmoil(peer_id, -amount)

## Tur sonu: puanlar sıfıra doğru söner; neredeyse sıfır olanlar silinir.
## (İl başkanlıkları sönmez.)
func _decay_opinion() -> void:
	_decay_group_effects(round_number)

## from_peer'un vekillerinden amount kadarını (rastgele seçim çevrelerinden ve
## ulusal listeden) to_peer'a taşır; il bazlı ve ulusal toplamlar birlikte
## değişir. Taşınan vekil sayısını döner.
func _move_seats(from_peer: int, to_peer: int, amount: int) -> int:
	amount = mini(amount, int(last_seats.get(from_peer, 0)))
	if amount <= 0:
		return 0
	var bag: Array = []
	for province_id in last_province_results.keys():
		var here: int = int(last_province_results[province_id].get(from_peer, {}).get("seats", 0))
		for i in here:
			bag.append(province_id)
	# Ulusal listeden de vekil taşınabilir ("" = ulusal liste).
	for i in int(national_list.get(from_peer, 0)):
		bag.append("")
	bag.shuffle()
	var moved := 0
	for province_id in bag:
		if moved >= amount:
			break
		if province_id == "":
			if int(national_list.get(from_peer, 0)) <= 0:
				continue
			national_list[from_peer] = int(national_list[from_peer]) - 1
			national_list[to_peer] = int(national_list.get(to_peer, 0)) + 1
			moved += 1
			continue
		var entry: Dictionary = last_province_results[province_id]
		var from_entry: Dictionary = entry.get(from_peer, {})
		if int(from_entry.get("seats", 0)) <= 0:
			continue
		from_entry["seats"] = int(from_entry["seats"]) - 1
		entry[from_peer] = from_entry
		var to_entry: Dictionary = entry.get(to_peer, {"percent": 0.0, "seats": 0})
		to_entry["seats"] = int(to_entry.get("seats", 0)) + 1
		entry[to_peer] = to_entry
		moved += 1
	last_seats[from_peer] = int(last_seats[from_peer]) - moved
	last_seats[to_peer] = int(last_seats.get(to_peer, 0)) + moved
	return moved

## Hedef partiden rastgele sayıda milletvekilini çalıp kartı oynayana aktarır.
## Vekiller RASTGELE SEÇİM ÇEVRELERİNDEN alınır; il bazlı ve ulusal toplamlar
## HER ZAMAN birlikte değişir.
func _apply_steal(peer_id: int, target_peer_id: int, card_type: String) -> bool:
	if not is_valid_steal_target(peer_id, target_peer_id):
		return false
	var range_info := steal_range(peer_id, target_peer_id, card_type)
	if range_info.is_empty():
		return false
	var wanted: int = _rng.randi_range(int(range_info["min"]), int(range_info["max"]))
	if populism_rounds_left(peer_id) > 0:
		wanted = int(round(wanted * PublicOpinion.POPULISM_STEAL_MULT))
	# Meclis dışı parti yarı verimle çalar; hukukçunun partisinden daha az koparılır.
	wanted = maxi(1, int(round(wanted * steal_efficiency(peer_id))))
	var amount: int = mini(wanted, int(last_seats.get(party_of(target_peer_id), 0)))
	if amount <= 0:
		return false

	var moved := _move_seats(party_of(target_peer_id), party_of(peer_id), amount)
	if moved == 0:
		return false
	# Transfer meşru görünmez: çalan küçük bir ulusal destek kaybeder, çalınan
	# parti mağduriyetten küçük bir destek kazanır (ikisi de kısmi).
	# NORMAL vekil çalmanın ulusal bedeli YOK; sadece güçlü varyant bedel öder.
	if card_type == CardPresets.STEAL_STRONG_CARD_TYPE:
		_add_national(peer_id, PublicOpinion.steal_thief_national(moved))
	_add_national(target_peer_id, PublicOpinion.steal_victim_national(moved))
	_event_message = L.t("%s, %s'dan %d milletvekili transfer etti.") % [_party_name(peer_id), _party_name(target_peer_id), moved]
	return true

func _redistribute_rebellion(actor: int, target: int) -> int:
	var victim := party_of(target)
	var range_info := steal_range(actor, target, CardPresets.STEAL_WEAK_CARD_TYPE)
	var wanted := _rng.randi_range(int(range_info["min"]), int(range_info["max"]))
	if populism_rounds_left(actor) > 0:
		wanted = roundi(wanted * PublicOpinion.POPULISM_STEAL_MULT)
	var seats := mini(int(last_seats.get(victim, 0)), maxi(1, roundi(wanted * steal_efficiency(actor))))
	var weights := {}
	for pid in _vb_parties():
		if pid != victim:
			weights[pid] = maxf(0.001, group_closeness(victim, int(pid)))
	if weights.is_empty():
		return 0
	var allocation := ElectionModel.largest_remainder(weights, weights.keys(), seats)
	var moved := 0
	for pid in allocation:
		moved += _move_seats(victim, int(pid), int(allocation[pid]))
	return moved

## Kaset / itibar suikastı: hedefin ULUSAL desteği doğrudan düşer. Popülizm
## süren saldırgan için hasar daha büyüktür (kendi hamlesinin iyi sonucu).
func _apply_reputation(peer_id: int, target_peer_id: int) -> void:
	stat_add(target_peer_id, "bad")
	_stat_deed("kaset", peer_id, target_peer_id)
	var damage := PublicOpinion.REPUTATION_NATIONAL_DAMAGE
	if populism_rounds_left(peer_id) > 0:
		damage *= PublicOpinion.POPULISM_GOOD_MULT
	_add_turmoil(target_peer_id, PublicOpinion.TURMOIL_REPUTATION)
	_add_national(target_peer_id, -damage)
	# 0.0.284: kaset bütün illerde seçmenin KASET_DEMOTE kadarını bir seviye
	# düşürür (eskiden hepsini: ikinci kaset tabanı siliyordu).
	_vb_scandal(target_peer_id, "", PublicOpinion.KASET_DEMOTE)
	# ANONİM: kaseti kimin sızdırdığı hiçbir yerde gösterilmez.
	_event_message = L.t("%s hakkında kaset sızdı: %s, parti içinde karışıklık.") % [
		_party_name(target_peer_id), EffectWords.change(-damage)]

## GovernmentManager, hükümet güvenoyu alınca çağırır: hükümet partilerine para.
func on_government_formed(peer_ids: Array) -> void:
	if not _is_authority():
		return
	for peer_id in peer_ids:
		_ease_turmoil(int(peer_id), PublicOpinion.TURMOIL_EASE_GOVERNMENT)
	_push_state({"type": "funds"})

## Bu partinin hedeften bu kartla çalabileceği vekil aralığı (yakınlığa göre).
## Kartın vereceği vekil aralığı. Meclis dışı partide yarıya iner (arayüzde de
## bu aralık gösterilir, sürpriz olmasın).
func steal_range(peer_id: int, target_peer_id: int, card_type: String) -> Dictionary:
	var base := CardPresets.steal_range(card_type, group_closeness(peer_id, target_peer_id), GovernmentManager.total_seats())
	var efficiency := steal_efficiency(peer_id)
	if is_equal_approx(efficiency, 1.0):
		return base
	return {"min": maxi(1, int(round(int(base["min"]) * efficiency))),
		"max": maxi(1, int(round(int(base["max"]) * efficiency)))}

## Sırayı bir sonrakine devreder; index başa sardıysa (tur bitti) true döner.
func _advance_turn() -> bool:
	record_turn_snapshot(current_turn_peer_id())
	# Popülizm sıra başınadır: sırası biten partinin bonusu söner.
	populism.erase(party_of(current_turn_peer_id()))
	var size: int = maxi(1, turn_order.size())
	var wrapped: bool = (current_turn_index + 1) >= size
	current_turn_index = (current_turn_index + 1) % size
	_turn_time_left = GameRules.TURN_TIMEOUT
	if wrapped:
		# Tur kapandı: yeni turun ilk oyuncusu seçimden sonra (sıralama
		# değişebilir) belli olur; geliri ve kartı _begin_round_turn verir.
		_income_deferred = true
		turn_flow = {}
		return wrapped
	_grant_turn_income()
	return wrapped

## Tur kapanırken ertelenen ilk oyuncu geliri / kartı.
var _income_deferred := false

func _begin_round_turn() -> void:
	if not _income_deferred:
		return
	_income_deferred = false
	_grant_turn_income()

## SIRALAMA (0.0.188): her seçimden sonra oynama sırası partilerin SON OY
## ORANINA göre (büyükten küçüğe) dizilir; iki kişilik partide genel başkan ve
## üye yan yana, eski sıralarıyla kalır. Yeni tur sıranın başından başlar.
func _order_turns_by_votes() -> void:
	var old: Array = turn_order.duplicate()
	var keyed: Array = []
	for i in old.size():
		var peer := int(old[i])
		keyed.append({"peer": peer, "share": float(last_vote_shares.get(party_of(peer), 0.0)), "party": party_of(peer), "i": i})
	# Partinin ilk görüldüğü sıra (üyeler başkanla birlikte kalsın diye).
	var first_seen := {}
	for k in keyed:
		if not first_seen.has(k["party"]):
			first_seen[k["party"]] = k["i"]
	keyed.sort_custom(func(a, b):
		if not is_equal_approx(float(a["share"]), float(b["share"])):
			return float(a["share"]) > float(b["share"])
		if int(first_seen[a["party"]]) != int(first_seen[b["party"]]):
			return int(first_seen[a["party"]]) < int(first_seen[b["party"]])
		return int(a["i"]) < int(b["i"]))
	turn_order = []
	for k in keyed:
		turn_order.append(k["peer"])
	current_turn_index = 0
	_turn_time_left = GameRules.TURN_TIMEOUT

## Sırası gelen oyuncu para gelirini VE (yeri varsa) en düşük seviyeli paketi
## alır (0.0.356; eskiden KART ÇEK / ATLA ekranı vardı). Verilen paket, bu
## hamleden sonra gönderilecek state olayına iliştirilir (_pending_dealt).
func _grant_turn_income() -> void:
	var peer_id := current_turn_peer_id()
	_start_turn_flow(peer_id)
	if peer_id == -1:
		return
	funds[peer_id] = funds_of(peer_id) + turn_income(peer_id)
	if not inventories.has(peer_id):
		inventories[peer_id] = []
	_grant_turn_pack(peer_id)
	if _cabinet_due_round == round_number:
		_maybe_open_cabinet.call_deferred()

## Sıra geliri: temel gelir, teşkilat ve oy gelirleri.
func turn_income(peer_id: int) -> float:
	var base := float(GameRules.FUNDS_PER_ROUND)
	return maxf(0.0, base - bot_funds_penalty(peer_id)) + org_income(peer_id) + vote_income(peer_id)

## OY GELİRİ (0.0.323): her sırada önceki seçimdeki oy oranının beşte biri
## kadar milyon (%20 -> 4 milyon). İlk seçimden önce her parti eşit oy almış
## sayılır (4 partide %25 -> 5 milyon).
func vote_income(peer_id: int) -> float:
	if last_vote_shares.is_empty():
		return 100.0 / float(maxi(1, party_ids().size())) / VOTE_INCOME_DIVISOR
	return float(last_vote_shares.get(party_of(peer_id), 0.0)) / VOTE_INCOME_DIVISOR
const VOTE_INCOME_DIVISOR := 5.0

## Partinin teşkilatlı il sayısı.
func org_count(peer_id: int) -> int:
	var pid := party_of(peer_id)
	var n := 0
	for province_id in organizations.keys():
		if int((organizations[province_id] as Dictionary).get(pid, 0)) > 0:
			n += 1
	return n

## Bu oyuncunun bu ilde (il yoksa yeni bir ilde) teşkilat hamlesinin bedeli.
func org_cost_for(peer_id: int, province_id: String = "") -> float:
	var level := organization_level(province_id, peer_id) if province_id != "" else 0
	return GameRules.org_cost(level, org_count(peer_id))

## Partinin teşkilatlarının sıra başı geliri (il başına 1. seviye +3 / 2. seviye +8 / 3. seviye +10,5 milyon).
func org_income(peer_id: int) -> float:
	var pid := party_of(peer_id)
	var total := 0.0
	for province_id in organizations.keys():
		var level := int((organizations[province_id] as Dictionary).get(pid, 0))
		total += float(GameRules.ORG_INCOME[clampi(level, 0, GameRules.ORG_INCOME.size() - 1)])
	return total

## Lobi kuralı: botların temel sıra gelirinden bu tutar düşer.
func bot_funds_penalty(peer_id: int) -> float:
	return MultiplayerManager.bot_funds_penalty if MultiplayerManager.is_bot(peer_id) else 0.0

# --- Tur sonu / seçim / oyun sonu -------------------------------------------

func _finish_round_if_needed(wrapped: bool) -> void:
	if not wrapped or game_finished:
		return
	if is_turn_blocked():
		# Örn. turun son hamlesi gensoru ya da yasaydı: oylama bitince tur kapanacak.
		_round_end_pending = true
		return
	_finish_round()

## Bu turdan (dahil) oyun sonuna kadar kalan seçim sayısı (mevcut takvimle).
func remaining_elections() -> int:
	var n := 0
	for r in range(maxi(1, round_number), GameRules.MAX_ROUNDS + 1):
		if GameRules.is_election_round(r):
			n += 1
	return n

## Anayasa değişikliği seçim aralığını değiştirdi: takvim SON SEÇİMDEN
## itibaren yeni aralıkla işlesin (yoksa çıpa eski aralığa göre kalır).
## remaining >= 0 verilirse kalan seçim sayısı korunur ve son seçim yeni
## aralığa oturur (eskiden eski bitiş turu kalıp seçimler üst üste gelebiliyordu).
func rebase_election_calendar(remaining: int = -1) -> void:
	election_anchor = maxi(last_election_round, 0)
	if election_anchor <= 0:
		election_anchor = GameRules.FIRST_ELECTION_ROUND
	GameRules.set_election_anchor(election_anchor)
	if remaining > 0:
		var first := election_anchor
		while first < round_number:
			first += GameRules.ELECTION_INTERVAL
		max_rounds_override = first + (remaining - 1) * GameRules.ELECTION_INTERVAL
		GameRules.set_max_rounds_override(max_rounds_override)

## Meclis erken seçimi kabul etti (GovernmentManager çağırır).
func schedule_early_election() -> void:
	early_election_pending = true
	_push_state({"type": "opinion"})

## Sıradaki seçimin turu: erken seçim kararı varsa BU turun sonu.
func next_election_round() -> int:
	if nominations_reopened or not finalists.is_empty() or early_election_pending:
		return round_number
	return GameRules.next_election_round(round_number)

## POLİTİK EKSEN GEÇMİŞİ (0.0.304): her tur sonunda partilerin eksendeki
## konumu (bkz. VoterGroups.axis_position). Oyun sonunda jenerik sonrası
## sahnede logolar bu yolda kayar. pid -> {"name", "bg_color", "icon_index",
## "icon_color", "path": [[tur, x, y], ...]}; dağılan partinin yolu kalır.
var axis_history: Dictionary = {}

## OYUN SONU İSTATİSTİKLERİ (0.0.305): ünvanlar, perde arkası ve seçim grafiği
## için oyun boyunca tutulan sayaçlar. Host yazar, durumla birlikte yayılır.
##   parties: pid -> {name, bg_color, icon_index, icon_color, leader,
##     mitings, invest, laws, no_votes, censures, coalitions, bad, aid}
##   deeds: [[tur, "kaset" | "isyan", yapan pid, hedef pid]] (yalnız oyun sonunda gösterilir)
##   shares: pid -> [[tur, oy %]] (tur sonu tahmini; seçim turunda gerçek sonuç)
##   elections: seçim yapılan turlar
var game_stats: Dictionary = {}

func _stats_party(pid: int) -> Dictionary:
	if game_stats.is_empty():
		game_stats = {"parties": {}, "deeds": [], "shares": {}, "elections": []}
	var parties: Dictionary = game_stats["parties"]
	var entry: Dictionary = parties.get(pid, {"mitings": 0, "invest": 0.0, "laws": 0, "no_votes": 0, "censures": 0,
		"coalitions": 0, "bad": 0, "aid": 0.0})
	var party: Dictionary = PartyManager.data_of(pid)
	if not party.is_empty():
		entry["name"] = String(party.get("name", "?"))
		entry["bg_color"] = party.get("bg_color", Color.GRAY)
		entry["icon_index"] = int(party.get("icon_index", 0))
		entry["icon_color"] = party.get("icon_color", Color.WHITE)
		entry["leader"] = PoliticianPresets.display_name(pid)
	parties[pid] = entry
	return entry

## Partinin sayacına ekler (peer_id üye de olabilir: partisine yazılır).
func stat_add(peer_id: int, key: String, amount: float = 1.0) -> void:
	if not _is_authority() or peer_id == -1:
		return
	var pid := party_of(peer_id)
	if PartyManager.is_independent(pid) or not PartyManager.parties.has(pid):
		return
	var entry := _stats_party(pid)
	entry[key] = entry.get(key, 0) + amount

## Kaset / iç karışıklık: oyun sonundaki "perde arkası" için gizlice kaydedilir.
func _stat_deed(kind: String, actor: int, target: int) -> void:
	if not _is_authority():
		return
	_stats_party(party_of(actor))
	_stats_party(party_of(target))
	(game_stats["deeds"] as Array).append([round_number, kind, party_of(actor), party_of(target)])

## Tur sonu: partilerin tahmini oy oranı (seçim turunda gerçek sonuç yazılır).
func _record_vote_shares(round_value: int, shares: Dictionary, election: bool) -> void:
	if not _is_authority():
		return
	if game_stats.is_empty():
		game_stats = {"parties": {}, "deeds": [], "shares": {}, "elections": []}
	var all: Dictionary = game_stats["shares"]
	for pid in shares.keys():
		if not PartyManager.parties.has(int(pid)) or PartyManager.is_independent(int(pid)):
			continue
		_stats_party(int(pid))
		var list: Array = all.get(int(pid), [])
		if not list.is_empty() and int(list[list.size() - 1][0]) == round_value:
			list.pop_back()
		list.append([round_value, snappedf(float(shares[pid]), 0.01)])
		all[int(pid)] = list
	if election and not (game_stats["elections"] as Array).has(round_value):
		(game_stats["elections"] as Array).append(round_value)

## SIRA ANLIK GÖRÜNTÜSÜ (0.0.306): her oyuncunun sırası bitince partilerin oy
## oranı ve eksen konumu kaydedilir (oyun sonu grafiği ve yolculuk sıra sıra
## oynar). game_stats["steps"]: [[adım, tur, sırası biten parti]].
func record_turn_snapshot(actor: int) -> void:
	if not _is_authority():
		return
	if game_stats.is_empty():
		game_stats = {"parties": {}, "deeds": [], "shares": {}, "elections": []}
	var step := int(game_stats.get("step", 0)) + 1
	game_stats["step"] = step
	var steps: Array = game_stats.get("steps", [])
	steps.append([step, round_number, party_of(actor) if actor != -1 else -1])
	game_stats["steps"] = steps
	record_axis_positions(step)
	# Önbellek aynı karede kalır; kayıt her sırada taze değer okusun.
	_national_cache_frame = -1
	var expected := _expected_national()
	var percent := {}
	for pid in expected.keys():
		percent[pid] = float(expected[pid]) * 100.0
	_record_vote_shares(step, percent, false)

func record_axis_positions(step: int = -1) -> void:
	if step < 0:
		step = int(game_stats.get("step", 0))
	for pid in party_ids():
		var party: Dictionary = PartyManager.data_of(int(pid))
		if party.is_empty() or PartyManager.is_independent(int(pid)):
			continue
		var entry: Dictionary = axis_history.get(int(pid), {"path": []})
		entry["name"] = String(party.get("name", "?"))
		entry["bg_color"] = party.get("bg_color", Color.GRAY)
		entry["icon_index"] = int(party.get("icon_index", 0))
		entry["icon_color"] = party.get("icon_color", Color.WHITE)
		var p := VoterGroups.axis_position(party.get("groups", {}))
		var path: Array = entry["path"]
		if not path.is_empty() and int(path[path.size() - 1][0]) == step:
			path.pop_back()
		path.append([step, snappedf(p.x, 0.001), snappedf(p.y, 0.001)])
		entry["path"] = path
		axis_history[int(pid)] = entry

func _finish_round() -> void:
	_round_end_pending = false
	_release_secret_news()
	# Makam puanları yeni turun BAŞINDA, seçim yoksa yazılır (0.0.374, bkz.
	# GovernmentManager.award_round_scores).
	var finished_round := round_number
	_apply_tax_tick()
	round_number += 1

	# Tur sonu: ham karışıklık 0'a kırpılır (turmoil_of) ve söner.
	for peer_id in turmoil.keys():
		turmoil[peer_id] = turmoil_of(int(peer_id)) * PublicOpinion.TURMOIL_DECAY
	# EKONOMİ: tur başına tek sefer, SEÇİMDEN ÖNCE (sandık o ana kadar
	# gerçekleşmiş etkileri görür; bekleyen dilimler ve yerleşmemiş vergi
	# etkisi sayılmaz).
	_pending_log.append({"text": _advance_economy(), "peer_id": -1, "province": "", "kind": "economy"})
	_pending_econ = {"kind": "round", "revenue": float(economy["revenue"])}
	# AFET: bitmiş turun afeti sona erer; yeni tur için zar atılır. Bu tur
	# seçimle bitiyorsa yeni afet YENİ seçim dönemine sayılır.
	_end_disaster()
	# HÜKÜMET ONAYI tur sonunda (afet sonucu ve yatırım istekleri dahil)
	# güncellenir; seçim yeni değeri görür. Sonra yeni turun istekleri seçilir.
	_settle_invest_requests()
	_settle_approval()
	_roll_invest_requests()
	if nominations_reopened or not finalists.is_empty():
		_count_presidential()
		_begin_round_turn()
		_start_election_hold(GameRules.RUNOFF_NIGHT_SECONDS + GameRules.ELECTION_NIGHT_HOLD
			+ GameRules.ELECTION_NIGHT_PAPER * 2.0 + 3.0)
		# 0.0.371: ikinci turun da seçim gecesi var (yalnız başkanlık ekranı).
		_push_state({"type": "runoff"})
		if not nominations_reopened and finalists.is_empty():
			GovernmentManager.start_formation(GameRules.RUNOFF_NIGHT_SECONDS + GameRules.ELECTION_NIGHT_HOLD
				+ GameRules.ELECTION_NIGHT_PAPER * 2.0 + 3.0)
		_schedule_agenda()
		return
	var will_elect: bool = finished_round >= GameRules.MAX_ROUNDS or early_election_pending \
		or GameRules.is_election_round(finished_round) \
		or (not last_seats.is_empty() and not GovernmentManager.has_government()
			and GovernmentManager.phase == GovernmentManager.Phase.IDLE)
	# TUR OLAYI: hiçbiri / afet / kriz (bkz. _roll_round_event).
	if finished_round < GameRules.MAX_ROUNDS:
		_roll_round_event(will_elect)
	else:
		_crisis_due = false

	var scheduled := GameRules.is_election_round(finished_round)
	var no_government := not last_seats.is_empty() \
		and not GovernmentManager.has_government() \
		and GovernmentManager.phase == GovernmentManager.Phase.IDLE
	# ERKEN SEÇİM (meclis kararı ya da kurulamayan hükümet) lobideki seçim
	# SAYISINA DAHİLDİR (0.0.239): sıradaki olağan seçimin yerine geçer. Ondan
	# sonra kalan seçim yoksa bu erken seçim oyunun SON seçimidir.
	var early := finished_round < GameRules.MAX_ROUNDS and not scheduled and (early_election_pending or no_government)
	var left_after := 0
	if early:
		for r in range(finished_round + 1, GameRules.MAX_ROUNDS + 1):
			if GameRules.is_election_round(r):
				left_after += 1
		left_after -= 1
		if left_after <= 0:
			max_rounds_override = finished_round
			GameRules.set_max_rounds_override(max_rounds_override)

	if finished_round >= GameRules.MAX_ROUNDS:
		# SON SEÇİM: kurulan hükümet puanlarını alınca oyun biter (bkz. on_block_state_changed).
		early_election_pending = false
		final_election_pending = true
		_hold_election(finished_round, early)
		return

	# Erken seçim: takvim bu tura sabitlenir — kalan seçimler buradan itibaren aralıkla.
	if early:
		early_election_pending = false
		election_anchor = finished_round
		GameRules.set_election_anchor(election_anchor)
		max_rounds_override = finished_round + left_after * GameRules.ELECTION_INTERVAL
		GameRules.set_max_rounds_override(max_rounds_override)
		_hold_election(finished_round, true)
		_schedule_agenda()
		return

	if scheduled:
		early_election_pending = false
		_hold_election(finished_round, false)
	else:
		_decay_opinion()
		GovernmentManager.award_round_scores()
		_cabinet_due_round = round_number
		_begin_round_turn()
		_push_state({"type": "round"})
		_maybe_open_cabinet()
	_schedule_agenda()

## SEÇİM (0.0.284): sandıkta yalnız seçmen tabanı sayılır (bkz. ElectionModel):
## bağlı seçmen partisine, kararsızların sandığa gidenleri partilere eşit.
## Ayrı bir kamuoyu / il puanı çarpanı yoktur.
func _hold_election(finished_round: int, early: bool) -> void:
	var groups := _group_profiles().duplicate(true)
	# Denge analizi (tools/balance_sim.gd) için seçimin girdileri; ağda gönderilmez.
	last_election_inputs = {
		"groups": groups, "voters": province_voters(),
		"threshold": MultiplayerManager.election_threshold,
		"gov_ids": GovernmentManager.government_party_ids(), "organizations": organizations.duplicate(true),
		"seats_before": last_seats.duplicate(),
	}
	var result := ElectionModel.compute(groups, _province_seat_counts, province_voters(),
		MultiplayerManager.election_threshold, _election_rng(finished_round), vb_election_state())
	_add_independent_seats(result, groups)
	_national_cache_frame = -1
	# Fesihten kalan Bağımsızlar bloğu seçimle dağılır (aşağıda sonuçlar yazılınca).
	if PartyManager.parties.has(PartyManager.BLOC_ID):
		PartyManager.parties.erase(PartyManager.BLOC_ID)
		PartyManager.broadcast()
	_update_credibility(last_vote_shares, result["vote_shares"])
	previous_vote_shares = last_vote_shares.duplicate()
	last_vote_shares = result["vote_shares"]
	# Seçim: gerçek sonuç ayrı tutulur (grafik çizgisi tahmini oranla kesintisiz
	# akar; sonuç seçim etiketinde görünür).
	if _is_authority():
		if game_stats.is_empty():
			game_stats = {"parties": {}, "deeds": [], "shares": {}, "elections": []}
		var step := int(game_stats.get("step", 0))
		if not (game_stats["elections"] as Array).has(step):
			(game_stats["elections"] as Array).append(step)
		var results: Dictionary = game_stats.get("election_results", {})
		results[step] = last_vote_shares.duplicate()
		game_stats["election_results"] = results
	last_seats = result["seats"]
	last_province_results = result["province_results"]
	passed_threshold = result["passed_threshold"]
	national_list = result.get("national_list", {})
	election_seats = last_seats.duplicate()
	election_groups = {}
	for pid in party_ids():
		election_groups[pid] = PartyManager.groups_of(pid).duplicate()
	last_election_round = finished_round
	elections_held += 1
	# Anketler seçimle sıfırlanır: yeni anket yaptırılana kadar boş.
	polls = {}
	last_election_was_early = early
	_order_turns_by_votes()
	_begin_round_turn()
	# Seçim sonrası herkese para ve ORTA SEVİYE PAKET (0.0.357; eskiden tek
	# hediye kart). Paket yeri doluysa (3 paket) paketten yararlanılamaz.
	last_election_packs.clear()
	for peer_id in turn_order:
		funds[peer_id] = funds_of(peer_id) + float(GameRules.ELECTION_FUNDS_BONUS)
		if is_party_member(peer_id) or pack_count(peer_id) >= MAX_PACKS:
			continue
		if not inventories.has(peer_id):
			inventories[peer_id] = []
		(inventories[peer_id] as Array).append(ELECTION_PACK)
		last_election_packs.append(peer_id)
	# Seçimde kullanıldıktan SONRA söner: seçimden hemen önceki hamleler tam etkili.
	_decay_opinion()
	_pick_music_track()  # seçim gecesinden sonra yeni dönemin müziği
	if presidential_ballot():
		_count_presidential()
	else:
		president = -1
		presidential_result.clear()
		presidential_night = {}
		protocols.clear()
	_start_election_hold(GameRules.ELECTION_NIGHT_SECONDS + GameRules.ELECTION_NIGHT_HOLD + GameRules.ELECTION_NIGHT_PAPER
		* (2.0 if presidential_ballot() else 1.0) + ElectionBriefing.SHOW_SECONDS + 3.0)
	_push_state({"type": "election"}, true)
	if nominations_reopened or not finalists.is_empty():
		return
	# Yeni meclis: hükümet kurma görevi en çok vekili olan partiye verilir.
	# Seçim gecesi yayını herkesin ekranında oynarken kurma süresi yanmasın.
	GovernmentManager.start_formation(GameRules.ELECTION_NIGHT_SECONDS + GameRules.ELECTION_NIGHT_HOLD + GameRules.ELECTION_NIGHT_PAPER
		+ ElectionBriefing.SHOW_SECONDS + 3.0 + 2.0)

## BAĞIMSIZ ADAY: sadece TEK ilde, en yüksek payı aldığı ilde yarışır (0.0.319:
## memleket kalktı), en fazla 1 sandalye kazanır. O ildeki payı (diğer
## partilerle birlikte hesaplanır) ilin bir vekillik kotasının
## INDEPENDENT_QUOTA_FACTOR'ünü geçerse, ilin en çok vekil çıkaran partisinden
## bir sandalye alır.
const INDEPENDENT_QUOTA_FACTOR := 0.6

func _add_independent_seats(result: Dictionary, groups: Dictionary) -> void:
	var province_results: Dictionary = result["province_results"]
	var seats: Dictionary = result["seats"]
	var vote_shares: Dictionary = result["vote_shares"]
	var total_seats := 0
	for province_id in _province_ids:
		total_seats += province_seat_count(province_id)
	for pid in party_ids():
		if not PartyManager.is_independent(pid):
			continue
		var field := groups.duplicate()
		field[pid] = effective_groups(pid)
		var home := ""
		var share := -1.0
		for province_id in _province_ids:
			if not province_results.has(province_id):
				continue
			var here := float(ElectionModel.expected_shares(field, province_profile(province_id)).get(pid, 0.0))
			if here > share:
				share = here
				home = String(province_id)
		if home == "":
			continue
		var seats_here := province_seat_count(home)
		var entry: Dictionary = province_results[home]
		var won := 0
		if seats_here > 0 and share >= 100.0 / float(seats_here + 1) * INDEPENDENT_QUOTA_FACTOR:
			var victim := -1
			for other in entry.keys():
				if int(entry[other].get("seats", 0)) > 0 and (victim == -1 or int(entry[other]["seats"]) > int(entry[victim]["seats"])):
					victim = int(other)
			if victim != -1:
				entry[victim]["seats"] = int(entry[victim]["seats"]) - 1
				seats[victim] = int(seats.get(victim, 0)) - 1
				won = 1
		entry[pid] = {"percent": share, "seats": won}
		seats[pid] = won
		vote_shares[pid] = share * seats_here / maxf(1.0, float(total_seats))

## Son seçimin ardından hükümet kurma bitti: puan tablosu kesinleşir. Makam
## puanları hükümet kurulurken zaten yazıldı, burada tekrar yazılmaz.
func _finish_final_election() -> void:
	final_election_pending = false
	if GovernmentManager.has_government():
		_end_game(L.t("%d dönem tamamlandı. Son hükümeti %s kurdu.") % [
			GameRules.MAX_ROUNDS, _party_name(GovernmentManager.main_gov_peer_id)])
	else:
		_end_game(L.t("%d dönem tamamlandı. Son seçimden sonra hükümet kurulamadı.") % GameRules.MAX_ROUNDS)

func _end_game(reason: String) -> void:
	game_finished = true
	game_end_reason = reason
	final_ranking = []
	# SİYASETÇİ TABANLI sıralama: her oyuncu ayrı satır.
	var ids: Array = turn_order.duplicate()
	ids.sort_custom(func(a, b):
		var sa := ranking_score(a)
		var sb := ranking_score(b)
		if sa != sb:
			return sa > sb
		var va := int(last_seats.get(party_of(int(a)), 0))
		var vb := int(last_seats.get(party_of(int(b)), 0))
		if va != vb:
			return va > vb
		return a < b
	)
	for peer_id in ids:
		var party: Dictionary = PartyManager.data_of(int(peer_id))
		final_ranking.append({
			"peer_id": peer_id,
			"name": party.get("name", "?"),
			"leader": PoliticianPresets.display_name(int(peer_id)),
			"color": party.get("bg_color", Color(0.5, 0.5, 0.5)),
			"score": ranking_score(peer_id),
			"seats": int(last_seats.get(party_of(int(peer_id)), 0)),
			"independent": PartyManager.is_independent(int(peer_id)),
		})
	GovernmentManager.end_game()
	_push_state({"type": "game_over"})

## Sıralama puanı.
func ranking_score(peer_id: int) -> int:
	return GovernmentManager.score_of(peer_id)

## GovernmentManager, tur akışını engelleyen bir aşamadan (kurma/oylama)
## çıkıldığında çağırır: sıradaki oyuncunun süresi baştan başlar ve ertelenmiş
## bir tur sonu varsa şimdi işlenir.
func on_block_state_changed(after_vote: bool = false) -> void:
	if not _is_authority() or turn_order.is_empty() or game_finished or is_turn_blocked():
		return
	if final_election_pending and finalists.is_empty() and not nominations_reopened:
		_finish_final_election()
		return
	# Oylama bitince sıra süresi BAŞTAN başlamaz: oylama sırasında durmuştu,
	# kaldığı yerden sürer (bitmek üzereyse kısa bir pay tanınır).
	if after_vote:
		_turn_time_left = maxf(_turn_time_left, VOTE_RETURN_MIN_SECONDS)
	else:
		_turn_time_left = GameRules.TURN_TIMEOUT
	if _round_end_pending:
		_finish_round()
	else:
		_push_state({"type": "timer"})
	# Yasa/gensoru son parayla verildiyse oylama bitince sıra devreder.

## Host: oyun sırasında ayrılan oyuncuyu sıradan, envanterden, meclisten ve
## hükümet süreçlerinden çıkarır. Onsuz sırası gelen/oy bekleyen oyun kilitlenirdi.
func remove_player(peer_id: int) -> void:
	if not _is_authority():
		return
	var idx := turn_order.find(peer_id)
	if idx == -1:
		return
	# PARTİ ÜYESİ AYRILDI: parti yaşamaya devam eder. Yardımcı giderse sadece
	# üyelikten düşer; genel başkan giderse parti yardımcıya geçer.
	var pid := party_of(peer_id)
	var keep_party := false
	if pid != peer_id:
		PartyManager.parties[pid].erase("deputy")
		keep_party = true
	elif PartyManager.deputy_of(pid) != -1:
		_rekey_party(pid, PartyManager.deputy_of(pid), -1)
		keep_party = true
	PartyManager.politicians.erase(peer_id)
	if keep_party:
		PartyManager.broadcast()
		_remove_from_turn_order(idx)
		inventories.erase(peer_id)
		funds.erase(peer_id)
		credibility.erase(peer_id)
		GovernmentManager.votes.erase(peer_id)
		_push_state({"type": "player_left", "peer_id": peer_id}, true)
		if turn_order.size() < GameRules.MIN_PLAYERS_TO_CONTINUE:
			_end_game(L.t("Yeterli oyuncu kalmadı."))
		return
	var was_current := idx == current_turn_index
	turn_order.remove_at(idx)
	inventories.erase(peer_id)
	funds.erase(peer_id)
	last_seats.erase(peer_id)
	election_seats.erase(peer_id)
	national_list.erase(peer_id)
	last_vote_shares.erase(peer_id)
	passed_threshold.erase(peer_id)
	turmoil.erase(peer_id)
	for province_id in last_province_results.keys():
		last_province_results[province_id].erase(peer_id)
	for province_id in organizations.keys():
		organizations[province_id].erase(peer_id)

	var wrapped := false
	if idx < current_turn_index:
		current_turn_index -= 1
	elif was_current:
		_turn_time_left = GameRules.TURN_TIMEOUT
		if current_turn_index >= turn_order.size():
			current_turn_index = 0
			wrapped = true

	if game_finished:
		_push_state({"type": "player_left", "peer_id": peer_id}, true)
		return
	GovernmentManager.remove_player(peer_id)
	_push_state({"type": "player_left", "peer_id": peer_id}, true)
	if turn_order.size() < GameRules.MIN_PLAYERS_TO_CONTINUE:
		_end_game(L.t("Yeterli oyuncu kalmadı."))
		return
	_finish_round_if_needed(wrapped)

# --- Parti siyaseti ------------------------------------------------------------------
## Bağımsız ve parti üyesi statüleri eski kayıtlar için de desteklenir.
const DISSOLVE_ENABLED := false
const DISSOLVE_CREDIBILITY := 8.0
const DISSOLVE_BLOC_SHARE := 0.5
## Bağımsız ya da üye mitingi güvenilirlik kazandırır.
const MITING_CREDIBILITY := 3.0
# Sorgular (arayüz ve host doğrulaması) -------------------------------------------

func is_party_member(peer_id: int) -> bool:
	return PartyManager.is_deputy(peer_id)

func can_dissolve(peer_id: int) -> bool:
	# 0.0.317: parti feshi oyundan kalktı (kod geçici partiler için duruyor).
	if not DISSOLVE_ENABLED:
		return false
	return can_choose_main_action(peer_id) and PartyManager.is_leader(peer_id) and not PartyManager.is_independent(peer_id) \
		and PartyManager.deputy_of(peer_id) == -1

func can_resign(peer_id: int) -> bool:
	return can_choose_main_action(peer_id) and is_party_member(peer_id)

## Yeni parti kurulursa eski partiden geçecek teşkilat payı (0 = eski parti yok).
## Eski partinin şu an devralınabilecek teşkilatları: il -> seviye.
## Yeni parti kurulunca geçecek teşkilat sayısı (arayüz önizlemesi için).
## Ayrılan siyasetçinin eski partisini kaydeder. dissolved_orgs: fesihte
## dağılan teşkilatlar (parti sürüyorsa boş).
## Eski partinin teşkilatlarından payı kadarını yeni partiye taşır.
## Dönüş: [geçen sayı, toplam, pay].
func credibility_add(peer_id: int, amount: float) -> void:
	credibility[peer_id] = clampf(credibility_of(peer_id) + amount, 0.0, CREDIBILITY_MAX)

# İstemci istekleri ------------------------------------------------------------------

func dissolve_party() -> void:
	var me := multiplayer.get_unique_id()
	if not can_dissolve(me):
		return
	if _is_authority():
		_apply_dissolve(me)
	else:
		_request_dissolve.rpc_id(1)

func resign_from_party() -> void:
	var me := multiplayer.get_unique_id()
	if not can_resign(me):
		return
	if _is_authority():
		_apply_resign(me)
	else:
		_request_resign.rpc_id(1)

## data: {"name", "icon_index", "bg_color"}
@rpc("any_peer", "reliable")
func _request_dissolve() -> void:
	if MultiplayerManager.is_host:
		_apply_dissolve(multiplayer.get_remote_sender_id())

@rpc("any_peer", "reliable")
func _request_resign() -> void:
	if MultiplayerManager.is_host:
		_apply_resign(multiplayer.get_remote_sender_id())

# Host: uygulama ------------------------------------------------------------------------

func _apply_dissolve(peer_id: int) -> void:
	if not can_dissolve(peer_id):
		return
	var pid := peer_id
	var party_name := _party_name(pid)
	var groups := PartyManager.groups_of(pid).duplicate()
	credibility_add(peer_id, -DISSOLVE_CREDIBILITY)
	# FESİH: vekillerin yarısı Bağımsızlar bloğuna, yarısı yakın partilere.
	var scattered := _scatter_seats(pid)
	var to_bloc := int(scattered[0])
	var rest := int(scattered[1])
	election_seats[pid] = 0
	last_vote_shares.erase(pid)
	previous_vote_shares.erase(pid)
	passed_threshold.erase(pid)
	for province_id in organizations.keys():
		organizations[province_id].erase(pid)
	populism.erase(pid)
	turmoil.erase(pid)
	_make_independent(peer_id, groups)
	PartyManager.broadcast()
	var gov_note := GovernmentManager.party_dissolved(pid)
	_push_state({"type": "party_change", "peer_id": peer_id, "message":
		L.t("%s, %s'yi FESHETTİ ve bağımsız kaldı. %d vekil Bağımsızlar'a, %d vekil yakın partilere geçti.%s") % [
		PoliticianPresets.display_name(peer_id), party_name, to_bloc, rest, gov_note]}, true)

## Üye partisinden istifa eder: bağımsız olur (parti bot başkanla sürer).
func _apply_resign(peer_id: int) -> void:
	if not can_resign(peer_id):
		return
	var pid := party_of(peer_id)
	var party_name := _party_name(pid)
	var groups := PartyManager.groups_of(pid).duplicate()
	PartyManager.parties[pid].erase("deputy")
	_make_independent(peer_id, groups)
	PartyManager.broadcast()
	_push_state({"type": "party_change", "peer_id": peer_id, "message":
		L.t("%s, %s'den istifa etti ve bağımsız devam ediyor.") % [PoliticianPresets.display_name(peer_id), party_name]}, true)

## Feshedilen partinin vekilleri: yarısı Bağımsızlar bloğuna, yarısı seçmen
## grupları en yakın partilere (grup yakınlığı ağırlıklı D'Hondt).
## Dönüş: [bloğa giden, partilere giden].
func _scatter_seats(pid: int) -> Array:
	var seats := int(last_seats.get(pid, 0))
	var to_bloc := int(round(seats * DISSOLVE_BLOC_SHARE))
	var others: Array = []
	for other in party_ids():
		if int(other) != pid and not PartyManager.is_independent(int(other)):
			others.append(int(other))
	if others.is_empty():
		to_bloc = seats
	if to_bloc > 0:
		_ensure_bloc()
		_move_seats(pid, PartyManager.BLOC_ID, to_bloc)
	var rest := int(last_seats.get(pid, 0))
	if rest > 0 and not others.is_empty():
		var weights := {}
		for other in others:
			weights[other] = group_closeness(pid, other) + 0.01
		var alloc := ElectionModel.dhondt(weights, others, rest)
		for other in others:
			if int(alloc.get(other, 0)) > 0:
				_move_seats(pid, int(other), int(alloc[other]))
	return [to_bloc, rest]

## Botun yeni partisi için rastgele ad, logo ve boşta bir renk.
## Siyasetçiyi bağımsız kayda çevirir (gri, kullanıcı simgeli, adıyla).
func _make_independent(peer_id: int, groups: Dictionary) -> void:
	PartyManager.parties[peer_id] = {
		"name": PoliticianPresets.display_name(peer_id).left(PartyManager.NAME_MAX_LENGTH + 10),
		"icon_index": PartyPresets.USER_ICON_INDEX,
		"icon_color": Color.WHITE,
		"bg_color": PartyPresets.INDEPENDENT_COLOR,
		"groups": groups,
		"independent": true,
		"ready": true,
	}

## Bağımsızlar bloğu kaydı (fesihte sahipsiz kalan vekiller).
func _ensure_bloc() -> void:
	if PartyManager.parties.has(PartyManager.BLOC_ID):
		return
	PartyManager.parties[PartyManager.BLOC_ID] = {
		"name": L.t("Bağımsızlar"),
		"icon_index": PartyPresets.USER_ICON_INDEX,
		"icon_color": Color.WHITE,
		"bg_color": PartyPresets.INDEPENDENT_COLOR.darkened(0.25),
		"groups": VoterGroups.neutral_affinities(),
		"bloc": true,
	}

## Parti verisi geçerli mi? (ad, ikon, renk; başka partide olmayan renk.)
func _shuffle(list: Array) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = list[i]
		list[i] = list[j]
		list[j] = tmp

## (ya da bot başkanın göreve geldiği andaki) oy oranı, "member_share": bot başkan
## eski başkandan (oyuncudan) devraldığında partinin oy oranı}.
func rekey_player(old_id: int, new_id: int) -> void:
	if PartyManager.parties.has(old_id):
		_rekey_party(old_id, new_id, PartyManager.deputy_of(old_id))
	else:
		for pid in PartyManager.parties.keys():
			if int(PartyManager.parties[pid].get("deputy", -1)) == old_id:
				PartyManager.parties[pid]["deputy"] = new_id
	if PartyManager.politicians.has(old_id):
		PartyManager.politicians[new_id] = PartyManager.politicians[old_id]
		PartyManager.politicians.erase(old_id)
	var idx := turn_order.find(old_id)
	if idx != -1:
		turn_order[idx] = new_id
	if int(turn_flow.get("peer", -1)) == old_id:
		turn_flow["peer"] = new_id
	for table in [funds, inventories, credibility]:
		if table.has(old_id):
			table[new_id] = table[old_id]
			table.erase(old_id)
	for table in [GovernmentManager.scores, GovernmentManager.votes]:
		if table.has(old_id):
			table[new_id] = table[old_id]
			table.erase(old_id)

## Host: tek bir istemciye tam oyun durumu (yeniden katılan oyuncu).
func send_full_state(peer_id: int) -> void:
	if MultiplayerManager.is_host and not _is_local_only():
		_receive_state.rpc_id(peer_id, _pack_state(true), {"type": "full"})

## Sıradaki yerini değiştirir: peer, anchor'un hemen ardından oynar.
func _remove_from_turn_order(idx: int) -> void:
	var was_current := idx == current_turn_index
	turn_order.remove_at(idx)
	if idx < current_turn_index:
		current_turn_index -= 1
	elif was_current:
		_turn_time_left = GameRules.TURN_TIMEOUT
		if current_turn_index >= turn_order.size():
			current_turn_index = 0

## PARTİ ANAHTARI DEĞİŞİR (genel başkan değişti): partiye ait bütün kayıtlar
## old_id'den new_id'ye taşınır. new_member: partide kalan üye (-1: yok).
func _rekey_party(old_id: int, new_id: int, new_member: int) -> void:
	var data: Dictionary = PartyManager.parties.get(old_id, {}).duplicate()
	data.erase("deputy")
	if new_member != -1:
		data["deputy"] = new_member
	PartyManager.parties.erase(old_id)
	PartyManager.parties[new_id] = data
	if voter_base.has(old_id):
		voter_base[new_id] = voter_base[old_id]
		voter_base.erase(old_id)
	for table in [populism, turmoil, law_rounds,
			miting_fatigue, election_groups,
			national_list, last_seats, election_seats, last_vote_shares, previous_vote_shares]:
		if table.has(old_id):
			table[new_id] = table[old_id]
			table.erase(old_id)
	var t := passed_threshold.find(old_id)
	if t != -1:
		passed_threshold[t] = new_id
	for nested in [last_province_results, organizations]:
		for province_id in nested.keys():
			var entry: Dictionary = nested[province_id]
			if entry.has(old_id):
				entry[new_id] = entry[old_id]
				entry.erase(old_id)
	for entry in economy.get("investments", []):
		if int(entry.get("party", -1)) == old_id:
			entry["party"] = new_id
		var amounts: Dictionary = entry.get("amounts", {})
		if amounts.has(old_id):
			amounts[new_id] = amounts[old_id]
			amounts.erase(old_id)
	GovernmentManager.rekey_party(old_id, new_id)

# --- Senkronizasyon ---------------------------------------------------------

func _pack_state(include_results: bool) -> Dictionary:
	var state := {
		"final_election_pending": final_election_pending, "nominations_reopened": nominations_reopened,
		"presidential_night": presidential_night,
		"president": president, "protocols": protocols, "finalists": finalists, "presidential_result": presidential_result,
		"version": state_version,
		"inventories": inventories,
		"turn_order": turn_order,
		"turn_index": current_turn_index,
		"world_settings": MultiplayerManager.world_settings,
		"voter_base": _vb_pack(),
		"turn_flow": turn_flow,
		"law_rounds": law_rounds,
		"tax_rounds": tax_rounds,
		"constitution_rounds": constitution_rounds,
		"populism": populism,
		"early_requests": early_requests,
		"previous_vote_shares": previous_vote_shares,
		"agenda": agenda,
		"crisis": crisis,
		"polls": polls,
		"axis_history": axis_history,
		"game_stats": game_stats,
		"national_list": national_list,
		"round": round_number,
		"turn_time_left": _turn_time_left,
		"election_hold": election_hold_left,
		"last_election_round": last_election_round,
		"elections_held": elections_held,
		"early": last_election_was_early,
		"vote_shares": last_vote_shares,
		"credibility": credibility,
		"music_track": music_track,
		"seats": last_seats,
		"election_seats": election_seats,
		"early_election_pending": early_election_pending,
		"election_anchor": election_anchor,
		"max_rounds_override": max_rounds_override,
		"passed": passed_threshold,
		"events": province_events,
		"organizations": organizations,
		"province_profiles": province_profiles,
		"miting_fatigue": miting_fatigue,
		"election_groups": election_groups,
		"economy": economy,
		"disaster": disaster,
		"approval": approval,
		"invest_requests": invest_requests,
		"cabinet": cabinet,
		"last_cabinet": last_cabinet,
		"cabinet_deck": cabinet_deck,
		"funds": funds,
		"game_finished": game_finished,
		"final_ranking": final_ranking,
		"end_reason": game_end_reason,
	}
	if include_results:
		state["map"] = GameMap.data
		state["province_results"] = last_province_results
	return state

func _apply_state(state: Dictionary) -> void:
	nominations_reopened = bool(state.get("nominations_reopened", false))
	final_election_pending = bool(state.get("final_election_pending", false))
	president = int(state.get("president", -1))
	protocols = _normalize_protocols(state.get("protocols", {}))
	finalists = state.get("finalists", [])
	presidential_result = state.get("presidential_result", {})
	presidential_night = state.get("presidential_night", {})
	state_version = int(state["version"])
	inventories = state["inventories"]
	# 0.0.166 öncesi kart adları ("mana_bonusu" → bağış kampanyası).
	for owner in inventories.keys():
		var hand: Array = inventories[owner]
		for i in hand.size():
			hand[i] = OLD_CARD_TYPES.get(String(hand[i]), hand[i])
		for removed in REMOVED_CARD_TYPES:
			while hand.has(removed):
				hand.erase(removed)
	turn_order = state["turn_order"]
	current_turn_index = int(state["turn_index"])
	var world: Dictionary = state.get("world_settings", MultiplayerManager.world_settings)
	if world != MultiplayerManager.world_settings:
		MultiplayerManager._apply_world_settings(world)
	var base: Dictionary = state.get("voter_base", {})
	if base != voter_base:
		_vb_unpack(base)
	turn_flow = state.get("turn_flow", {})
	_turn_serial = maxi(_turn_serial, int(turn_flow.get("serial", 0)))
	law_rounds = state.get("law_rounds", {})
	tax_rounds = state.get("tax_rounds", {})
	constitution_rounds = state.get("constitution_rounds", {})
	populism = state.get("populism", {})
	early_requests = state.get("early_requests", {})
	previous_vote_shares = state.get("previous_vote_shares", {})
	agenda = state.get("agenda", {})
	crisis = state.get("crisis", {})
	polls = state.get("polls", {})
	axis_history = state.get("axis_history", {})
	game_stats = state.get("game_stats", {})
	national_list = state.get("national_list", {})
	round_number = int(state["round"])
	_turn_deadline_ms = Time.get_ticks_msec() + int(float(state["turn_time_left"]) * 1000.0)
	_turn_time_synced = float(state["turn_time_left"])
	_election_hold_until_ms = Time.get_ticks_msec() + int(float(state.get("election_hold", 0.0)) * 1000.0)
	last_election_round = int(state["last_election_round"])
	elections_held = int(state.get("elections_held", 0))
	last_election_was_early = bool(state["early"])
	last_vote_shares = state["vote_shares"]
	credibility = state.get("credibility", {})
	music_track = String(state.get("music_track", "game"))
	last_seats = state["seats"]
	election_seats = state.get("election_seats", {})
	early_election_pending = bool(state.get("early_election_pending", false))
	election_anchor = int(state.get("election_anchor", 0))
	max_rounds_override = int(state.get("max_rounds_override", 0))
	GameRules.set_max_rounds_override(max_rounds_override)
	# Takvim çıpası her istemcide aynı olmalı (erken seçim sonrası).
	GameRules.set_election_anchor(election_anchor)
	passed_threshold = state["passed"]
	province_events = state["events"]
	organizations = state.get("organizations", {})
	miting_fatigue = state.get("miting_fatigue", {})
	election_groups = state.get("election_groups", {})
	# Eski sürüm durumunda ekonomi yoktur: güvenli başlangıç değerleri.
	economy = Economy.normalized(state.get("economy", {}))
	disaster = state.get("disaster", {})
	approval = state.get("approval", {})
	invest_requests = state.get("invest_requests", {})
	cabinet = state.get("cabinet", {})
	last_cabinet = state.get("last_cabinet", {})
	cabinet_deck = state.get("cabinet_deck", {})
	# PARTİ KASASI (milyon ¤). 0.0.166 öncesi durumda alan "mana" adındaydı;
	# para ölçeği eski değerlerle birebir kurulduğu için (bkz. GameRules) değer
	# aynen taşınır. İkisi de yoksa boş başlar (herkes 0).
	funds = state.get("funds", state.get("mana", {}))
	game_finished = bool(state["game_finished"])
	final_ranking = state["final_ranking"]
	game_end_reason = str(state["end_reason"])
	if state.has("map") and int((state["map"] as Dictionary).get("seed", -1)) != GameMap.seed_value():
		GameMap.set_data(state["map"])
		_vb_ready = false
	# Vekil sayıları HER durumda haritadan yeniden okunur: istemci haritayı aynı
	# tohumla kendisi üretince (seed eşit) bu tablo açılıştaki varsayılan
	# haritadan kalıyordu, her oyuncu ilde farklı vekil sayısı görüyordu.
	if state.has("map") or _province_seat_counts.size() != GameMap.province_ids().size():
		_load_province_seat_counts()
	if state.has("province_results"):
		last_province_results = state["province_results"]
	# Eski sürüm (ideoloji eksenli) bir host'un durumu sessizce yeni profillere
	# eşlenmez: geçersiz profiller hiç alınmaz (bkz. VoterGroups.is_valid_profile).
	if state.has("province_profiles") and province_profiles != state["province_profiles"] and _valid_profiles(state["province_profiles"]):
		province_profiles = state["province_profiles"]
		_vb_ready = false

static func _valid_profiles(profiles) -> bool:
	if not profiles is Dictionary:
		return false
	for province_id in profiles.keys():
		if not VoterGroups.is_valid_profile(profiles[province_id]):
			return false
	return true

## Host: durumu (sürümü artırarak) herkese yayınlar ve olayın sinyallerini
## kendi tarafında da doğrudan atar (.rpc() göndericide çalışmaz).
var _broadcast_snapshot: Dictionary = {}
var _received_snapshot: Dictionary = {}

func _push_state(event: Dictionary, include_results: bool = false) -> void:
	if not _pending_log.is_empty():
		event = event.duplicate()
		event["extra_log"] = _pending_log
		_pending_log = []
	if not _pending_dealt.is_empty():
		event = event.duplicate()
		event["dealt"] = _pending_dealt
		_pending_dealt = {}
	if not _pending_disaster_fx.is_empty():
		event = event.duplicate()
		event["disaster"] = _pending_disaster_fx
		_pending_disaster_fx = {}
	if not _pending_econ.is_empty():
		event = event.duplicate()
		if not event.has("econ"):
			event["econ"] = _pending_econ
		_pending_econ = {}
	state_version += 1
	if not _is_local_only():
		var full: bool = include_results or event.get("type", "") in ["full", "election", "player_left", "player_away", "player_back", "party_change"]
		var state := _pack_state(full)
		if full or _broadcast_snapshot.is_empty() or int(_broadcast_snapshot["version"]) != state_version - 1:
			_receive_state.rpc(state, event)
		else:
			_receive_state_delta.rpc(int(_broadcast_snapshot["version"]), _state_delta(state, _broadcast_snapshot), event)
		# Packed arrays use copy-on-write; nested dictionaries need a snapshot.
		_broadcast_snapshot = state.duplicate(true)
	_emit_post_event(event)

func _state_delta(state: Dictionary, previous: Dictionary) -> Dictionary:
	var changes := {}
	for key in state:
		if not previous.has(key) or state[key] != previous[key]:
			changes[key] = state[key]
	return changes

func _emit_post_event(event: Dictionary) -> void:
	var type: String = event.get("type", "")
	# Seçim: ekran ÖNCE donsun (bkz. GameScreen._on_election_completed), sonra
	# paneller güncellensin — yoksa sonuç bir an önceden görünüyordu.
	if type == "election":
		election_night_mode = "full"
		GameLog.note_election()
		election_completed.emit()
	if type == "runoff":
		election_night_mode = "runoff"
		runoff_completed.emit()
	if type == "pack_open" and int(event.get("peer_id", -1)) == multiplayer.get_unique_id():
		pack_opened.emit(event)
	inventories_updated.emit()
	if type in ["full", "player_left", "player_away", "player_back", "party_change"]:
		turn_order_updated.emit()
	turn_changed.emit(current_turn_peer_id())
	opinion_changed.emit()
	match type:
		"round", "runoff":
			round_advanced.emit()
		"game_over":
			game_over.emit()
		"full", "player_left", "party_change":
			seats_changed.emit()
		"played":
			if bool(event.get("seats_changed", false)):
				seats_changed.emit()
	if type == "full" and round_number == 1 and last_election_round == 0:
		event_log.clear()  # yeni oyun (istemci tarafı)
	if event.has("econ"):
		economy_event.emit(event["econ"])
	if type in ["cabinet", "round", "full"]:
		cabinet_changed.emit()
	if event.has("message"):
		opinion_event.emit(str(event["message"]))
		log_event(str(event["message"]), int(event.get("peer_id", -1)), String(event.get("province", "")), _log_kind(event), event.get("fx", {}))
	for extra in event.get("extra_log", []):
		log_event(String(extra["text"]), int(extra["peer_id"]), String(extra["province"]), String(extra["kind"]))
	if type == "secret_news":
		for i in event.get("news", []).size():
			var news: Dictionary = event["news"][i]
			if news.has("message"):
				opinion_event.emit(str(news["message"]))
				log_event(str(news["message"]), int(news.get("peer_id", -1)), "", _log_kind(news))
			# Batch içindeki her gazete ayrı kimlik alır.
			news = news.duplicate()
			news["news_id"] = "%d|%d" % [state_version, i]
			event_presented.emit(news, state_version)
	else:
		event_presented.emit(event, state_version)
	match type:
		"round", "runoff":
			log_event(L.t("%s başladı.") % GameRules.period_label(round_number), -1, "", "round")
		"election":
			log_event((L.t("%s erken seçimi yapıldı.") if last_election_was_early else L.t("%s genel seçimi yapıldı.")) % GameRules.election_label(last_election_round), -1, "", "election")
			var mine := party_of(multiplayer.get_unique_id())
			var trend := election_trend(mine)
			if trend != "":
				log_event(trend, mine, "", "election")

@rpc("authority", "reliable")
func _secret_play_confirmed(card_type: String) -> void:
	card_played.emit(multiplayer.get_unique_id(), card_type)

@rpc("authority", "reliable")
func _receive_state(state: Dictionary, event: Dictionary) -> void:
	_received_snapshot = state.duplicate(true)
	# Animasyon sinyalleri ESKİ state üzerinden kurulsun diye önce bunlar.
	if event.has("dealt"):
		var dealt: Dictionary = event["dealt"]
		card_drawn.emit(int(dealt["peer_id"]), str(dealt["card"]))
	match str(event.get("type", "")):
		"played":
			var shown := -1 if event.has("actor_hidden") else int(event["peer_id"])
			card_played.emit(shown, str(event["card"]))
	_apply_state(state)
	_emit_post_event(event)

## Same event and application path as a full snapshot; only transport is smaller.
@rpc("authority", "reliable")
func _receive_state_delta(base_version: int, changes: Dictionary, event: Dictionary) -> void:
	if state_version != base_version or int(_received_snapshot.get("version", -1)) != base_version:
		request_full_sync()
		return
	var state := _received_snapshot.duplicate()
	state.merge(changes, true)
	_receive_state(state, event)

@rpc("authority", "reliable")
func _heartbeat(card_version: int, gov_version: int, party_version: int) -> void:
	if card_version != state_version:
		request_full_sync()
	if gov_version != GovernmentManager.state_version:
		GovernmentManager.request_full_sync()
	if party_version != PartyManager.state_version:
		PartyManager.request_full_sync()

@rpc("any_peer", "reliable")
func _request_full_sync() -> void:
	if not MultiplayerManager.is_host:
		return
	_receive_state.rpc_id(multiplayer.get_remote_sender_id(), _pack_state(true), {"type": "full"})

@rpc("any_peer", "reliable")
func _request_play(hand_index: int, target_peer_id: int = -1, target_province: String = "") -> void:
	if not MultiplayerManager.is_host:
		return
	_apply_play(multiplayer.get_remote_sender_id(), hand_index, target_peer_id, target_province)

@rpc("any_peer", "reliable")
func _request_law(law_type: String) -> void:
	if not MultiplayerManager.is_host:
		return
	_apply_law(multiplayer.get_remote_sender_id(), law_type)

@rpc("any_peer", "reliable")
func _request_organization(province_id: String) -> void:
	if not MultiplayerManager.is_host:
		return
	_apply_organization(multiplayer.get_remote_sender_id(), province_id)

@rpc("any_peer", "reliable")
func _request_invest(province_id: String, state: float = 1.0, tier: int = DEFAULT_TIER) -> void:
	if not MultiplayerManager.is_host:
		return
	_apply_invest_move(multiplayer.get_remote_sender_id(), province_id, state, tier)

@rpc("any_peer", "reliable")
func _request_censure() -> void:
	if not MultiplayerManager.is_host:
		return
	_apply_censure_move(multiplayer.get_remote_sender_id())

@rpc("any_peer", "reliable")
func _request_miting(province_id: String, state: float = 0.0, focus: Array = [], tier: int = DEFAULT_MITING_TIER, smear_target: int = -1) -> void:
	if not MultiplayerManager.is_host:
		return
	_apply_miting_move(multiplayer.get_remote_sender_id(), province_id, state, focus, tier, smear_target)

@rpc("any_peer", "reliable")
func _request_cabinet_decision(index: int, kind: String) -> void:
	if not MultiplayerManager.is_host:
		return
	_apply_cabinet_decision(multiplayer.get_remote_sender_id(), index, kind)

@rpc("any_peer", "reliable")
func _request_pass() -> void:
	if not MultiplayerManager.is_host:
		return
	_apply_pass(multiplayer.get_remote_sender_id(), true)
