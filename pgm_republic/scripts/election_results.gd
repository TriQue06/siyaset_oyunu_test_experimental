extends Control
## SEÇİM GECESİ (0.0.340, "Masa Yayını" konsepti, konseptler/secim_gecesi_konseptleri_v5.html):
## ahşap üst bant; solda oyundaki milletvekili haritası (il renkleri + vekil
## pulları) ve en büyük üç il; ortada partilerin sütun yarışı; sağda meclis.
## Altta kayan SON DAKİKA bandı; liderlik değişince, baraj aşılınca ya da
## kaybedilince ekranı kesen şerit çıkar. Sayım yalnız gösterimdir; gazete ve
## sonraki oyun aşaması kesin host sonucunu kullanır.
## İKİ EKRAN (0.0.371): başkanlık sisteminde gece iki sanal ekrandır: solda
## milletvekili, sağda başkanlık. 5 saniyede bir kamera öbür ekrana kayar
## (zorunlu); alttaki iki küçük önizlemeden istenen ekrana geçilebilir.
## Başkanlık ikinci turunun gecesi yalnız başkanlık ekranıdır.

const DURATION := GameRules.ELECTION_NIGHT_SECONDS
const HOLD_AFTER := GameRules.ELECTION_NIGHT_HOLD
const REFRESH_INTERVAL := 0.1
## Harita (il renkleri + vekil pulları) biraz daha seyrek yenilenir.
const MAP_REFRESH_INTERVAL := 0.2
const BREAK_SECONDS := 2.4
const TICKER_SPEED := 120.0
const RANK_HYSTERESIS := 0.1
const CANVAS := Vector2(1440, 810)
const WOOD_DEEP := Color("5D3C1D")
## Bir ekranın (sayfanın) tasarım boyu; üst bandın altından başlar.
const PAGE := Vector2(1440, 678)
const TOP := 74.0
const SWITCH_SECONDS := GameRules.ELECTION_NIGHT_SWITCH
const SLIDE_SECONDS := 0.85
const PAGE_GAP := 120.0

const FLAVOR := [
	"Yurt genelinde sandıklar tek tek açılıyor",
	"Parti genel merkezlerinde heyecanlı bekleyiş sürüyor",
	"Sonuçlar kesin değildir, sayım devam ediyor",
	"Liderlerin seçim gecesi açıklaması bekleniyor",
	"Meclis aritmetiği son sandıklarla netleşecek",
	"Baraj çevresindeki partiler için gerilim sürüyor",
]
const PRES_FLAVOR := [
	"Başkanlık için sandıklar açılıyor",
	"Adayların seçim merkezlerinde bekleyiş sürüyor",
	"Kazanmak için geçerli oyların yarısından fazlası gerekiyor",
	"Destek veren partilerin seçmeni sandıkta belirleyici",
]

var _sim := ElectionNightSim.new()
var _t := 0.0
var _finished := false
var _leaving := false
var _hold_left := HOLD_AFTER
var _sample: Dictionary = {}
var _refresh_left := 0.0
var _map_refresh_left := 0.0
## Meclis diyagramında partilerin sabit sırası: işçi desteği yüksek olanlar
## solda, işveren desteği yüksek olanlar sağda (sadece görsel sıralama).
var _party_order: Array = []
## peer_id -> {"percent", "rank"} ekranda gösterilen (yumuşatılmış) değerler.
var _display: Dictionary = {}
var _targets: Dictionary = {}
## Bu istemcinin partisi (sütunda "SEN").
var _me := -1
var _largest: Array = []
var _laid_out := false
var _blink := 0.0
var _paper_started := false
var _event_fx: EventFx

# Olay takibi (şerit ve kayan bant)
var _break_queue: Array = []
var _break_left := 0.0
var _leader = -1
var _leader_since := 0.0
var _above: Dictionary = {}
var _above_changed_at: Dictionary = {}
var _done_provinces: Dictionary = {}
var _majority_fired: Dictionary = {}
var _last_wave := -1
var _ticker_round := 0

var _canvas: Control
var _map: Node2D
var _seat_markers: Node2D
var _sea: Panel
var _live: LiveBadge
var _status: Label
var _status_box: Panel
var _counted_value: Label
var _counted_done: Label
var _counted_wave: Label
var _progress: ProgressStrip
var _cities: Array = []
var _race: RaceColumns
var _parliament: ParliamentDiagram
var _majority_mark: MajorityMark
var _tally: SeatTally
var _ticker: TickerStrip
var _clock: Label
var _breaking: HeadlineStrip
var _stamp: PanelContainer

# İki ekran
var _duration := DURATION
var _has_parl := true
var _has_pres := false
var _dual := false
var _stage: Control
## Ekranlar soldan sağa: [vekil, başkanlık] (yalnız var olanlar).
var _pages: Array = []
var _page_index := 0
var _cam := 0.0
var _slide_from := 0.0
var _slide_t := 1.0
var _switch_left := SWITCH_SECONDS
var _minis: Array = []
## _board'un panoyu eklediği sayfa.
var _target: Control
## Gazeteler sırayla: biri bitmeden öbürü kuyruğa girmez (hızlanmasın).
var _papers: Array = []

# Başkanlık ekranı
var _pres: Dictionary = {}
var _pres_cands: Array = []
## parti -> {aday: oyunun o adaya giden oranı}
var _pres_transfer: Dictionary = {}
var _pres_shares: Dictionary = {}
var _pres_display: Dictionary = {}
var _pres_leader := -1
var _pres_leader_since := 0.0
var _pres_over: Dictionary = {}
var _map_pres: Node2D
var _cities_pres: Array = []
var _cand_race: CandidateRace
var _office: OfficeBoard

func _ready() -> void:
	# 0.0.402: seçim gecesi menünün arkasında oynamasın (geçiş sırasında açıldıysa da).
	SettingsOverlay.close_for_event()
	AudioManager.play_music("election")
	_pres = CardManager.presidential_night
	_has_parl = CardManager.election_night_mode != "runoff"
	_has_pres = not _pres.is_empty()
	if not _has_parl and not _has_pres:
		_has_parl = true
	_dual = _has_parl and _has_pres
	_duration = DURATION if _has_parl else GameRules.RUNOFF_NIGHT_SECONDS
	_sim.setup(CardManager.last_province_results, CardManager.last_vote_shares, CardManager.last_seats,
		CardManager.passed_threshold, MultiplayerManager.election_threshold, _seed(), _duration)
	_prepare_pres()
	_me = CardManager.party_of(multiplayer.get_unique_id())
	_party_order = _sim.peer_ids.duplicate()
	_party_order.sort_custom(func(a, b):
		var ia: Dictionary = _party(a).get("groups", {})
		var ib: Dictionary = _party(b).get("groups", {})
		var ea := float(ia.get("isveren", 50)) - float(ia.get("isci", 50))
		var eb := float(ib.get("isveren", 50)) - float(ib.get("isci", 50))
		if ea != eb:
			return ea < eb
		return int(a) < int(b))
	for peer_id in _sim.peer_ids:
		_display[peer_id] = {"percent": 0.0, "rank": float(_party_order.find(peer_id))}
	_largest = _sim.province_ids.duplicate()
	var electorate: Dictionary = GameMap.electorate_counts()
	_largest.sort_custom(func(a, b):
		if int(_sim.province_seats[a]) != int(_sim.province_seats[b]):
			return int(_sim.province_seats[a]) > int(_sim.province_seats[b])
		if int(electorate.get(a, 0)) != int(electorate.get(b, 0)):
			return int(electorate.get(a, 0)) > int(electorate.get(b, 0))
		return String(a) < String(b))
	_largest = _largest.slice(0, 3)
	# 0.0.392 KESKİN YAZI: tuval ve sayfalar ölçeklenerek çizilir; Godot yazıyı
	# normalde ölçeksiz boyda rasterleştirip sonra küçülttüğü için seçim
	# gecesinin bütün yazıları yumuşak / bulanık çıkıyordu. Açıkken glifler
	# ekrandaki gerçek boyunda çizilir (alt öğeler kökten devralır).
	oversampling_with_scale = CanvasItem.OVERSAMPLING_WITH_SCALE_ENABLED
	_build_ui()
	_event_fx = EventFx.new()
	add_child(_event_fx)
	get_viewport().size_changed.connect(_layout)
	_layout()
	await get_tree().process_frame
	_layout()
	_laid_out = true
	if _has_parl:
		_ticker.push(L.t("Yurt genelinde sandıklar açılmaya başladı, sonuçlar kesin değildir"))
	if _has_pres:
		_ticker.push(_pres_opening_line())
	_refresh()
	_refresh_map()

## Her istemcide aynı gece oynansın diye tohum sonuçtan türetilir.
func _seed() -> int:
	var keys: Array = CardManager.last_seats.keys()
	keys.sort()
	var text := str(CardManager.last_election_round) + ("" if _has_parl else "|runoff")
	for peer_id in keys:
		text += "|%s:%d" % [str(peer_id), int(CardManager.last_seats[peer_id])]
	return hash(text)

func _process(delta: float) -> void:
	if not _laid_out:
		return
	if not _finished:
		_t = minf(_t + delta, _duration)
		_refresh_left -= delta
		_map_refresh_left -= delta
		if _refresh_left <= 0.0:
			_refresh_left = REFRESH_INTERVAL
			_refresh()
		if _map_refresh_left <= 0.0 or _finished:
			_map_refresh_left = MAP_REFRESH_INTERVAL
			_refresh_map()
	_animate(delta)

	if _finished and not _leaving:
		_hold_left -= delta
		if _hold_left <= 0.0 and not _paper_started:
			_start_paper()
		elif _paper_started and not _event_fx.is_playing():
			if not _next_paper():
				_leave()

## Sayım saati 0..18 (oyundaki sayım dalgalarının anahtar zamanları bu ölçekte).
func _count_clock() -> float:
	return clampf(_t / (_duration * ElectionNightSim.SETTLE), 0.0, 1.0) * 18.0

# --- Veri -> ekran -------------------------------------------------------------

func _refresh() -> void:
	_sample = _sim.sample(_t)
	var counted: float = float(_sample["counted"])
	_counted_value.text = L.pct(counted)
	_progress.value = counted / 100.0
	var clock := _count_clock()
	var wave := mini(5, int(clock / 3.0))
	# Hızlı veri akışı: her dalganın ilk yarım saniyesi (bkz. ElectionNightSim.COUNT_KEYS).
	var surge := not _finished and clock > 0.0 and clock < 18.0 and fmod(clock, 3.0) < 0.5
	_progress.surge = surge
	var done := 0
	for province_id in _sim.province_ids:
		if float(_sample["provinces"][province_id]["c"]) >= 1.0:
			done += 1
	_counted_done.text = L.t("SAYIMI BİTEN İL %d/%d") % [done, _sim.province_ids.size()]
	if clock >= 18.0:
		_counted_wave.text = L.t("SAYIM TAMAMLANDI")
		_set_status(L.t("SONUÇ"))
	elif surge:
		_counted_wave.text = L.t("VERİ AKIŞI")
		_set_status(L.t("VERİ AKIŞI"))
	else:
		_counted_wave.text = L.t("%d. DALGA") % (wave + 1)
		_set_status(L.t("SAYIM SÜRÜYOR"))
	var minutes := 21 * 60 + int(clock / 18.0 * 105.0)
	_clock.text = "%02d:%02d" % [(minutes / 60) % 24, minutes % 60]

	if _has_parl:
		_refresh_parties(counted)
		_refresh_parliament()
		_refresh_cities()
		_detect_events(wave)
	if _has_pres:
		_refresh_pres()
		_detect_pres_events()
	if _t >= _duration and not _finished:
		_finish()

func _refresh_parties(counted: float) -> void:
	var national: Dictionary = _sample["national"]
	var ranked: Array = _party_order.duplicate() if _targets.is_empty() else _targets.keys()
	if counted > 0.0:
		# Önceki sıradan başla. İki komşu ancak fark eşiğini aşınca yer değiştirir.
		var margin := 0.0 if _t >= _duration else RANK_HYSTERESIS
		for i in range(1, ranked.size()):
			var peer = ranked[i]
			var j := i
			while j > 0 and float(national[peer]) > float(national[ranked[j - 1]]) + margin:
				ranked[j] = ranked[j - 1]
				j -= 1
			ranked[j] = peer
	_targets.clear()
	var seats: Dictionary = _sample["seats"]
	var eligible: Array = _sample["eligible"]
	for i in ranked.size():
		var peer_id = ranked[i]
		_targets[peer_id] = {
			"percent": float(national.get(peer_id, 0.0)), "rank": float(i),
			"seats": int(seats.get(peer_id, 0)), "below": counted > 0.0 and not eligible.has(peer_id),
		}

func _set_status(text: String) -> void:
	if _status.text == text:
		return
	_status.text = text
	_place_status()

func _refresh_parliament() -> void:
	var seats: Dictionary = _sample["seats"]
	var entries: Array = []
	var assigned := 0
	for peer_id in _party_order:
		var n := int(seats.get(peer_id, 0))
		assigned += n
		entries.append({"seats": n, "color": _party_color(peer_id)})
	entries.append({"seats": maxi(0, _sim.total_seats - assigned), "color": UiTheme.PANEL_LIGHT})
	_parliament.set_results(entries)
	var rows: Array = []
	for peer_id in _sim.peer_ids:
		rows.append({"name": _party_name(peer_id), "color": _party_color(peer_id), "icon": _party_icon(peer_id),
			"seats": int(seats.get(peer_id, 0)), "me": int(peer_id) == _me,
			"below": not (_sample["eligible"] as Array).has(peer_id) and float(_sample["counted"]) > 0.0,
			"percent": float(_sample["national"].get(peer_id, 0.0))})
	_tally.rows = rows
	_tally.majority = _majority()
	_tally.queue_redraw()

func _majority() -> int:
	return _sim.total_seats / 2 + 1

## Harita, oyundaki MİLLETVEKİLİ katmanının aynısı: il, o ilde en çok vekil
## çıkaran partinin renginde (%18 beyazla), üstünde vekil pulları. Sayılmamış
## il boş, pulları beyaz; sayıldıkça renk koyulaşır.
func _refresh_map() -> void:
	if _sample.is_empty():
		return
	if _map_pres != null:
		_refresh_pres_map()
	if _map == null:
		return
	var colors := {}
	var pawns := {}
	for id in _sample["provinces"]:
		var p: Dictionary = _sample["provinces"][id]
		var c := float(p["c"])
		var seats: Dictionary = p["seats"]
		var shares: Dictionary = p["shares"]
		var order: Array = seats.keys()
		order.sort_custom(func(a, b):
			if int(seats[a]) != int(seats[b]):
				return int(seats[a]) > int(seats[b])
			return float(shares.get(a, 0.0)) > float(shares.get(b, 0.0)))
		var list: Array = []
		var total := int(_sim.province_seats.get(id, 0))
		if c <= 0.0 or order.is_empty():
			colors[id] = UiTheme.PANEL_LIGHT
		else:
			colors[id] = _party_color(order[0]).lerp(Color.WHITE, 0.18).lerp(UiTheme.PANEL_LIGHT, (1.0 - c) * 0.6)
			for peer_id in order:
				for i in int(seats[peer_id]):
					list.append(_party_color(peer_id))
		while list.size() < total:
			list.append(Color.WHITE)
		pawns[id] = list
	_map.replace_province_colors(colors)
	_seat_markers.set_all(pawns)

func _refresh_cities() -> void:
	for i in _cities.size():
		var card: CityCard = _cities[i]
		card.visible = i < _largest.size()
		if not card.visible:
			continue
		var id := String(_largest[i])
		var p: Dictionary = _sample["provinces"].get(id, {})
		var shares: Dictionary = p.get("shares", {})
		var seats: Dictionary = p.get("seats", {})
		var order: Array = shares.keys()
		order.sort_custom(func(a, b): return float(shares[a]) > float(shares[b]) if shares[a] != shares[b] else int(a) < int(b))
		var lines: Array = []
		for k in mini(3, order.size()):
			var pid = order[k]
			lines.append({"name": _party_name(pid), "color": _party_color(pid), "icon": _party_icon(pid), "percent": float(shares[pid])})
		var by_seats: Array = seats.keys()
		by_seats.sort_custom(func(a, b):
			if int(seats[a]) != int(seats[b]):
				return int(seats[a]) > int(seats[b])
			return float(shares.get(a, 0.0)) > float(shares.get(b, 0.0)))
		var pawns: Array = []
		for pid in by_seats:
			for n in int(seats[pid]):
				pawns.append(_party_color(pid))
		card.title = GameMap.name_of(id)
		card.seats = int(_sim.province_seats.get(id, 0))
		card.counted = float(p.get("c", 0.0))
		card.lines = lines
		card.pawns = pawns
		card.closed = card.counted >= 1.0
		var gap := 0.0
		if order.size() > 1:
			gap = float(shares[order[0]]) - float(shares[order[1]])
		if order.is_empty():
			card.status = ""
		elif card.closed:
			var winner = by_seats[0] if not by_seats.is_empty() else order[0]
			card.status = L.t("BİTTİ · %s %d VEKİL") % [_party_name(winner).to_upper(), int(seats.get(winner, 0))]
			card.winner_color = _party_color(winner)
		elif gap < 3.0:
			card.status = L.t("KIL PAYI · %s puan") % String.num(gap, 1).replace(".", "," if not L.is_en() else ".")
		else:
			card.status = L.t("FARK %s puan") % String.num(gap, 1).replace(".", "," if not L.is_en() else ".")
		card.queue_redraw()

func _animate(delta: float) -> void:
	_blink += delta
	_live.blink = _blink
	_live.queue_redraw()
	var k := 1.0 - exp(-7.0 * delta)
	_animate_pages(delta)
	if _has_pres:
		_animate_pres(k)
	if _race != null:
		_animate_race(k)
	for mini in _minis:
		(mini as MiniScreen).queue_redraw()
	_progress.blink = _blink
	_progress.queue_redraw()
	_ticker.advance(delta, TICKER_SPEED)

	# Şerit: kuyruktan sırayla, her biri BREAK_SECONDS kalır.
	if _break_left > 0.0:
		_break_left -= delta
	elif not _break_queue.is_empty():
		var item: Dictionary = _break_queue.pop_front()
		_breaking.show_headline(String(item.get("tag", L.t("SON DAKİKA"))), String(item["head"]), String(item["sub"]),
			_party_color(item["party"]), _party_icon(item["party"]))
		_break_left = BREAK_SECONDS
	_breaking.advance(delta)

func _animate_race(k: float) -> void:
	var rows: Array = []
	for peer_id in _sim.peer_ids:
		var d: Dictionary = _display[peer_id]
		var target: Dictionary = _targets.get(peer_id, {"percent": 0.0, "rank": d["rank"], "seats": 0, "below": false})
		d["percent"] = lerpf(float(d["percent"]), float(target["percent"]), k)
		d["rank"] = lerpf(float(d["rank"]), float(target["rank"]), k)
		rows.append({
			"name": _party_name(peer_id), "color": _party_color(peer_id), "icon": _party_icon(peer_id),
			"percent": d["percent"], "rank": d["rank"], "seats": target["seats"], "below": target["below"],
			"me": int(peer_id) == _me, "lead": int(roundf(float(target["rank"]))) == 0,
		})
	_race.rows = rows
	_race.queue_redraw()

func _push_break(party, head: String, sub: String, tag: String = "") -> void:
	_break_queue.append({"party": party, "head": head, "sub": sub, "tag": tag if tag != "" else L.t("SON DAKİKA")})
	while _break_queue.size() > 2:  # geride kalmasın: canlı yayın
		_break_queue.pop_front()
	_ticker.push("%s %s" % [head, sub])

func _detect_events(wave: int) -> void:
	var counted := float(_sample["counted"])
	if counted <= 0.0 or _finished:
		return
	var national: Dictionary = _sample["national"]
	if wave != _last_wave:
		_last_wave = wave
		if wave > 0:
			var order: Array = national.keys()
			order.sort_custom(func(a, b): return float(national[a]) > float(national[b]))
			if order.size() > 1:
				_ticker.push(L.t("%d. sayım dalgası: %s %s ile önde, %s %s") % [wave + 1,
					_party_name(order[0]), L.pct(float(national[order[0]])), _party_name(order[1]), L.pct(float(national[order[1]]))])

	var leader = _top_peer(national)
	if counted >= 6.0 and leader != _leader:
		if _leader != -1 and _t - _leader_since > 2.0:
			_push_break(leader, L.t("%s öne geçti!") % _party_name(leader),
				L.t("%s · %s ikinci sıraya düştü") % [L.pct(float(national[leader])), _party_name(_leader)])
		_leader = leader
		_leader_since = _t

	if counted >= 12.0:
		var eligible: Array = _sample["eligible"]
		for peer_id in _sim.peer_ids:
			var above := eligible.has(peer_id)
			if not _above.has(peer_id):
				_above[peer_id] = above
				_above_changed_at[peer_id] = _t
			elif above != bool(_above[peer_id]) and _t - float(_above_changed_at[peer_id]) > 3.0:
				_above[peer_id] = above
				_above_changed_at[peer_id] = _t
				_push_break(peer_id, (L.t("%s barajın üstüne çıktı!") if above else L.t("%s barajın altına düştü!")) % _party_name(peer_id),
					L.t("%s · baraj %s") % [L.pct(float(national[peer_id])), L.pct(MultiplayerManager.election_threshold)])

	var provinces: Dictionary = _sample["provinces"]
	for province_id in _sim.province_ids:
		var p: Dictionary = provinces[province_id]
		if float(p["c"]) < 1.0 or _done_provinces.has(province_id):
			continue
		_done_provinces[province_id] = true
		if int(_sim.province_seats[province_id]) >= 9 or _largest.has(province_id):
			var seats: Dictionary = p["seats"]
			var winner = _top_peer(seats)
			if winner != -1:
				_ticker.push(L.t("%s · sayım bitti: %s %d vekil kazandı") % [GameMap.name_of(String(province_id)).to_upper(),
					_party_name(winner), int(seats[winner])])

	if counted >= 40.0:
		var seats: Dictionary = _sample["seats"]
		for peer_id in seats.keys():
			if int(seats[peer_id]) >= _majority() and not _majority_fired.has(peer_id):
				_majority_fired[peer_id] = true
				_push_break(peer_id, L.t("%s tek başına çoğunlukta!") % _party_name(peer_id),
					L.t("%d vekil · çoğunluk %d") % [int(seats[peer_id]), _majority()])

func _top_peer(values: Dictionary):
	var best = -1
	for peer_id in values.keys():
		if best == -1 or float(values[peer_id]) > float(values[best]):
			best = peer_id
	return best

func _finish() -> void:
	_finished = true
	_t = _duration
	_break_queue.clear()
	_break_left = 0.0
	if _has_parl:
		_finish_parl()
	if _has_pres:
		_finish_pres()
	_live.text = L.t("SONUÇ")
	_set_status(L.t("SONUÇ"))
	# KESİN OLMAYAN SONUÇLAR damgası basılır.
	_stamp.show()
	_stamp.scale = Vector2.ONE * 2.2
	_stamp.modulate.a = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_property(_stamp, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_stamp, "modulate:a", 1.0, 0.18)

func _finish_parl() -> void:
	var national: Dictionary = _sample["national"]
	# Birinci parti gazetedeki gibi VEKİL sayısına göre (eşitlikte oy oranı).
	var seats: Dictionary = _sample.get("seats", {})
	var winner = _top_peer(national)
	for peer_id in seats.keys():
		if winner == -1 or int(seats[peer_id]) > int(seats.get(winner, 0)) \
				or (int(seats[peer_id]) == int(seats.get(winner, 0)) and float(national.get(peer_id, 0.0)) > float(national.get(winner, 0.0))):
			winner = peer_id
	if winner != -1:
		_ticker.push(L.t("Tüm sandıklar açıldı. Birinci parti %s: %s, %d vekil") % [
			_party_name(winner), L.pct(float(national[winner])), int(seats.get(winner, 0))])
		_push_break(winner, L.t("%s birinci parti oldu!") % _party_name(winner),
			L.t("%s · %d vekil") % [L.pct(float(national[winner])), int(seats.get(winner, 0))], L.t("SONUÇ"))

## Kayan bant boşalınca: güncel sıralama ya da genel bir haber cümlesi.
func _ticker_filler() -> String:
	_ticker_round += 1
	if _has_pres and (not _has_parl or _ticker_round % 4 == 3) and not _pres_cands.is_empty() \
			and float(_sample.get("counted", 0.0)) > 0.0:
		var parts: Array = [L.t("BAŞKANLIK") + " · " + L.t("AÇILAN SANDIK %s") % L.pct(float(_sample["counted"]))]
		for c in _ranked_candidates():
			parts.append("%s %s" % [_party_name(c), L.pct(float(_pres_shares.get(c, 0.0)))])
		return "   ·   ".join(PackedStringArray(parts))
	if not _has_parl:
		return L.t(PRES_FLAVOR[(_ticker_round / 2) % PRES_FLAVOR.size()])
	var national: Dictionary = _sample.get("national", {})
	if _ticker_round % 2 == 1 and float(_sample.get("counted", 0.0)) > 0.0:
		var ids: Array = national.keys()
		ids.sort_custom(func(a, b): return float(national[a]) > float(national[b]))
		var parts: Array = [L.t("AÇILAN SANDIK %s") % L.pct(float(_sample["counted"]))]
		for peer_id in ids:
			parts.append("%s %s" % [_party_name(peer_id), L.pct(float(national[peer_id]))])
		return "   ·   ".join(PackedStringArray(parts))
	return L.t(FLAVOR[(_ticker_round / 2) % FLAVOR.size()])

func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	# 0.0.389: tek kişilik oyunda yayın erken geçildiyse tur hemen sürer.
	CardManager.release_election_hold()
	SceneTransition.fade_to_scene("res://scenes/GameScreen.tscn")

# --- Parti bilgisi ---------------------------------------------------------------

func _party(peer_id) -> Dictionary:
	return PartyManager.data_of(peer_id)

func _party_name(peer_id) -> String:
	return String(_party(peer_id).get("name", MultiplayerManager.players.get(peer_id, {}).get("name", "?")))

## Parti logosu (piyonun üstüne çizilir).
func _party_icon(peer_id) -> Texture2D:
	var party := _party(peer_id)
	if not party.has("icon_index"):
		return null
	return PartyPresets.get_icon_texture(int(party["icon_index"]), 64)

func _party_color(peer_id) -> Color:
	var color: Color = _party(peer_id).get("bg_color", Color(0.5, 0.5, 0.5))
	color.a = 1.0
	return color

# --- Arayüz kurulumu ---------------------------------------------------------------

## Pano çerçeveleri ve başlıkları: [konum, başlık, sağdaki not].
var _boards: Array = []

func _board(rect: Rect2, title: String, note: String) -> void:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiSkin.board())
	panel.position = rect.position
	panel.size = rect.size
	_target.add_child(panel)
	var head := _label(title, 21, UiTheme.TEAL)
	head.position = rect.position + Vector2(20, 13)
	_target.add_child(head)
	var small := _label(note, 13, UiTheme.TEXT_MUTED, UiTheme.body_black())
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	small.position = rect.position + Vector2(rect.size.x * 0.4, 18)
	small.size = Vector2(rect.size.x * 0.6 - 22, 20)
	_target.add_child(small)
	_boards.append(panel)

func _build_ui() -> void:
	add_child(TableSurface.felt())
	_canvas = Control.new()
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.size = CANVAS
	add_child(_canvas)

	# --- Üst ahşap bant ---
	var band := TableSurface.wood("band")
	band.position = Vector2.ZERO
	band.size = Vector2(CANVAS.x, 74)
	_canvas.add_child(band)
	_live = LiveBadge.new()
	_live.text = L.t("CANLI")
	_live.position = Vector2(24, 21)
	_live.size = Vector2(108, 34)
	band.add_child(_live)
	var title := _label(L.t("SEÇİM GECESİ"), 34, UiTheme.WOOD_TEXT)
	title.position = Vector2(148, 3)
	title.add_theme_color_override("font_shadow_color", WOOD_DEEP)
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 2)
	band.add_child(title)
	var kind_text := L.t("ERKEN SEÇİM") if CardManager.last_election_was_early else L.t("GENEL SEÇİM")
	if not _has_parl:
		kind_text = L.t("BAŞKANLIK İKİNCİ TURU") if String(_pres.get("kind", "")) == "runoff" else L.t("BAŞKANLIK SEÇİMİ")
	elif _has_pres:
		kind_text += " + " + L.t("BAŞKANLIK SEÇİMİ")
	var sub := _label("%s · %s" % [GameRules.election_label(CardManager.last_election_round).to_upper(), kind_text],
		13, UiTheme.WOOD_TEXT_MUTED, UiTheme.body_black())
	sub.position = Vector2(150, 44)
	band.add_child(sub)
	_status_box = Panel.new()
	_status_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_box.add_theme_stylebox_override("panel", UiSkin.flat(WOOD_DEEP, 6))
	band.add_child(_status_box)
	_status = _label("", 14, Color("FFD75A"))
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_box.add_child(_status)
	var counted_title := _label(L.t("AÇILAN SANDIK"), 16, UiTheme.WOOD_TEXT)
	counted_title.position = Vector2(1010, 8)
	band.add_child(counted_title)
	_counted_value = _label("", 27, UiTheme.WOOD_TEXT)
	_counted_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counted_value.position = Vector2(1120, 0)
	_counted_value.size = Vector2(150, 36)
	band.add_child(_counted_value)
	_progress = ProgressStrip.new()
	_progress.position = Vector2(1010, 38)
	_progress.size = Vector2(250, 10)
	band.add_child(_progress)
	_counted_done = _label("", 12, UiTheme.WOOD_TEXT_MUTED)
	_counted_done.position = Vector2(1010, 51)
	band.add_child(_counted_done)
	_counted_wave = _label("", 12, UiTheme.WOOD_TEXT_MUTED)
	_counted_wave.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counted_wave.position = Vector2(1120, 51)
	_counted_wave.size = Vector2(150, 18)
	band.add_child(_counted_wave)

	# --- Ekranlar: kayan sahne (vekil solda, başkanlık sağda) ---
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.clip_contents = true
	_stage.position = Vector2(0, TOP)
	_stage.size = Vector2(CANVAS.x, 666.0 - TOP)
	_canvas.add_child(_stage)
	if _has_parl:
		_target = _new_page()
		_build_parl_page()
	if _has_pres:
		_target = _new_page()
		_build_pres_page()
	if _dual:
		_build_minis()
	_place_pages()

	# --- Alt: SON DAKİKA bandı ---
	_build_ticker()

	# --- Ekranı kesen şerit ve sonuç damgası ---
	_build_overlays()

func _new_page() -> Control:
	var page := Control.new()
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.size = PAGE
	_stage.add_child(page)
	_pages.append(page)
	return page

## Sayfa içindeki haritayı denize sığdırır.
func _add_map(sea: Panel) -> Node2D:
	var map: Node2D = (load("res://scenes/Map.tscn") as PackedScene).instantiate()
	map.draw_sea = false
	_target.add_child(map)
	var native := GameMap.map_size()
	if native.x > 0.0 and native.y > 0.0:
		var fit := minf((sea.size.x - 24.0) / native.x, (sea.size.y - 24.0) / native.y)
		map.scale = Vector2.ONE * fit
		map.position = sea.position + (sea.size - native * fit) * 0.5
	return map

func _add_sea(rect: Rect2) -> Panel:
	var sea := TableSurface.sea()
	sea.position = rect.position
	sea.size = rect.size
	_target.add_child(sea)
	return sea

## Sayfa koordinatları: tuvaldeki y'den TOP çıkarılmış hali.
func _build_parl_page() -> void:
	# --- Sol: milletvekili haritası ve en büyük üç il ---
	_board(Rect2(20, 18, 540, 356), L.t("Milletvekili haritası"), L.t("il başına vekil"))
	_sea = _add_sea(Rect2(34, 58, 512, 302))
	_map = _add_map(_sea)
	_seat_markers = _map.get_node("SeatMarkers")
	_seat_markers.show()

	_board(Rect2(20, 390, 540, 270), L.t("En büyük üç il"), L.t("vekil sayısına göre"))
	for i in 3:
		var card := CityCard.new()
		card.position = Vector2(36 + i * 172, 428)
		card.size = Vector2(164, 218)
		_target.add_child(card)
		_cities.append(card)

	# --- Orta: sütun yarışı ---
	_board(Rect2(578, 18, 476, 642), L.t("Sandık yarışı"), L.t("ülke geneli oy oranı"))
	_race = RaceColumns.new()
	_race.position = Vector2(594, 58)
	_race.size = Vector2(444, 590)
	_race.threshold = MultiplayerManager.election_threshold
	var top_share := 0.0
	for peer_id in CardManager.last_vote_shares.keys():
		top_share = maxf(top_share, float(CardManager.last_vote_shares[peer_id]))
	# Ölçek oyun boyunca sabit: kesin sonucun en yükseğinin biraz üstü.
	_race.scale_max = maxf(35.0, ceilf(top_share * 1.18 / 5.0) * 5.0)
	_target.add_child(_race)

	# --- Sağ: meclis ---
	_board(Rect2(1072, 18, 348, 642), L.t("Meclis"), L.t("çoğunluk %d") % _majority())
	_parliament = ParliamentDiagram.new()
	_parliament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parliament.position = Vector2(1090, 94)
	_parliament.size = Vector2(312, 160)
	_target.add_child(_parliament)
	_majority_mark = MajorityMark.new()
	_majority_mark.diagram = _parliament
	_majority_mark.majority = _majority()
	_majority_mark.total = _sim.total_seats
	_majority_mark.position = _parliament.position - Vector2(0, 26)
	_majority_mark.size = _parliament.size + Vector2(0, 26)
	_target.add_child(_majority_mark)
	_tally = SeatTally.new()
	_tally.position = Vector2(1090, 272)
	_tally.size = Vector2(312, 372)
	_target.add_child(_tally)

func _build_ticker() -> void:
	var ticker_bg := Panel.new()
	ticker_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ticker_bg.add_theme_stylebox_override("panel", UiSkin.flat(UiTheme.PANEL_DARK, 0))
	ticker_bg.position = Vector2(0, 762)
	ticker_bg.size = Vector2(CANVAS.x, 48)
	_canvas.add_child(ticker_bg)
	var edge := ColorRect.new()
	edge.color = UiTheme.EDGE
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	edge.position = Vector2(0, -3)
	edge.size = Vector2(CANVAS.x, 3)
	ticker_bg.add_child(edge)
	var tag := Panel.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_theme_stylebox_override("panel", UiSkin.flat(UiTheme.RED, 0))
	tag.size = Vector2(160, 48)
	ticker_bg.add_child(tag)
	var tag_label := _label(L.t("SON DAKİKA"), 21, Color.WHITE)
	tag_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.add_child(tag_label)
	var clock_box := Panel.new()
	clock_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_box.add_theme_stylebox_override("panel", UiSkin.flat(UiTheme.TEAL, 0))
	clock_box.position = Vector2(CANVAS.x - 92, 0)
	clock_box.size = Vector2(92, 48)
	ticker_bg.add_child(clock_box)
	_clock = _label("21:00", 23, Color.WHITE)
	_clock.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clock_box.add_child(_clock)
	_ticker = TickerStrip.new()
	_ticker.position = Vector2(160, 0)
	_ticker.size = Vector2(CANVAS.x - 160 - 92, 48)
	_ticker.filler = _ticker_filler
	ticker_bg.add_child(_ticker)

func _build_overlays() -> void:
	# MANŞET SATIRI (0.0.372): son dakika haberleri ekranın ortasını kesmez;
	# altta, SON DAKİKA bandının üstündeki manşet satırında çıkar. İkili
	# gecede sağında ekran önizlemeleri durur.
	_breaking = HeadlineStrip.new()
	_breaking.position = Vector2(20, 672)
	_breaking.size = Vector2((988.0 if _dual else CANVAS.x - 20.0) - 20.0, 84)
	_breaking.show_headline(L.t("SEÇİM GECESİ"), L.t("Sandıklar açılıyor") if _has_parl else L.t("Başkanlık için sandıklar açılıyor"),
		L.t("Sonuçlar kesin değildir, sayım devam ediyor"), UiTheme.TEAL, null)
	_canvas.add_child(_breaking)

	_stamp = PanelContainer.new()
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var stamp_style := UiSkin.flat(Color(UiTheme.PANEL_DARK, 0.93), 12)
	stamp_style.border_color = UiTheme.RED
	stamp_style.set_border_width_all(5)
	stamp_style.content_margin_left = 24
	stamp_style.content_margin_right = 24
	stamp_style.content_margin_top = 4
	stamp_style.content_margin_bottom = 6
	_stamp.add_theme_stylebox_override("panel", stamp_style)
	var stamp_label := _label(L.t("KESİN OLMAYAN SONUÇLAR"), 42, UiTheme.RED)
	_stamp.add_child(stamp_label)
	_canvas.add_child(_stamp)
	_stamp.reset_size()
	_stamp.pivot_offset = _stamp.size * 0.5
	_stamp.position = Vector2(CANVAS.x * 0.5, 330) - _stamp.size * 0.5
	_stamp.rotation = deg_to_rad(-7.0)
	_stamp.hide()

func _place_status() -> void:
	var font := UiTheme.mono()
	var w := font.get_string_size(_status.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 22.0
	_status_box.position = Vector2(400, 26)
	_status_box.size = Vector2(w, 24)
	_status.position = Vector2.ZERO
	_status.size = _status_box.size

## Tuval 1440x810 tasarlanır; ekrana sığacak kadar ölçeklenip ortalanır.
func _layout() -> void:
	var screen := get_viewport_rect().size
	var factor := minf(screen.x / CANVAS.x, screen.y / CANVAS.y)
	_canvas.scale = Vector2.ONE * factor
	_canvas.position = ((screen - CANVAS * factor) * 0.5).round()
	_place_status()

## Sonuç gazeteleri seçim ekranında oynar; bitince (ya da animasyonlar
## kapalıysa hemen) oyun ekranına dönülür.
func _start_paper() -> void:
	_paper_started = true
	if _has_parl:
		_queue_parl_paper()
	if _has_pres:
		_queue_pres_paper()
	if not _next_paper():
		_leave()

# --- İki ekran: yerleşim, kayma, önizlemeler ----------------------------------------

## Sayfaları kameraya göre dizer. İkili gecede ekranlar yan yana iki sanal
## ekrandır; geçişte kamera biraz geri çekilip öbür ekrana kayar.
func _place_pages() -> void:
	if _pages.is_empty():
		return
	var s := _stage.size.y / PAGE.y
	if _dual and _slide_t < 1.0:
		s *= 1.0 - 0.08 * sin(PI * _slide_t)
	var w := PAGE.x * s
	for i in _pages.size():
		var page: Control = _pages[i]
		var offset := float(i) - _cam
		page.scale = Vector2.ONE * s
		page.position = Vector2((_stage.size.x - w) * 0.5 + offset * (w + PAGE_GAP),
			(_stage.size.y - PAGE.y * s) * 0.5)
		page.visible = absf(offset) < 0.999

func _animate_pages(delta: float) -> void:
	if not _dual:
		return
	_switch_left -= delta
	if _switch_left <= 0.0:
		_go_page(1 - _page_index)
	if _slide_t < 1.0:
		_slide_t = minf(1.0, _slide_t + delta / SLIDE_SECONDS)
		var e := _slide_t
		e = 4.0 * e * e * e if e < 0.5 else 1.0 - pow(-2.0 * e + 2.0, 3.0) * 0.5
		_cam = lerpf(_slide_from, float(_page_index), e)
		_place_pages()

## Ekrana geç (önizleme tıklaması, ok tuşları ya da 5 saniyelik zorunlu geçiş).
## Her geçiş sayacı baştan başlatır.
func _go_page(index: int) -> void:
	if not _dual:
		return
	index = clampi(index, 0, _pages.size() - 1)
	_switch_left = SWITCH_SECONDS
	if index == _page_index:
		return
	_slide_from = _cam
	_page_index = index
	_slide_t = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if not _dual or not event.is_pressed() or event.is_echo():
		return
	if event.is_action("ui_left"):
		_go_page(0)
	elif event.is_action("ui_right"):
		_go_page(1)
	elif event.is_action("ui_focus_next"):
		_go_page(1 - _page_index)
	else:
		return
	get_viewport().set_input_as_handled()

func _build_minis() -> void:
	var plate := Panel.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", UiSkin.board())
	plate.position = Vector2(1000, 672)
	plate.size = Vector2(420, 84)
	_canvas.add_child(plate)
	for i in 2:
		var mini := MiniScreen.new()
		mini.kind = "parl" if i == 0 else "pres"
		mini.index = i
		mini.source = self
		mini.position = Vector2(1014 + i * 198, 676)
		mini.size = Vector2(188, 76)
		mini.pressed.connect(_go_page)
		_canvas.add_child(mini)
		_minis.append(mini)

## Önizlemelerin çizdiği özet veri.
func mini_state(index: int) -> Dictionary:
	var out := {"active": index == _page_index, "progress": 1.0 - clampf(_switch_left / SWITCH_SECONDS, 0.0, 1.0),
		"counted": float(_sample.get("counted", 0.0)), "rows": []}
	if index == 0:
		for peer_id in _party_order:
			var d: Dictionary = _display.get(peer_id, {})
			out["rows"].append({"color": _party_color(peer_id), "percent": float(d.get("percent", 0.0)),
				"seats": int(_targets.get(peer_id, {}).get("seats", 0))})
		out["total"] = _sim.total_seats
	else:
		for c in _pres_order:
			out["rows"].append({"color": _party_color(c), "share": float(_pres_display[c]["share"]), "name": _party_name(c)})
		out["winner"] = _office.state == "winner" if _office != null else false
		out["icon"] = _party_icon(int(_pres.get("winner", -1))) if out["winner"] else null
		out["accent"] = _party_color(int(_pres.get("winner", -1))) if out["winner"] else PresidentSeal.GOLD
	return out

# --- Başkanlık ekranı ------------------------------------------------------------------

var _pres_order: Array = []
## aday -> [{"color", "icon", "name"}] destekleyen partiler
var _pres_endorsers: Dictionary = {}
var _pres_web: Array = []
## Partinin başkanlık oyu çarpanı (büyük partiler biraz daha çok alır).
var _pres_boost: Dictionary = {}

func _prepare_pres() -> void:
	if not _has_pres:
		return
	for c in _pres.get("candidates", []):
		_pres_cands.append(int(c))
	var transfer: Dictionary = _pres.get("transfer", {})
	for pid in transfer:
		var row := {}
		for c in transfer[pid]:
			row[int(c)] = float(transfer[pid][c])
		_pres_transfer[int(pid)] = row
	var boost: Dictionary = _pres.get("boost", {})
	for pid in boost:
		_pres_boost[int(pid)] = float(boost[pid])
	var shares: Dictionary = CardManager.last_vote_shares
	var vote := func(pid) -> float: return float(shares.get(pid, shares.get(str(pid), 0.0)))
	_pres_order = _pres_cands.duplicate()
	_pres_order.sort_custom(func(a, b): return vote.call(a) > vote.call(b) if vote.call(a) != vote.call(b) else a < b)
	for i in _pres_order.size():
		_pres_display[_pres_order[i]] = {"share": 0.0, "rank": float(i)}
		_pres_shares[_pres_order[i]] = 0.0
		_pres_endorsers[_pres_order[i]] = []
	var choices := {}
	var raw: Dictionary = _pres.get("endorsements", {})
	for pid in raw:
		choices[int(pid)] = int(raw[pid])
	var parties: Array = []
	for pid in shares:
		parties.append(int(pid))
	parties.sort_custom(func(a, b): return vote.call(a) > vote.call(b) if vote.call(a) != vote.call(b) else a < b)
	for pid in parties:
		var choice := int(choices.get(pid, -1))
		var mode := "neutral"
		if choice == pid and _pres_cands.has(pid):
			mode = "own"
		elif _pres_cands.has(choice):
			mode = "endorse"
			(_pres_endorsers[choice] as Array).append({"color": _party_color(pid), "icon": _party_icon(pid), "name": _party_name(pid)})
		_pres_web.append({"id": pid, "name": _party_name(pid), "color": _party_color(pid), "icon": _party_icon(pid), "mode": mode,
			"target_name": _party_name(choice) if mode == "endorse" else "", "target_color": _party_color(choice) if mode == "endorse" else Color.WHITE,
			"target_icon": _party_icon(choice) if mode == "endorse" else null})

func _pres_opening_line() -> String:
	if _pres_cands.is_empty():
		return L.t("Başkanlık için aday çıkmadı")
	var names: Array = []
	for c in _pres_order:
		names.append(_party_name(c))
	if String(_pres.get("kind", "")) == "runoff":
		return L.t("Başkanlık ikinci turu: %s yarışıyor") % " - ".join(PackedStringArray(names))
	return L.t("Başkanlık için %d aday yarışıyor: %s") % [names.size(), ", ".join(PackedStringArray(names))]

func _ranked_candidates() -> Array:
	return _pres_order.duplicate()

## Partilerin oy oranlarından adayların oy oranı (yüzde, toplam 100).
func _cand_shares(shares: Dictionary) -> Dictionary:
	var out := {}
	for c in _pres_cands:
		out[c] = 0.0
	var total := 0.0
	for pid in shares:
		var row: Dictionary = _pres_transfer.get(int(pid), {})
		for c in row:
			if out.has(c):
				var v := float(shares[pid]) * float(row[c]) * float(_pres_boost.get(int(pid), 1.0))
				out[c] = float(out[c]) + v
				total += v
	if total > 0.0:
		for c in out:
			out[c] = float(out[c]) * 100.0 / total
	return out

func _build_pres_page() -> void:
	var runoff := String(_pres.get("kind", "")) == "runoff"
	_board(Rect2(20, 18, 540, 356), L.t("Başkanlık haritası"), L.t("ilde önde giden aday"))
	var sea := _add_sea(Rect2(34, 58, 512, 302))
	_map_pres = _add_map(sea)
	_board(Rect2(20, 390, 540, 270), L.t("En büyük üç il"), L.t("başkanlık oyu"))
	for i in 3:
		var card := CityCard.new()
		card.position = Vector2(36 + i * 172, 428)
		card.size = Vector2(164, 218)
		card.sub = L.t("başkanlık oyu")
		_target.add_child(card)
		_cities_pres.append(card)
	_board(Rect2(578, 18, 476, 642), L.t("Başkanlık ikinci turu") if runoff else L.t("Başkanlık yarışı"), L.t("adaylara giden oy"))
	_cand_race = CandidateRace.new()
	_cand_race.position = Vector2(594, 58)
	_cand_race.size = Vector2(444, 590)
	_cand_race.runoff = runoff
	_target.add_child(_cand_race)
	_board(Rect2(1072, 18, 348, 642), L.t("Makam"), L.t("kim kimi destekliyor"))
	_office = OfficeBoard.new()
	_office.position = Vector2(1086, 52)
	_office.size = Vector2(320, 600)
	_office.me = _me
	_office.web = _pres_web
	_office.state = "empty" if _pres_cands.is_empty() else "count"
	_target.add_child(_office)

func _refresh_pres() -> void:
	var counted := float(_sample["counted"])
	if counted > 0.0 and not _pres_cands.is_empty() and not _finished:
		_pres_shares = _cand_shares(_sample["national"])
		var margin := 0.0 if _t >= _duration else RANK_HYSTERESIS
		for i in range(1, _pres_order.size()):
			var c = _pres_order[i]
			var j := i
			while j > 0 and float(_pres_shares[c]) > float(_pres_shares[_pres_order[j - 1]]) + margin:
				_pres_order[j] = _pres_order[j - 1]
				j -= 1
			_pres_order[j] = c
	_refresh_pres_cities()

func _refresh_pres_map() -> void:
	var colors := {}
	for id in _sample["provinces"]:
		var p: Dictionary = _sample["provinces"][id]
		var c := float(p["c"])
		if c <= 0.0 or _pres_cands.is_empty():
			colors[id] = UiTheme.PANEL_LIGHT
			continue
		var cs := _cand_shares(p["shares"])
		var best := -1
		var second := 0.0
		for cand in cs:
			if best == -1 or float(cs[cand]) > float(cs[best]):
				if best != -1:
					second = maxf(second, float(cs[best]))
				best = cand
			else:
				second = maxf(second, float(cs[cand]))
		var margin := float(cs[best]) - second
		# Fark açıldıkça renk koyulaşır; kıl payı iller açık kalır.
		var color := _party_color(best).lerp(Color.WHITE, 0.1 + 0.38 * (1.0 - clampf(margin / 25.0, 0.0, 1.0)))
		colors[id] = color.lerp(UiTheme.PANEL_LIGHT, (1.0 - c) * 0.6)
	_map_pres.replace_province_colors(colors)

func _refresh_pres_cities() -> void:
	for i in _cities_pres.size():
		var card: CityCard = _cities_pres[i]
		card.visible = i < _largest.size()
		if not card.visible:
			continue
		var id := String(_largest[i])
		var p: Dictionary = _sample["provinces"].get(id, {})
		var counted := float(p.get("c", 0.0))
		var cs: Dictionary = _cand_shares(p.get("shares", {})) if counted > 0.0 else {}
		var order: Array = cs.keys()
		order.sort_custom(func(a, b): return float(cs[a]) > float(cs[b]) if cs[a] != cs[b] else int(a) < int(b))
		var lines: Array = []
		for k in mini(4, order.size()):
			var c = order[k]
			lines.append({"name": _party_name(c), "color": _party_color(c), "icon": _party_icon(c), "percent": float(cs[c])})
		card.title = GameMap.name_of(id)
		card.seats = 0
		card.counted = counted
		card.lines = lines
		card.pawns = []
		card.closed = counted >= 1.0
		var gap := 0.0
		if order.size() > 1:
			gap = float(cs[order[0]]) - float(cs[order[1]])
		if order.is_empty():
			card.status = L.t("ADAY YOK") if _pres_cands.is_empty() else ""
		elif card.closed:
			card.status = L.t("BİTTİ · %s ÖNDE") % _party_name(order[0]).to_upper()
			card.winner_color = _party_color(order[0])
		elif gap < 3.0:
			card.status = L.t("KIL PAYI · %s puan") % String.num(gap, 1).replace(".", "," if not L.is_en() else ".")
		else:
			card.status = L.t("FARK %s puan") % String.num(gap, 1).replace(".", "," if not L.is_en() else ".")
		card.queue_redraw()

func _detect_pres_events() -> void:
	var counted := float(_sample["counted"])
	if _finished or counted < 6.0 or _pres_order.size() < 2:
		return
	var leader: int = _pres_order[0]
	if leader != _pres_leader:
		if _pres_leader != -1 and _t - _pres_leader_since > 2.0:
			_push_break(leader, L.t("%s başkanlık yarışında öne geçti!") % _party_name(leader),
				L.t("%s · %s ikinci sıraya düştü") % [L.pct(float(_pres_shares[leader])), _party_name(_pres_leader)], L.t("BAŞKANLIK"))
		_pres_leader = leader
		_pres_leader_since = _t
	if counted < 20.0 or String(_pres.get("kind", "")) == "runoff":
		return
	for c in _pres_cands:
		var over := float(_pres_shares[c]) > 50.0
		if not _pres_over.has(c):
			_pres_over[c] = [over, _t]
		elif over != bool(_pres_over[c][0]) and _t - float(_pres_over[c][1]) > 3.0:
			_pres_over[c] = [over, _t]
			_push_break(c, (L.t("%s %%50'nin üstüne çıktı!") if over else L.t("%s %%50'nin altına indi!")) % _party_name(c),
				(L.t("%s · ilk turda kazanabilir") if over else L.t("%s · ikinci tur ihtimali")) % L.pct(float(_pres_shares[c])), L.t("BAŞKANLIK"))

func _animate_pres(k: float) -> void:
	var counted := float(_sample.get("counted", 0.0))
	var rows: Array = []
	for i in _pres_order.size():
		var c: int = _pres_order[i]
		var d: Dictionary = _pres_display[c]
		d["share"] = lerpf(float(d["share"]), float(_pres_shares.get(c, 0.0)), k)
		d["rank"] = lerpf(float(d["rank"]), float(i), k)
		rows.append({"id": c, "name": _party_name(c), "color": _party_color(c), "icon": _party_icon(c),
			"share": d["share"], "rank": d["rank"], "me": c == _me, "lead": i == 0 and counted > 0.0,
			"endorsers": _pres_endorsers.get(c, [])})
	_cand_race.rows = rows
	_cand_race.counted = counted
	_cand_race.queue_redraw()
	if _office.state == "count" and not _pres_order.is_empty() and counted > 0.0:
		var lead: int = _pres_order[0]
		_office.lead = {"name": _party_name(lead), "color": _party_color(lead), "icon": _party_icon(lead),
			"share": float(_pres_display[lead]["share"])}
	_office.counted = counted
	_office.blink = _blink
	_office.queue_redraw()

func _finish_pres() -> void:
	var result: Dictionary = _pres.get("result", {})
	for c in _pres_cands:
		_pres_shares[c] = float(result.get(c, result.get(str(c), _pres_shares.get(c, 0.0))))
	_pres_order.sort_custom(func(a, b): return float(_pres_shares[a]) > float(_pres_shares[b]) if _pres_shares[a] != _pres_shares[b] else a < b)
	var winner := int(_pres.get("winner", -1))
	var fins: Array = _pres.get("finalists", [])
	_cand_race.finished = true
	_cand_race.winner = winner
	_cand_race.finalists = fins.map(func(x): return int(x))
	if winner != -1:
		_office.state = "winner"
		_office.lead = {"name": _party_name(winner), "color": _party_color(winner), "icon": _party_icon(winner),
			"share": float(_pres_shares.get(winner, 0.0))}
		_ticker.push(L.t("BAŞKANLIK · %s seçimi %s oyla kazandı") % [_party_name(winner), L.pct(float(_pres_shares.get(winner, 0.0)))])
		_push_break(winner, L.t("YENİ BAŞKAN: %s!") % _party_name(winner),
			L.t("%s oyla seçildi") % L.pct(float(_pres_shares.get(winner, 0.0))), L.t("BAŞKANLIK"))
	elif fins.size() >= 2:
		_office.state = "runoff"
		_office.finalists = []
		for f in fins:
			_office.finalists.append({"name": _party_name(f), "color": _party_color(f), "icon": _party_icon(f),
				"share": float(_pres_shares.get(int(f), 0.0))})
		_ticker.push(L.t("BAŞKANLIK · kimse %%50'yi geçemedi, %s ile %s ikinci tura kaldı") % [_party_name(fins[0]), _party_name(fins[1])])
		_push_break(int(fins[0]), L.t("BAŞKANLIK İKİNCİ TURA KALDI!"),
			L.t("%s ile %s bir sonraki turun sonunda yarışacak") % [_party_name(fins[0]), _party_name(fins[1])], L.t("BAŞKANLIK"))
	else:
		_office.state = "empty"
		_push_break(-1, L.t("BAŞKANLIK İÇİN ADAY ÇIKMADI"), L.t("Bir sonraki tur yeniden aday gösterilebilir"), L.t("BAŞKANLIK"))
	# Mühür basılır.
	_office.pop = 1.45
	var tween := create_tween()
	tween.tween_property(_office, "pop", 1.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Gazeteler: vekil sonucu, sonra başkanlık sonucu (sırayla, biri bitince öbürü).
func _queue_parl_paper() -> void:
	var winner := -1
	for peer_id in CardManager.last_seats.keys():
		if winner == -1 or int(CardManager.last_seats[peer_id]) > int(CardManager.last_seats[winner]):
			winner = int(peer_id)
	if winner == -1:
		return
	var seats := int(CardManager.last_seats.get(winner, 0))
	var majority := seats * 2 > _sim.total_seats
	_papers.append(["el|%d" % CardManager.last_election_round, {
		"headline": L.t("SANDIKTAN TEK PARTİ ÇOĞUNLUĞU!") if majority else L.t("SANDIKTAN KOALİSYON MECLİSİ ÇIKTI!"),
		"subtitle": L.t("%s seçimi: %s %d vekille birinci (oy oranı %s).") % [
			GameRules.election_label(CardManager.last_election_round), _party_name(winner), seats,
			L.pct(float(CardManager.last_vote_shares.get(winner, 0.0)))],
		"party": winner, "accent": UiTheme.GOLD, "stamp": L.t("BİRİNCİ PARTİ"), "sound": "law_passed",
		"status": L.t("%d VEKİL") % seats}])

func _queue_pres_paper() -> void:
	var key := "pr|%d|%s" % [int(_pres.get("round", 0)), String(_pres.get("kind", ""))]
	var winner := int(_pres.get("winner", -1))
	var fins: Array = _pres.get("finalists", [])
	if winner != -1:
		var share := float(_pres_shares.get(winner, 0.0))
		_papers.append([key, {"headline": L.t("YENİ BAŞKAN: %s!") % _party_name(winner).to_upper(),
			"subtitle": L.t("%s başkanlık seçimini %s oyla kazandı. Kabineyi başkan kuracak.") % [_party_name(winner), L.pct(share)],
			"party": winner, "accent": PresidentSeal.GOLD, "stamp": L.t("BAŞKAN"), "sound": "law_passed",
			"status": L.t("%s OY") % L.pct(share)}])
	elif fins.size() >= 2:
		var a := int(fins[0])
		var b := int(fins[1])
		_papers.append([key, {"headline": L.t("BAŞKANLIK İKİNCİ TURA KALDI!"),
			"subtitle": L.t("%s (%s) ile %s (%s) bir sonraki turun sonunda yarışacak.") % [_party_name(a),
				L.pct(float(_pres_shares.get(a, 0.0))), _party_name(b), L.pct(float(_pres_shares.get(b, 0.0)))],
			"party": a, "accent": PresidentSeal.RIBBON, "stamp": L.t("İKİNCİ TUR"), "sound": "censure_open",
			"status": L.t("KİMSE %50'Yİ GEÇEMEDİ")}])
	else:
		_papers.append([key, {"headline": L.t("BAŞKANLIK İÇİN ADAY ÇIKMADI"),
			"subtitle": L.t("Hiçbir parti aday göstermedi; bir sonraki tur yeniden aday gösterilebilir."),
			"party": -1, "accent": UiTheme.RED, "stamp": L.t("MAKAM BOŞ"), "sound": "law_rejected",
			"status": L.t("ADAY YOK")}])

func _next_paper() -> bool:
	while not _papers.is_empty():
		var item: Array = _papers.pop_front()
		if _event_fx.present(String(item[0]), item[1]):
			return true
	return false

func _label(text: String, font_size: int, color: Color, font: Font = null) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font if font != null else UiTheme.mono())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

# --- Çizim parçaları ---------------------------------------------------------------

## CANLI rozeti: kırmızı, yanıp sönen beyaz nokta.
class LiveBadge extends Control:
	var text := ""
	var blink := 0.0

	func _draw() -> void:
		draw_style_box(UiSkin.flat(UiTheme.RED, 7), Rect2(Vector2.ZERO, size))
		var a := 0.2 + 0.8 * absf(cos(blink * 3.2))
		draw_circle(Vector2(17, size.y * 0.5), 5, Color(1, 1, 1, a))
		var font := UiTheme.mono()
		draw_string(font, Vector2(29, size.y * 0.5 + 8), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 32, 21, Color.WHITE)

## Açılan sandık çubuğu; veri akışında parlar.
class ProgressStrip extends Control:
	var value := 0.0
	var surge := false
	var blink := 0.0

	func _draw() -> void:
		var r := size.y * 0.5
		draw_style_box(UiSkin.flat(Color("5D3C1D"), int(r)), Rect2(Vector2.ZERO, size))
		var w := size.x * clampf(value, 0.0, 1.0)
		if w > 1.0:
			var color := UiTheme.GOLD
			if surge:
				color = color.lerp(Color("FFF1B8"), 0.5 + 0.5 * sin(blink * 18.0))
			draw_style_box(UiSkin.flat(color, int(r)), Rect2(0, 0, maxf(w, size.y), size.y))

## En büyük üç ilden biri: sayım halkası, ilk üç parti, vekil kareleri, durum.
class CityCard extends Control:
	var title := ""
	var seats := 0
	var counted := 0.0
	var lines: Array = []
	var pawns: Array = []
	var status := ""
	var closed := false
	var winner_color := UiTheme.TEAL
	## Boş değilse "%d vekil" yerine yazılır (başkanlık ekranı).
	var sub := ""
	var _card := UiSkin.card()

	func _draw() -> void:
		draw_style_box(_card, Rect2(Vector2.ZERO, size))
		var font := UiTheme.mono()
		var body := UiTheme.body_black()
		# Sayım halkası
		var rc := Vector2(26, 27)
		draw_arc(rc, 15, 0, TAU, 40, UiTheme.SLOT, 5, true)
		if counted > 0.0:
			draw_arc(rc, 15, -PI * 0.5, -PI * 0.5 + TAU * clampf(counted, 0, 1), 40, UiTheme.TEAL, 5, true)
		var pct := L.pct(counted * 100.0, 0)
		draw_string(font, rc + Vector2(-16, 4), pct, HORIZONTAL_ALIGNMENT_CENTER, 32, 10, UiTheme.INK)
		var fs := RaceColumnsHelper.fit(font, title, size.x - 54, 17, 12)
		draw_string(font, Vector2(48, 25), title, HORIZONTAL_ALIGNMENT_LEFT, size.x - 54, fs, UiTheme.INK)
		draw_string(body, Vector2(48, 41), sub if sub != "" else L.t("%d vekil") % seats, HORIZONTAL_ALIGNMENT_LEFT, size.x - 54, 11, UiTheme.TEXT_MUTED)
		# İlk üç parti
		var top := 0.0
		for e in lines:
			top = maxf(top, float(e["percent"]))
		for i in lines.size():
			var e: Dictionary = lines[i]
			var y := 54.0 + i * 25.0
			draw_pawn_static(self, Vector2(17, y + 10), 10, e["color"], e["icon"])
			draw_string(font, Vector2(33, y + 9), String(e["name"]), HORIZONTAL_ALIGNMENT_LEFT, size.x - 92, 12, UiTheme.INK)
			var bar := Rect2(33, y + 13, size.x - 92, 6)
			draw_style_box(UiSkin.flat(UiTheme.SLOT, 3), bar)
			bar.size.x *= clampf(float(e["percent"]) / maxf(1.0, top), 0, 1)
			if bar.size.x > 0:
				draw_style_box(UiSkin.flat(e["color"], 3), bar)
			draw_string(font, Vector2(size.x - 58, y + 18), L.pct(float(e["percent"])), HORIZONTAL_ALIGNMENT_RIGHT, 50, 15, UiTheme.INK)
		# Vekil kareleri
		var per_row := maxi(1, int((size.x - 20) / 11.0))
		for i in seats:
			var color: Color = pawns[i] if i < pawns.size() else UiTheme.SLOT
			var p := Vector2(10 + (i % per_row) * 11, 134 + (i / per_row) * 11)
			draw_style_box(UiSkin.flat(color, 2), Rect2(p, Vector2(9, 9)))
		# Durum
		if status != "":
			var sfs := RaceColumnsHelper.fit(font, status, size.x - 32, 12, 9)
			var w := font.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x + 16
			var box := Rect2(8, size.y - 30, w, 22)
			draw_style_box(UiSkin.flat(winner_color if closed else UiTheme.SLOT, 6), box)
			draw_string(font, box.position + Vector2(8, 16), status, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, Color.WHITE if closed else UiTheme.TEAL)

	static func draw_pawn_static(ci: CanvasItem, center: Vector2, radius: float, color: Color, icon: Texture2D) -> void:
		ci.draw_circle(center, radius, color, true, -1.0, true)
		if icon != null:
			ci.draw_texture_rect(icon, Rect2(center - Vector2.ONE * radius * 0.62, Vector2.ONE * radius * 1.24), false)

## Sütun yarışı: partiler oy oranı kadar yükselen sütunlar; sıra değişince
## sütunlar yer değiştirir. Altta vekil sayısı ve sıra rozeti.
class RaceColumns extends Control:
	var rows: Array = []
	var threshold := 0.0
	var scale_max := 35.0

	func _draw() -> void:
		var font := UiTheme.mono()
		var body := UiTheme.body_black()
		var left := 46.0
		var top := 88.0
		var bottom := size.y - 118.0
		var gh := bottom - top
		var step := 10.0 if scale_max <= 60.0 else 20.0
		var v := step
		while v <= scale_max + 0.01:
			var gy := bottom - gh * v / scale_max
			draw_line(Vector2(left, gy), Vector2(size.x, gy), UiTheme.PANEL_LIGHT, 1.0)
			draw_string(font, Vector2(0, gy + 5), L.pct(v, 0), HORIZONTAL_ALIGNMENT_LEFT, left - 6, 13, UiTheme.TEXT_DIM)
			v += step
		var n := maxi(1, rows.size())
		var col_w := minf(66.0, (size.x - left) / n - 8.0)
		var slot := 0.0 if n == 1 else (size.x - left - col_w) / (n - 1)
		for r in rows:
			var x: float = left + float(r["rank"]) * slot
			var alpha := 0.45 if r["below"] else 1.0
			var color: Color = r["color"]
			var h := gh * clampf(float(r["percent"]) / scale_max, 0.0, 1.0)
			var bar := Rect2(x + 5, bottom - h, col_w - 10, h)
			if h > 0.5:
				if r["me"]:
					var ring := StyleBoxFlat.new()
					ring.bg_color = UiTheme.GOLD
					ring.set_corner_radius_all(12)
					ring.corner_radius_bottom_left = 4
					ring.corner_radius_bottom_right = 4
					draw_style_box(ring, bar.grow(3))
				var sb := StyleBoxFlat.new()
				sb.bg_color = Color(color, alpha)
				sb.corner_radius_top_left = 10
				sb.corner_radius_top_right = 10
				sb.corner_radius_bottom_left = 3
				sb.corner_radius_bottom_right = 3
				sb.anti_aliasing = true
				draw_style_box(sb, bar)
				if h > 18.0:
					draw_rect(Rect2(bar.position.x + bar.size.x * 0.22, bar.position.y + 8, bar.size.x * 0.2, h - 16), Color(1, 1, 1, 0.22 * alpha))
					draw_rect(Rect2(bar.position.x, bottom - 5, bar.size.x, 5), Color(0, 0, 0, 0.14 * alpha))
			var cx := x + col_w * 0.5
			draw_pawn_static(self, Vector2(cx, bottom - h - 25), 20, color, r["icon"], alpha)
			var pct := L.pct(float(r["percent"]))
			var pfs := RaceColumnsHelper.fit(font, pct, (slot if n > 1 else 120.0) - 6.0, 25, 13)
			draw_string(font, Vector2(cx - 50, bottom - h - 53), pct, HORIZONTAL_ALIGNMENT_CENTER, 100, pfs, Color(UiTheme.INK, alpha))
			# Alt bilgiler
			var name := String(r["name"])
			var nfs := RaceColumnsHelper.fit(font, name, col_w + 26, 16, 10)
			draw_string(font, Vector2(cx - (col_w + 26) * 0.5, bottom + 22), name, HORIZONTAL_ALIGNMENT_CENTER, col_w + 26, nfs, Color(UiTheme.INK, alpha))
			if r["me"]:
				var chip := Rect2(cx - 18, bottom + 28, 36, 16)
				draw_style_box(UiSkin.flat(UiTheme.GOLD, 4), chip)
				draw_string(font, chip.position + Vector2(0, 13), L.t("SEN"), HORIZONTAL_ALIGNMENT_CENTER, chip.size.x, 12, UiTheme.TEXT_ON_GOLD)
			draw_string(font, Vector2(cx - 40, bottom + 74), str(r["seats"]), HORIZONTAL_ALIGNMENT_CENTER, 80, 30, Color(UiTheme.TEAL, alpha))
			draw_string(body, Vector2(cx - 40, bottom + 89), L.t("vekil"), HORIZONTAL_ALIGNMENT_CENTER, 80, 11, UiTheme.TEXT_MUTED)
			var rank := int(roundf(float(r["rank"]))) + 1
			var badge := Rect2(cx - 17, bottom + 96, 34, 20)
			draw_style_box(UiSkin.flat(UiTheme.RED if r["lead"] else UiTheme.TEAL, 6), badge)
			draw_string(font, badge.position + Vector2(0, 16), "%d." % rank, HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 15, Color.WHITE)
		# Baraj çizgisi en üstte.
		if threshold > 0.0:
			var ty := bottom - gh * threshold / scale_max
			draw_dashed_line(Vector2(left - 2, ty), Vector2(size.x, ty), UiTheme.RED, 2.0, 8.0)
			draw_string(font, Vector2(0, ty - 4), L.t("BARAJ"), HORIZONTAL_ALIGNMENT_LEFT, left - 4, 11, UiTheme.RED)
			draw_string(font, Vector2(0, ty + 12), L.pct(threshold, 0), HORIZONTAL_ALIGNMENT_LEFT, left - 4, 13, UiTheme.RED)

	static func draw_pawn_static(ci: CanvasItem, center: Vector2, radius: float, color: Color, icon: Texture2D, alpha: float) -> void:
		ci.draw_circle(center, radius, Color(color, alpha), true, -1.0, true)
		if icon != null:
			ci.draw_texture_rect(icon, Rect2(center - Vector2.ONE * radius * 0.62, Vector2.ONE * radius * 1.24), false, Color(1, 1, 1, alpha))

class RaceColumnsHelper:
	static func fit(font: Font, text: String, width: float, size: int, min_size: int) -> int:
		var s := size
		while s > min_size and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > width:
			s -= 1
		return s

## Meclis yayının üstünde çoğunluk çizgisi ve etiketi.
class MajorityMark extends Control:
	var diagram: ParliamentDiagram
	var majority := 0
	var total := 0

	func _draw() -> void:
		if diagram == null or total <= 0:
			return
		var off := size.y - diagram.size.y
		var origin := Vector2(diagram.size.x * 0.5, off + diagram.size.y * 0.98)
		var radius := diagram.arc_width() * 0.5
		var a := PI * (1.0 - (float(majority) - 0.5) / float(total))
		var dir := Vector2(cos(a), -sin(a))
		draw_dashed_line(origin + dir * radius * 0.4, origin + dir * radius * 1.03, UiTheme.RED, 2.0, 5.0)
		var font := UiTheme.mono()
		var tip := origin + dir * radius * 1.03
		draw_string(font, Vector2(tip.x - 70, tip.y - 6), L.t("%d ÇOĞUNLUK") % majority, HORIZONTAL_ALIGNMENT_CENTER, 140, 12, UiTheme.RED)

## Meclis dağılımı: vekil sayısına göre partiler, çoğunluğa kadar dolan çubuk;
## altta çoğunluk durumu ve en güçlü ikili.
class SeatTally extends Control:
	var rows: Array = []
	var majority := 1

	func _draw() -> void:
		if rows.is_empty():
			return
		var font := UiTheme.mono()
		var body := UiTheme.body_black()
		var order := rows.duplicate()
		order.sort_custom(func(a, b):
			if int(a["seats"]) != int(b["seats"]):
				return int(a["seats"]) > int(b["seats"])
			return float(a["percent"]) > float(b["percent"]))
		var footer := 74.0
		var rh := minf(42.0, (size.y - footer) / order.size())
		for i in order.size():
			var r: Dictionary = order[i]
			var y := i * rh
			var alpha := 0.5 if r["below"] else 1.0
			if r["me"]:
				draw_style_box(UiSkin.flat(Color(UiTheme.GOLD, 0.22), 8), Rect2(-6, y + 1, size.x + 12, rh - 2))
			RaceColumns.draw_pawn_static(self, Vector2(14, y + rh * 0.5), minf(14, rh * 0.34), r["color"], r["icon"], alpha)
			var name := String(r["name"])
			draw_string(font, Vector2(36, y + rh * 0.46), name, HORIZONTAL_ALIGNMENT_LEFT, size.x - 120, 16, Color(UiTheme.INK, alpha))
			if r["me"]:
				var nw := minf(size.x - 120, font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
				var chip := Rect2(42 + nw, y + rh * 0.46 - 13, 32, 15)
				draw_style_box(UiSkin.flat(UiTheme.GOLD, 4), chip)
				draw_string(font, chip.position + Vector2(0, 12), L.t("SEN"), HORIZONTAL_ALIGNMENT_CENTER, chip.size.x, 11, UiTheme.TEXT_ON_GOLD)
			var bar := Rect2(36, y + rh * 0.46 + 5, size.x - 110, 6)
			draw_style_box(UiSkin.flat(UiTheme.SLOT, 3), bar)
			var fill := clampf(float(r["seats"]) / maxf(1.0, majority), 0.0, 1.0)
			if fill > 0.0:
				draw_style_box(UiSkin.flat(Color(r["color"], alpha), 3), Rect2(bar.position, Vector2(maxf(6.0, bar.size.x * fill), bar.size.y)))
			draw_string(font, Vector2(size.x - 66, y + rh * 0.5 + 9), str(r["seats"]), HORIZONTAL_ALIGNMENT_RIGHT, 64, 25, Color(UiTheme.TEAL, alpha))
		# Çoğunluk durumu
		var fy := size.y - footer + 10
		draw_line(Vector2(0, fy - 4), Vector2(size.x, fy - 4), UiTheme.PANEL_LIGHT, 1.0)
		var first: Dictionary = order[0]
		if int(first["seats"]) >= majority:
			draw_string(font, Vector2(0, fy + 22), L.t("%s TEK BAŞINA ÇOĞUNLUKTA") % String(first["name"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x, 16, UiTheme.GREEN_DARK)
		else:
			draw_string(font, Vector2(0, fy + 22), L.t("TEK BAŞINA ÇOĞUNLUK YOK"), HORIZONTAL_ALIGNMENT_LEFT, size.x, 16, UiTheme.RED)
		if order.size() > 1:
			var second: Dictionary = order[1]
			var pair := int(first["seats"]) + int(second["seats"])
			var text := L.t("En güçlü ikili: %s + %s · %d vekil") % [first["name"], second["name"], pair]
			draw_string(body, Vector2(0, fy + 44), text, HORIZONTAL_ALIGNMENT_LEFT, size.x, 13, UiTheme.GREEN_DARK if pair >= majority else UiTheme.TEXT_MUTED)

## Kayan SON DAKİKA bandı: haberler sırayla sağdan girer; bant boşalınca
## güncel sıralama ya da genel bir cümle eklenir.
class TickerStrip extends Control:
	const GAP := 54.0
	const FS := 18
	var filler: Callable
	var _entries: Array = []
	var _pending: Array = []

	func _ready() -> void:
		clip_contents = true

	func push(text: String) -> void:
		if text == "" or (not _pending.is_empty() and _pending.back() == text):
			return
		_pending.append(text)
		while _pending.size() > 4:
			_pending.pop_front()

	func advance(delta: float, speed: float) -> void:
		var font := UiTheme.body_black()
		for e in _entries:
			e["x"] = float(e["x"]) - speed * delta
		while not _entries.is_empty() and float(_entries[0]["x"]) + float(_entries[0]["w"]) < -20.0:
			_entries.pop_front()
		var end := 18.0 if _entries.is_empty() else float(_entries.back()["x"]) + float(_entries.back()["w"]) + GAP
		# Yeni haber hemen, dolgu ancak bant boşalmak üzereyken girer.
		var text := ""
		if end < size.x and not _pending.is_empty():
			text = _pending.pop_front()
		elif end < size.x * 0.45 and filler.is_valid():
			text = filler.call()
		if text != "":
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FS).x + 22.0
			_entries.append({"text": text, "x": maxf(end, 18.0 if _entries.is_empty() else end), "w": w})
		queue_redraw()

	func _draw() -> void:
		var font := UiTheme.body_black()
		var cy := size.y * 0.5
		for e in _entries:
			var x := float(e["x"])
			var d := 5.0
			draw_colored_polygon(PackedVector2Array([Vector2(x, cy - d), Vector2(x + d, cy), Vector2(x, cy + d), Vector2(x - d, cy)]), UiTheme.RED)
			draw_string(font, Vector2(x + 16, cy + 7), String(e["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, FS, UiTheme.INK)

## MANŞET SATIRI: alttaki gazete manşeti kutusu. Yeni manşet aşağıdan
## kayarak gelir, eskisi yukarı çıkar; geldiği an çerçeve altın parlar.
class HeadlineStrip extends Control:
	var _cur: Dictionary = {}
	var _prev: Dictionary = {}
	var _in := 1.0
	var _flash := 0.0

	func _ready() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_headline(tag: String, head: String, sub: String, color: Color, icon: Texture2D) -> void:
		_prev = _cur
		_cur = {"tag": tag, "head": head, "sub": sub, "color": color, "icon": icon}
		_in = 0.0 if not _prev.is_empty() else 1.0
		_flash = 1.0 if not _prev.is_empty() else 0.0
		queue_redraw()

	func advance(delta: float) -> void:
		if _in < 1.0 or _flash > 0.0:
			_in = minf(1.0, _in + delta / 0.45)
			_flash = maxf(0.0, _flash - delta / 0.9)
			queue_redraw()

	func _draw() -> void:
		var rect := Rect2(Vector2.ZERO, size)
		draw_style_box(UiSkin.flat(UiTheme.PANEL_DARK, 10), rect)
		var e := 1.0 - pow(1.0 - _in, 3.0)
		if not _prev.is_empty() and _in < 1.0:
			_item(_prev, -e * size.y)
		if not _cur.is_empty():
			_item(_cur, (1.0 - e) * size.y)
		var ring := StyleBoxFlat.new()
		ring.draw_center = false
		ring.set_corner_radius_all(10)
		ring.set_border_width_all(3)
		ring.border_color = UiTheme.EDGE.lerp(UiTheme.GOLD, _flash)
		draw_style_box(ring, rect)

	func _item(item: Dictionary, dy: float) -> void:
		var font := UiTheme.mono()
		var body := UiTheme.body_black()
		var h := size.y
		var tag := String(item["tag"])
		var tag_w := maxf(132.0, font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 28.0)
		var color: Color = item["color"]
		draw_rect(Rect2(0, dy, tag_w, h), UiTheme.RED if tag != L.t("SEÇİM GECESİ") else UiTheme.TEAL)
		draw_string(font, Vector2(0, dy + h * 0.5 - 2), L.t("MANŞET"), HORIZONTAL_ALIGNMENT_CENTER, tag_w, 13, Color(1, 1, 1, 0.75))
		draw_string(font, Vector2(0, dy + h * 0.5 + 20), tag, HORIZONTAL_ALIGNMENT_CENTER, tag_w, 18, Color.WHITE)
		draw_rect(Rect2(tag_w, dy, 10, h), color)
		var px := tag_w + 10 + 22 + 26
		RaceColumns.draw_pawn_static(self, Vector2(px, dy + h * 0.5 - 2), 26, color, item["icon"], 1.0)
		var tx := px + 26 + 18
		var head := String(item["head"])
		var room := size.x - tx - 18
		draw_string(font, Vector2(tx, dy + h * 0.5 + 4), head, HORIZONTAL_ALIGNMENT_LEFT, room, RaceColumnsHelper.fit(font, head, room, 34, 18), UiTheme.INK)
		draw_string(body, Vector2(tx + 2, dy + h * 0.5 + 28), String(item["sub"]), HORIZONTAL_ALIGNMENT_LEFT, room, 16, UiTheme.TEXT_MUTED)

## BAŞKANLIK YARIŞI: üstte bütün adayları tek şeritte gösteren oy çubuğu ve
## %50 çizgisi; altında her aday için kart: piyon, oy çubuğu, oran ve
## destekleyen partilerin piyonları. Sıra değişince kartlar yer değiştirir.
class CandidateRace extends Control:
	var rows: Array = []
	var counted := 0.0
	var runoff := false
	var finished := false
	var winner := -1
	var finalists: Array = []

	func _draw() -> void:
		var font := UiTheme.mono()
		var body := UiTheme.body_black()
		if rows.is_empty():
			var c := Vector2(size.x * 0.5, 190)
			PresidentSeal.draw_seal(self, c, 92)
			draw_circle(c, 96, Color(UiTheme.PANEL, 0.55))
			draw_string(font, Vector2(0, 352), L.t("ADAY ÇIKMADI"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 34, UiTheme.RED)
			draw_string(body, Vector2(0, 386), L.t("Hiçbir parti başkan adayı göstermedi."), HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, UiTheme.TEXT_MUTED)
			draw_string(body, Vector2(0, 410), L.t("Bir sonraki turun sonunda yeniden sandık kurulur."), HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, UiTheme.TEXT_MUTED)
			return
		# Tek şerit: adaylar oy oranı kadar yer kaplar, %50 çizgisi ortada.
		var bar := Rect2(0, 30, size.x, 40)
		draw_style_box(UiSkin.flat(UiTheme.SLOT, 6), bar)
		var by_rank := rows.duplicate()
		by_rank.sort_custom(func(a, b): return float(a["rank"]) < float(b["rank"]))
		var x := bar.position.x
		for r in by_rank:
			var w := bar.size.x * clampf(float(r["share"]) / 100.0, 0.0, 1.0)
			if w > 0.5:
				draw_rect(Rect2(x, bar.position.y, w, bar.size.y), r["color"])
				draw_rect(Rect2(x, bar.position.y, w, 6), Color(1, 1, 1, 0.22))
				if w > 60.0:
					draw_string(font, Vector2(x, bar.position.y + 28), L.pct(float(r["share"]), 0), HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color.WHITE)
			x += w
		var mx := bar.position.x + bar.size.x * 0.5
		draw_line(Vector2(mx, 14), Vector2(mx, bar.end.y + 8), UiTheme.INK, 3.0)
		draw_dashed_line(Vector2(mx, 14), Vector2(mx, bar.end.y + 8), Color.WHITE, 1.5, 5.0)
		draw_string(font, Vector2(mx - 90, 10), L.t("%50 + 1 KAZANIR"), HORIZONTAL_ALIGNMENT_CENTER, 180, 14, UiTheme.RED)
		draw_string(body, Vector2(0, bar.end.y + 22), L.t("AÇILAN SANDIK %s") % L.pct(counted), HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.5 - 10, 12, UiTheme.TEXT_MUTED)
		if runoff:
			draw_string(body, Vector2(size.x * 0.5 + 10, bar.end.y + 22), L.t("İKİ ADAY · TEK TUR"), HORIZONTAL_ALIGNMENT_RIGHT, size.x * 0.5 - 10, 12, UiTheme.TEXT_MUTED)
		# Aday kartları
		var top := 104.0
		var n := rows.size()
		var rh := minf(132.0, (size.y - top) / maxf(1.0, n))
		for r in rows:
			var y := top + float(r["rank"]) * rh
			var id := int(r["id"])
			var color: Color = r["color"]
			var card := Rect2(0, y + 3, size.x, rh - 8)
			var style := UiSkin.card()
			draw_style_box(style, card)
			var won := finished and id == winner
			var into_runoff := finished and finalists.has(id)
			var out := finished and not won and not into_runoff
			if won:
				var glow := UiSkin.flat(Color(UiTheme.GOLD, 0.0), 10)
				glow.border_color = UiTheme.GOLD
				glow.set_border_width_all(4)
				draw_style_box(glow, card.grow(2))
			elif r["me"]:
				draw_rect(Rect2(card.position.x + 6, card.position.y + 8, 5, card.size.y - 16), UiTheme.GOLD)
			draw_rect(Rect2(card.position.x, card.position.y, 8, card.size.y), color)
			var alpha := 0.55 if out else 1.0
			var pr := minf(30.0, rh * 0.28)
			var pc := Vector2(26 + pr, y + rh * 0.5 - (8 if rh > 96 else 0))
			RaceColumns.draw_pawn_static(self, pc, pr, color, r["icon"], alpha)
			if won:
				PresidentSeal.draw_seal(self, pc + Vector2(pr * 0.8, -pr * 0.8), pr * 0.5)
			var tx := pc.x + pr + 16
			var name := String(r["name"])
			var nfs := RaceColumnsHelper.fit(font, name, size.x - tx - 120, 22, 13)
			var ny := y + 32
			draw_string(font, Vector2(tx, ny), name, HORIZONTAL_ALIGNMENT_LEFT, size.x - tx - 120, nfs, Color(UiTheme.INK, alpha))
			# Durum çipi
			var chip := ""
			var chip_color := UiTheme.TEAL
			if won:
				chip = L.t("BAŞKAN")
				chip_color = PresidentSeal.NAVY
			elif into_runoff:
				chip = L.t("İKİNCİ TUR")
				chip_color = PresidentSeal.RIBBON
			elif out:
				chip = L.t("KAYBETTİ") if runoff else L.t("ELENDİ")
				chip_color = UiTheme.TEXT_DIM
			elif r["lead"]:
				chip = L.t("ÖNDE")
				chip_color = UiTheme.RED
			var cx := tx + minf(size.x - tx - 120, font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, nfs).x) + 10
			if r["me"]:
				var me_chip := Rect2(cx, ny - 15, 38, 18)
				draw_style_box(UiSkin.flat(UiTheme.GOLD, 4), me_chip)
				draw_string(font, me_chip.position + Vector2(0, 14), L.t("SEN"), HORIZONTAL_ALIGNMENT_CENTER, me_chip.size.x, 12, UiTheme.TEXT_ON_GOLD)
				cx += 44
			if chip != "":
				var cw := font.get_string_size(chip, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14
				if cx + cw < size.x - 100:
					var chip_rect := Rect2(cx, ny - 15, cw, 18)
					draw_style_box(UiSkin.flat(chip_color, 4), chip_rect)
					draw_string(font, chip_rect.position + Vector2(0, 14), chip, HORIZONTAL_ALIGNMENT_CENTER, cw, 12, Color.WHITE)
			# Oy çubuğu ve %50 işareti
			var vb := Rect2(tx, ny + 10, size.x - tx - 108, 16)
			draw_style_box(UiSkin.flat(UiTheme.SLOT, 5), vb)
			var fill := vb.size.x * clampf(float(r["share"]) / 100.0, 0.0, 1.0)
			if fill > 1.0:
				draw_style_box(UiSkin.flat(Color(color, alpha), 5), Rect2(vb.position, Vector2(maxf(fill, 10.0), vb.size.y)))
				draw_rect(Rect2(vb.position.x + 4, vb.position.y + 3, maxf(fill - 8.0, 0.0), 3), Color(1, 1, 1, 0.25))
			var half := vb.position.x + vb.size.x * 0.5
			draw_line(Vector2(half, vb.position.y - 4), Vector2(half, vb.end.y + 4), UiTheme.RED, 2.0)
			var pct := L.pct(float(r["share"]))
			draw_string(font, Vector2(size.x - 100, ny + 26), pct, HORIZONTAL_ALIGNMENT_RIGHT, 90, RaceColumnsHelper.fit(font, pct, 90, 30, 16), Color(UiTheme.TEAL, alpha))
			# Destekleyenler
			if rh > 84:
				var ey := ny + 50
				var endorsers: Array = r["endorsers"]
				if endorsers.is_empty():
					draw_string(body, Vector2(tx, ey + 4), L.t("Destekleyen parti yok"), HORIZONTAL_ALIGNMENT_LEFT, size.x - tx, 12, UiTheme.TEXT_DIM)
				else:
					var label := L.t("DESTEK")
					draw_string(body, Vector2(tx, ey + 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiTheme.TEXT_MUTED)
					var ex := tx + body.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 18
					for e in endorsers:
						if ex > size.x - 20:
							break
						RaceColumns.draw_pawn_static(self, Vector2(ex, ey), 10, e["color"], e["icon"], 1.0)
						ex += 24

## MAKAM: büyük başkanlık mührü (sonuçta kazananın logosu ortasına basılır),
## altında durum ve DESTEK AĞI: her parti kendi adayıyla mı, kimi destekliyor,
## tarafsız mı.
class OfficeBoard extends Control:
	var state := "count"  # count / winner / runoff / empty
	var lead: Dictionary = {}
	var finalists: Array = []
	var web: Array = []
	var me := -1
	var counted := 0.0
	var pop := 1.0
	var blink := 0.0

	func _draw() -> void:
		var font := UiTheme.mono()
		var body := UiTheme.body_black()
		var c := Vector2(size.x * 0.5, 96)
		var r := 74.0 * pop
		var won := state == "winner" and not lead.is_empty()
		var glow := (0.55 + 0.35 * sin(blink * 2.6)) if won else 0.0
		if won:
			for i in 12:
				var a := TAU * float(i) / 12.0 + blink * 0.25
				var d := Vector2(cos(a), sin(a))
				draw_line(c + d * r * 1.05, c + d * r * 1.32, Color(PresidentSeal.GOLD, 0.5), 3.0, true)
		PresidentSeal.draw_seal(self, c, r, lead.get("color", PresidentSeal.GOLD) if won else PresidentSeal.GOLD,
			lead.get("icon", null) if won else null, glow)
		if state == "empty":
			draw_circle(c, r * 1.02, Color(UiTheme.PANEL, 0.5))
		PresidentSeal.draw_ribbon(self, Vector2(c.x, c.y + r * 0.92), 220, 28, L.t("BAŞKANLIK MAKAMI"))
		# Durum
		var y := 214.0
		match state:
			"count":
				_chip(L.t("SAYIM SÜRÜYOR"), UiTheme.TEAL, y)
				if counted > 0.0 and not lead.is_empty():
					RaceColumns.draw_pawn_static(self, Vector2(40, y + 52), 18, lead["color"], lead["icon"], 1.0)
					draw_string(body, Vector2(68, y + 42), L.t("ÖNDE"), HORIZONTAL_ALIGNMENT_LEFT, 120, 12, UiTheme.RED)
					draw_string(font, Vector2(68, y + 64), String(lead["name"]), HORIZONTAL_ALIGNMENT_LEFT, size.x - 150, RaceColumnsHelper.fit(font, String(lead["name"]), size.x - 150, 20, 12), UiTheme.INK)
					draw_string(font, Vector2(size.x - 84, y + 62), L.pct(float(lead["share"])), HORIZONTAL_ALIGNMENT_RIGHT, 80, 22, UiTheme.TEAL)
				else:
					draw_string(body, Vector2(0, y + 56), L.t("Sandıklar açılıyor"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, UiTheme.TEXT_MUTED)
			"winner":
				_chip(L.t("YENİ BAŞKAN"), PresidentSeal.NAVY, y)
				var name := String(lead["name"])
				draw_string(font, Vector2(0, y + 62), name, HORIZONTAL_ALIGNMENT_CENTER, size.x, RaceColumnsHelper.fit(font, name, size.x - 10, 28, 14), UiTheme.INK)
				draw_string(body, Vector2(0, y + 86), L.t("%s oyla seçildi") % L.pct(float(lead["share"])), HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, UiTheme.TEXT_MUTED)
			"runoff":
				_chip(L.t("İKİNCİ TURA KALDI"), PresidentSeal.RIBBON, y)
				for i in mini(2, finalists.size()):
					var f: Dictionary = finalists[i]
					var fx := size.x * (0.22 if i == 0 else 0.78)
					RaceColumns.draw_pawn_static(self, Vector2(fx, y + 54), 20, f["color"], f["icon"], 1.0)
					draw_string(font, Vector2(fx - 75, y + 92), String(f["name"]), HORIZONTAL_ALIGNMENT_CENTER, 150, RaceColumnsHelper.fit(font, String(f["name"]), 140, 15, 10), UiTheme.INK)
				draw_string(font, Vector2(0, y + 62), L.t("vs"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 22, UiTheme.RED)
			"empty":
				_chip(L.t("MAKAM BOŞ"), UiTheme.RED, y)
				draw_string(body, Vector2(0, y + 56), L.t("Aday çıkmadı"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, UiTheme.TEXT_MUTED)
		# Destek ağı
		var wy := 330.0
		draw_line(Vector2(0, wy), Vector2(size.x, wy), UiTheme.PANEL_LIGHT, 2.0)
		draw_string(font, Vector2(0, wy + 26), L.t("DESTEK AĞI"), HORIZONTAL_ALIGNMENT_LEFT, size.x, 17, UiTheme.TEAL)
		if web.is_empty():
			return
		var top := wy + 40
		var rh := minf(38.0, (size.y - top) / web.size())
		for i in web.size():
			var e: Dictionary = web[i]
			var ry := top + i * rh + rh * 0.5
			if int(e["id"]) == me:
				draw_style_box(UiSkin.flat(Color(UiTheme.GOLD, 0.22), 6), Rect2(-6, ry - rh * 0.5 + 1, size.x + 12, rh - 2))
			var pr := minf(12.0, rh * 0.32)
			RaceColumns.draw_pawn_static(self, Vector2(pr + 2, ry), pr, e["color"], e["icon"], 1.0)
			var name := String(e["name"])
			draw_string(font, Vector2(pr * 2 + 10, ry + 5), name, HORIZONTAL_ALIGNMENT_LEFT, 118, RaceColumnsHelper.fit(font, name, 118, 14, 9), UiTheme.INK)
			var ax := 158.0
			match String(e["mode"]):
				"own":
					_tag(Rect2(ax, ry - 10, size.x - ax, 20), L.t("KENDİ ADAYI"), PresidentSeal.NAVY, Color.WHITE)
				"endorse":
					var col: Color = e["color"]
					draw_line(Vector2(ax, ry), Vector2(ax + 30, ry), col, 3.0, true)
					draw_colored_polygon(PackedVector2Array([Vector2(ax + 38, ry), Vector2(ax + 28, ry - 6), Vector2(ax + 28, ry + 6)]), col)
					RaceColumns.draw_pawn_static(self, Vector2(ax + 52, ry), pr, e["target_color"], e["target_icon"], 1.0)
					var target := String(e["target_name"])
					draw_string(font, Vector2(ax + 52 + pr + 6, ry + 5), target, HORIZONTAL_ALIGNMENT_LEFT, size.x - ax - 70, RaceColumnsHelper.fit(font, target, size.x - ax - 70, 13, 9), UiTheme.INK)
				_:
					_tag(Rect2(ax, ry - 10, size.x - ax, 20), L.t("TARAFSIZ"), UiTheme.SLOT, UiTheme.TEXT_MUTED)

	func _chip(text: String, color: Color, y: float) -> void:
		var font := UiTheme.mono()
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 24
		var rect := Rect2(size.x * 0.5 - w * 0.5, y, w, 24)
		draw_style_box(UiSkin.flat(color, 6), rect)
		draw_string(font, rect.position + Vector2(0, 18), text, HORIZONTAL_ALIGNMENT_CENTER, w, 15, Color.WHITE)

	func _tag(rect: Rect2, text: String, bg: Color, fg: Color) -> void:
		var font := UiTheme.mono()
		draw_style_box(UiSkin.flat(bg, 5), rect)
		draw_string(font, rect.position + Vector2(0, 15), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 12, fg)

## Alttaki küçük ekran önizlemesi: yayındaki ekranın canlı özeti. Tıklanınca
## o ekrana geçilir; yayındaki ekranda bir sonraki zorunlu geçişe kalan süre
## altın çizgiyle dolar.
class MiniScreen extends Control:
	signal pressed(index: int)
	var kind := "parl"
	var index := 0
	var source: Node
	var _hover := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		mouse_entered.connect(func(): _hover = true; queue_redraw())
		mouse_exited.connect(func(): _hover = false; queue_redraw())

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			AudioManager.play("ui_click")
			pressed.emit(index)
			accept_event()

	func _draw() -> void:
		if source == null:
			return
		var st: Dictionary = source.mini_state(index)
		var active := bool(st["active"])
		var font := UiTheme.mono()
		var frame := Rect2(Vector2.ZERO, size)
		if active:
			draw_style_box(UiSkin.flat(UiTheme.GOLD, 11), frame.grow(3))
		elif _hover:
			draw_style_box(UiSkin.flat(UiTheme.TEAL, 11), frame.grow(2))
		draw_style_box(UiSkin.flat(Color("2B2620"), 9), frame)
		var screen := Rect2(6, 6, size.x - 12, size.y - 26)
		draw_style_box(UiSkin.flat(UiTheme.PANEL if active else UiTheme.PANEL_LIGHT, 4), screen)
		var rows: Array = st["rows"]
		if kind == "parl":
			# Yarım daire meclis + sağda oy sütunları
			var c := Vector2(screen.position.x + 40, screen.end.y - 4)
			var total := maxf(1.0, float(st.get("total", 1)))
			var a := PI
			for r in rows:
				var span := PI * float(r["seats"]) / total
				if span > 0.001:
					draw_arc(c, 24, a, a + span, 16, r["color"], 10.0)
				a += span
			if a < TAU:
				draw_arc(c, 24, a, TAU, 16, UiTheme.SLOT, 10.0)
			var n := maxi(1, rows.size())
			var bx := screen.position.x + 80
			var bw := minf(14.0, (screen.end.x - bx - 6) / n - 3)
			for i in rows.size():
				var r: Dictionary = rows[i]
				var h := (screen.size.y - 10) * clampf(float(r["percent"]) / 50.0, 0.0, 1.0)
				draw_rect(Rect2(bx + i * (bw + 3), screen.end.y - 4 - h, bw, h), r["color"])
		else:
			var c := Vector2(screen.position.x + 24, screen.position.y + screen.size.y * 0.5)
			PresidentSeal.draw_seal(self, c, 17, st.get("accent", PresidentSeal.GOLD), st.get("icon", null))
			var bar := Rect2(screen.position.x + 50, c.y - 7, screen.end.x - screen.position.x - 58, 14)
			draw_rect(bar, UiTheme.SLOT)
			var x := bar.position.x
			for r in rows:
				var w := bar.size.x * clampf(float(r["share"]) / 100.0, 0.0, 1.0)
				draw_rect(Rect2(x, bar.position.y, w, bar.size.y), r["color"])
				x += w
			draw_line(Vector2(bar.position.x + bar.size.x * 0.5, bar.position.y - 4), Vector2(bar.position.x + bar.size.x * 0.5, bar.end.y + 4), UiTheme.RED, 2.0)
		# Alt şerit: ad, yayında işareti, geçiş sayacı
		var label := L.t("MİLLETVEKİLİ") if kind == "parl" else L.t("BAŞKANLIK")
		draw_string(font, Vector2(9, size.y - 5), label, HORIZONTAL_ALIGNMENT_LEFT, size.x - 70, 12, Color.WHITE)
		if active:
			var blink := 0.35 + 0.65 * absf(cos(Time.get_ticks_msec() * 0.003))
			draw_circle(Vector2(size.x - 62, size.y - 9), 4, Color(UiTheme.RED, blink))
			draw_string(font, Vector2(size.x - 55, size.y - 5), L.t("YAYINDA"), HORIZONTAL_ALIGNMENT_LEFT, 52, 10, UiTheme.GOLD)
			draw_rect(Rect2(6, size.y - 2, (size.x - 12) * float(st["progress"]), 2), UiTheme.GOLD)
