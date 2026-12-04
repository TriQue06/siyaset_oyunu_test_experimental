extends Control
## SEÇİM GECESİ (0.0.340, "Masa Yayını" konsepti, konseptler/secim_gecesi_konseptleri_v5.html):
## ahşap üst bant; solda oyundaki milletvekili haritası (il renkleri + vekil
## pulları) ve en büyük üç il; ortada partilerin sütun yarışı; sağda meclis.
## Altta kayan SON DAKİKA bandı; liderlik değişince, baraj aşılınca ya da
## kaybedilince ekranı kesen şerit çıkar. Sayım yalnız gösterimdir; gazete ve
## sonraki oyun aşaması kesin host sonucunu kullanır.

const DURATION := GameRules.ELECTION_NIGHT_SECONDS
const HOLD_AFTER := GameRules.ELECTION_NIGHT_HOLD
const REFRESH_INTERVAL := 0.1
## Harita (il renkleri + vekil pulları) biraz daha seyrek yenilenir.
const MAP_REFRESH_INTERVAL := 0.2
const BREAK_SECONDS := 2.4
const TICKER_SPEED := 120.0
const RANK_HYSTERESIS := 0.1
const UNCOUNTED := UiTheme.PANEL_LIGHT
const CANVAS := Vector2(1440, 810)
const WOOD_DEEP := Color("5D3C1D")

const FLAVOR := [
	"Yurt genelinde sandıklar tek tek açılıyor",
	"Parti genel merkezlerinde heyecanlı bekleyiş sürüyor",
	"Sonuçlar kesin değildir, sayım devam ediyor",
	"Liderlerin seçim gecesi açıklaması bekleniyor",
	"Meclis aritmetiği son sandıklarla netleşecek",
	"Baraj çevresindeki partiler için gerilim sürüyor",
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
var _breaking: BreakingBanner
var _stamp: PanelContainer

func _ready() -> void:
	AudioManager.play_music("election")
	_sim.setup(CardManager.last_province_results, CardManager.last_vote_shares, CardManager.last_seats,
		CardManager.passed_threshold, MultiplayerManager.election_threshold, _seed(), DURATION)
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
	_build_ui()
	_event_fx = EventFx.new()
	add_child(_event_fx)
	get_viewport().size_changed.connect(_layout)
	_layout()
	await get_tree().process_frame
	_layout()
	_laid_out = true
	_ticker.push(L.t("Yurt genelinde sandıklar açılmaya başladı, sonuçlar kesin değildir"))
	_refresh()
	_refresh_map()

## Her istemcide aynı gece oynansın diye tohum sonuçtan türetilir.
func _seed() -> int:
	var keys: Array = CardManager.last_seats.keys()
	keys.sort()
	var text := str(CardManager.last_election_round)
	for peer_id in keys:
		text += "|%s:%d" % [str(peer_id), int(CardManager.last_seats[peer_id])]
	return hash(text)

func _process(delta: float) -> void:
	if not _laid_out:
		return
	if not _finished:
		_t = minf(_t + delta, DURATION)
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
			_leave()

## Sayım saati 0..18 (oyundaki sayım dalgalarının anahtar zamanları bu ölçekte).
func _count_clock() -> float:
	return clampf(_t / (DURATION * ElectionNightSim.SETTLE), 0.0, 1.0) * 18.0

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

	var national: Dictionary = _sample["national"]
	var ranked: Array = _party_order.duplicate() if _targets.is_empty() else _targets.keys()
	if counted > 0.0:
		# Önceki sıradan başla. İki komşu ancak fark eşiğini aşınca yer değiştirir.
		var margin := 0.0 if _t >= DURATION else RANK_HYSTERESIS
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
	_refresh_parliament()
	_refresh_cities()
	_detect_events(wave)
	if _t >= DURATION and not _finished:
		_finish()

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
	entries.append({"seats": maxi(0, _sim.total_seats - assigned), "color": UNCOUNTED})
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
	if _map == null or _sample.is_empty():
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
			colors[id] = UNCOUNTED
		else:
			colors[id] = _party_color(order[0]).lerp(Color.WHITE, 0.18).lerp(UNCOUNTED, (1.0 - c) * 0.6)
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
	_progress.blink = _blink
	_progress.queue_redraw()
	_ticker.advance(delta, TICKER_SPEED)

	# Şerit: kuyruktan sırayla, her biri BREAK_SECONDS kalır.
	if _break_left > 0.0:
		_break_left -= delta
	elif not _break_queue.is_empty():
		var item: Dictionary = _break_queue.pop_front()
		_breaking.head = String(item["head"])
		_breaking.sub = String(item["sub"])
		_breaking.color = _party_color(item["party"])
		_breaking.icon = _party_icon(item["party"])
		_breaking.queue_redraw()
		_break_left = BREAK_SECONDS
	var target_x := 0.0 if _break_left > 0.0 else -CANVAS.x - 40.0
	_breaking.position.x = lerpf(_breaking.position.x, target_x, 1.0 - exp(-11.0 * delta))
	_breaking.visible = _breaking.position.x > -CANVAS.x - 30.0

func _push_break(party, head: String, sub: String) -> void:
	_break_queue.append({"party": party, "head": head, "sub": sub})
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
	_t = DURATION
	_break_queue.clear()
	_break_left = 0.0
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
	_live.text = L.t("SONUÇ")
	_set_status(L.t("SONUÇ"))
	# KESİN OLMAYAN SONUÇLAR damgası basılır.
	_stamp.show()
	_stamp.scale = Vector2.ONE * 2.2
	_stamp.modulate.a = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_property(_stamp, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_stamp, "modulate:a", 1.0, 0.18)

## Kayan bant boşalınca: güncel sıralama ya da genel bir haber cümlesi.
func _ticker_filler() -> String:
	_ticker_round += 1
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
	_canvas.add_child(panel)
	var head := _label(title, 21, UiTheme.TEAL)
	head.position = rect.position + Vector2(20, 13)
	_canvas.add_child(head)
	var small := _label(note, 13, UiTheme.TEXT_MUTED, UiTheme.body_black())
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	small.position = rect.position + Vector2(rect.size.x * 0.4, 18)
	small.size = Vector2(rect.size.x * 0.6 - 22, 20)
	_canvas.add_child(small)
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
	var sub := _label("%s · %s" % [GameRules.election_label(CardManager.last_election_round).to_upper(),
		L.t("ERKEN SEÇİM") if CardManager.last_election_was_early else L.t("GENEL SEÇİM")], 13, UiTheme.WOOD_TEXT_MUTED, UiTheme.body_black())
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

	# --- Sol: milletvekili haritası ve en büyük üç il ---
	_board(Rect2(20, 92, 540, 356), L.t("Milletvekili haritası"), L.t("il başına vekil"))
	_sea = TableSurface.sea()
	_sea.position = Vector2(34, 132)
	_sea.size = Vector2(512, 302)
	_canvas.add_child(_sea)
	_map = (load("res://scenes/Map.tscn") as PackedScene).instantiate()
	_map.draw_sea = false
	_canvas.add_child(_map)
	_seat_markers = _map.get_node("SeatMarkers")
	_seat_markers.show()
	var native := GameMap.map_size()
	if native.x > 0.0 and native.y > 0.0:
		var fit := minf((_sea.size.x - 24.0) / native.x, (_sea.size.y - 24.0) / native.y)
		_map.scale = Vector2.ONE * fit
		_map.position = _sea.position + (_sea.size - native * fit) * 0.5

	_board(Rect2(20, 464, 540, 270), L.t("En büyük üç il"), L.t("vekil sayısına göre"))
	for i in 3:
		var card := CityCard.new()
		card.position = Vector2(36 + i * 172, 502)
		card.size = Vector2(164, 218)
		_canvas.add_child(card)
		_cities.append(card)

	# --- Orta: sütun yarışı ---
	_board(Rect2(578, 92, 476, 642), L.t("Sandık yarışı"), L.t("ülke geneli oy oranı"))
	_race = RaceColumns.new()
	_race.position = Vector2(594, 132)
	_race.size = Vector2(444, 590)
	_race.threshold = MultiplayerManager.election_threshold
	var top_share := 0.0
	for peer_id in CardManager.last_vote_shares.keys():
		top_share = maxf(top_share, float(CardManager.last_vote_shares[peer_id]))
	# Ölçek oyun boyunca sabit: kesin sonucun en yükseğinin biraz üstü.
	_race.scale_max = maxf(35.0, ceilf(top_share * 1.18 / 5.0) * 5.0)
	_canvas.add_child(_race)

	# --- Sağ: meclis ---
	_board(Rect2(1072, 92, 348, 642), L.t("Meclis"), L.t("çoğunluk %d") % _majority())
	_parliament = ParliamentDiagram.new()
	_parliament.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_parliament.position = Vector2(1090, 168)
	_parliament.size = Vector2(312, 160)
	_canvas.add_child(_parliament)
	_majority_mark = MajorityMark.new()
	_majority_mark.diagram = _parliament
	_majority_mark.majority = _majority()
	_majority_mark.total = _sim.total_seats
	_majority_mark.position = _parliament.position - Vector2(0, 26)
	_majority_mark.size = _parliament.size + Vector2(0, 26)
	_canvas.add_child(_majority_mark)
	_tally = SeatTally.new()
	_tally.position = Vector2(1090, 346)
	_tally.size = Vector2(312, 372)
	_canvas.add_child(_tally)

	# --- Alt: SON DAKİKA bandı ---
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

	# --- Ekranı kesen şerit ve sonuç damgası ---
	_breaking = BreakingBanner.new()
	_breaking.tag = L.t("SON DAKİKA")
	_breaking.position = Vector2(-CANVAS.x - 40.0, 300)
	_breaking.size = Vector2(CANVAS.x, 118)
	_breaking.visible = false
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

## Sonuç gazetesi seçim ekranında oynar; bitince (ya da animasyonlar
## kapalıysa hemen) oyun ekranına dönülür.
func _start_paper() -> void:
	_paper_started = true
	if not CardManager.presidential_result.is_empty():
		var shares: Array = []
		for pid in CardManager.presidential_result:
			shares.append("%s %%%s" % [_party_name(pid), L.dec(CardManager.presidential_result[pid], 1)])
		_ticker.push(L.t("Başkanlık ikinci turu") + " · " + " / ".join(shares) if not CardManager.finalists.is_empty() else L.t("Başkan seçildi") + " · " + _party_name(CardManager.president))
	var winner := -1
	for peer_id in CardManager.last_seats.keys():
		if winner == -1 or int(CardManager.last_seats[peer_id]) > int(CardManager.last_seats[winner]):
			winner = int(peer_id)
	if winner == -1:
		_leave()
		return
	var seats := int(CardManager.last_seats.get(winner, 0))
	var majority := seats * 2 > _sim.total_seats
	var shown := _event_fx.present("el|%d" % CardManager.last_election_round, {
		"headline": L.t("SANDIKTAN TEK PARTİ ÇOĞUNLUĞU!") if majority else L.t("SANDIKTAN KOALİSYON MECLİSİ ÇIKTI!"),
		"subtitle": L.t("%s seçimi: %s %d vekille birinci (oy oranı %s).") % [
			GameRules.election_label(CardManager.last_election_round), _party_name(winner), seats,
			L.pct(float(CardManager.last_vote_shares.get(winner, 0.0)))],
		"party": winner, "accent": UiTheme.GOLD, "stamp": L.t("BİRİNCİ PARTİ"), "sound": "law_passed",
		"status": L.t("%d VEKİL") % seats})
	if not shown:
		_leave()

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
		draw_string(body, Vector2(48, 41), L.t("%d vekil") % seats, HORIZONTAL_ALIGNMENT_LEFT, size.x - 54, 11, UiTheme.TEXT_MUTED)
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
		ci.draw_circle(center + Vector2(0, radius * 0.14), radius, color.darkened(0.35))
		ci.draw_circle(center, radius, color)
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
		ci.draw_circle(center + Vector2(0, radius * 0.14), radius, Color(color.darkened(0.35), alpha))
		ci.draw_circle(center, radius, Color(color, alpha))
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

## Ekranı boydan boya kesen SON DAKİKA şeridi (liderlik, baraj, çoğunluk).
class BreakingBanner extends Control:
	var tag := ""
	var head := ""
	var sub := ""
	var color := UiTheme.RED
	var icon: Texture2D

	func _draw() -> void:
		var font := UiTheme.mono()
		var body := UiTheme.body_black()
		var h := size.y
		draw_rect(Rect2(0, h, size.x, 8), Color(0, 0, 0, 0.25))
		var tag_w := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x + 56.0
		draw_rect(Rect2(0, 0, tag_w, h), UiTheme.RED)
		draw_string(font, Vector2(28, h * 0.5 + 11), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color.WHITE)
		draw_rect(Rect2(tag_w, 0, size.x - tag_w, h), UiTheme.PANEL_DARK)
		draw_rect(Rect2(tag_w, 0, 16, h), color)
		var px := tag_w + 16 + 30 + 34
		RaceColumns.draw_pawn_static(self, Vector2(px, h * 0.5 - 2), 34, color, icon, 1.0)
		var tx := px + 34 + 24
		var hfs := RaceColumnsHelper.fit(font, head, size.x - tx - 30, 48, 26)
		draw_string(font, Vector2(tx, h * 0.5 + 8), head, HORIZONTAL_ALIGNMENT_LEFT, size.x - tx - 30, hfs, UiTheme.INK)
		draw_string(body, Vector2(tx + 2, h * 0.5 + 38), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - tx - 30, 19, UiTheme.TEXT_MUTED)
