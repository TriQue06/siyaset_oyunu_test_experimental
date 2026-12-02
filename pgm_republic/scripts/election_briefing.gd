class_name ElectionBriefing
extends Control
## SEÇİM ÖNCESİ GÜNDEM (0.0.359): seçim gecesine geçmeden, dönemin büyük
## olayları (seçim yasağı, iç karışıklık, kaset, vekil transferi...) TEK
## ekranda gazete olarak sunulur. Ekran olay türü sayısı kadar bölmeye ayrılır;
## aynı türden birden çok olay aynı bölmede üst üste gazeteler olur.
## Kendiliğinden kapanır (SHOW_SECONDS); tıklamak ya da Boşluk erken geçer.

signal finished

## Bölmeler (gösterim sırası). Her olay türü: manşet, durum etiketi, renk, kart görseli.
const KINDS := ["parti_engeli", "kaset", "isyan", "parti_ici_karisiklik", "steal"]
const SHOW_SECONDS := 6.0
const PAPER := Color("F1EAD8")
const INK := Color("1C1A2E")
const INK_SOFT := Color(0.11, 0.10, 0.18, 0.78)
const LINE := Color(0.11, 0.10, 0.18, 0.18)
## Gazetenin kendi boyu; bölmeye sığacak kadar ölçeklenir.
const PAPER_SIZE := Vector2(440, 250)
## Aynı bölmedeki üst üste gazetelerin kayması.
const STACK_STEP := Vector2(16, 14)

var _items: Dictionary = {}   # tür -> [{"party", "text"}]
var _done := false
var _timer: SceneTreeTimer

## Dönemin olayları (bu istemcinin logundan + seçime giremeyen partiler).
## Önceki seçimden bu yana; ilk seçimde oyunun başından.
static func collect() -> Dictionary:
	var items := {}
	for pid in CardManager.barred_last_election.keys():
		_add(items, "parti_engeli", int(pid), L.t("%s bu seçimde sandıkta yok.") % String(PartyManager.data_of(int(pid)).get("name", "?")))
	var log: Array = CardManager.event_log
	for i in range(log.size() - 1, -1, -1):
		var entry: Dictionary = log[i]
		var kind := String(entry.get("kind", ""))
		if kind == "election" and int(entry.get("round", 0)) < CardManager.last_election_round:
			break
		if kind in [CardPresets.STEAL_WEAK_CARD_TYPE, CardPresets.STEAL_STRONG_CARD_TYPE]:
			kind = "steal"
		if kind in KINDS and kind != "parti_engeli":
			_add(items, kind, int(entry.get("peer_id", -1)), String(entry.get("text", "")))
	# Eski olay altta, yeni olay üstte görünsün.
	for kind in items.keys():
		(items[kind] as Array).reverse()
	return items

static func _add(items: Dictionary, kind: String, party: int, text: String) -> void:
	if not items.has(kind):
		items[kind] = []
	(items[kind] as Array).append({"party": party, "text": text})

static func _style(kind: String) -> Dictionary:
	match kind:
		"parti_engeli":
			return {"headline": L.t("SEÇİME GİREMEYECEK!"), "status": L.t("SEÇİM YASAĞI"), "accent": UiTheme.RED_DARK,
				"card": CardPresets.PARTY_BARRIER}
		"kaset":
			return {"headline": L.t("SİYASETİ SARSAN KASET!"), "status": L.t("İTİBAR SUİKASTI"), "accent": UiTheme.RED,
				"card": CardPresets.REPUTATION_CARD_TYPE}
		"isyan":
			return {"headline": L.t("PARTİDE ÇATLAK BÜYÜYOR!"), "status": L.t("İÇ KARIŞIKLIK"), "accent": UiTheme.PURPLE,
				"card": CardPresets.REBELLION_CARD_TYPE}
		"parti_ici_karisiklik":
			return {"headline": L.t("PARTİ İÇİNDE KAVGA!"), "status": L.t("İÇ KARIŞIKLIK"), "accent": UiTheme.PURPLE,
				"card": CardPresets.SELF_TURMOIL_CARD_TYPE}
		_:
			return {"headline": L.t("MECLİSTE DENGELER DEĞİŞTİ!"), "status": L.t("VEKİL TRANSFERİ"), "accent": UiTheme.GOLD_DIM,
				"card": CardPresets.STEAL_STRONG_CARD_TYPE}

func present(items: Dictionary) -> void:
	_items = items
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 140
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.08, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var view := get_viewport_rect().size
	var title := UiTheme.mono_label(L.t("SEÇİM ÖNCESİ GÜNDEM"), 30, UiTheme.GOLD, true)
	title.position = Vector2(0, view.y * 0.04)
	title.size = Vector2(view.x, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	var hint := UiTheme.mono_label(L.t("Seçim gecesine geçiliyor · Tıkla ya da Boşluk: geç"), 14, UiTheme.TEXT_MUTED.lightened(0.4), false)
	hint.position = Vector2(0, view.y - 40)
	hint.size = Vector2(view.x, 24)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(hint)
	# Bölmeler: tür sayısına göre ızgara (1 · 2 · 3 · 2x2 · 3+2 ...).
	var kinds: Array = KINDS.filter(func(k): return items.has(k))
	var count := kinds.size()
	var columns := count if count <= 3 else int(ceil(count / 2.0))
	var rows := int(ceil(float(count) / float(columns)))
	var area := Rect2(view.x * 0.04, view.y * 0.12, view.x * 0.92, view.y * 0.78)
	var cell := Vector2(area.size.x / columns, area.size.y / rows)
	var delay := 0.0
	for n in count:
		var kind := String(kinds[n])
		var row := n / columns
		var in_row := mini(columns, count - row * columns)
		var col := n % columns
		# Son satır eksikse ortalanır.
		var x0 := area.position.x + (area.size.x - in_row * cell.x) * 0.5
		var cell_rect := Rect2(Vector2(x0 + col * cell.x, area.position.y + row * cell.y), cell)
		var list: Array = items[kind]
		var stack := mini(list.size(), 4)
		var room := cell_rect.size - Vector2(24, 24) - STACK_STEP * float(stack - 1)
		var scale_k := minf(room.x / PAPER_SIZE.x, room.y / PAPER_SIZE.y)
		scale_k = clampf(scale_k, 0.35, 1.25)
		var paper_size := PAPER_SIZE * scale_k
		var total := paper_size + STACK_STEP * float(stack - 1)
		var origin := cell_rect.position + (cell_rect.size - total) * 0.5
		var style := _style(kind)
		for k in stack:
			var item: Dictionary = list[list.size() - stack + k]
			var paper := _paper(style, item)
			paper.scale = Vector2.ONE * scale_k
			paper.pivot_offset = PAPER_SIZE * 0.5
			paper.position = origin + STACK_STEP * float(k)
			paper.rotation = deg_to_rad((-2.5 if (n + k) % 2 == 0 else 2.0))
			add_child(paper)
			_drop_in(paper, delay)
			delay += 0.12
		if list.size() > stack:
			var more := UiTheme.mono_label(L.t("+%d olay daha") % (list.size() - stack), 14, UiTheme.GOLD, true)
			more.position = origin + total + Vector2(-140, 4)
			more.size = Vector2(140, 20)
			more.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			add_child(more)
	AudioManager.play("paper_slap")
	_timer = get_tree().create_timer(SHOW_SECONDS + delay)
	_timer.timeout.connect(_finish)

func _drop_in(paper: Control, delay: float) -> void:
	var end_pos := paper.position
	var end_scale := paper.scale
	paper.modulate.a = 0.0
	paper.scale = end_scale * 1.25
	paper.position = end_pos + Vector2(0, -30)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(paper, "modulate:a", 1.0, 0.18).set_delay(delay)
	tw.tween_property(paper, "scale", end_scale, 0.24).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(paper, "position", end_pos, 0.24).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

## Küçük gazete: künye, renk şeridi, kart görseli, parti satırı, manşet, metin.
func _paper(style: Dictionary, item: Dictionary) -> Control:
	var accent: Color = style["accent"]
	var sheet := Control.new()
	sheet.size = PAPER_SIZE
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(_rect(Vector2(6, 8), PAPER_SIZE, Color(0, 0, 0, 0.4)))
	sheet.add_child(_rect(Vector2.ZERO, PAPER_SIZE, INK))
	sheet.add_child(_rect(Vector2(2, 2), PAPER_SIZE - Vector2(4, 4), PAPER))
	var mast := _label(L.t("SİYASET GÜNDEMİ"), 16, INK, true)
	mast.position = Vector2(14, 7)
	sheet.add_child(mast)
	var issue := _label(GameRules.period_label(CardManager.round_number), 10, INK_SOFT, false)
	issue.position = Vector2(PAPER_SIZE.x - 214, 11)
	issue.size = Vector2(200, 14)
	issue.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sheet.add_child(issue)
	sheet.add_child(_rect(Vector2(10, 30), Vector2(PAPER_SIZE.x - 20, 2), INK))
	sheet.add_child(_rect(Vector2(10, 34), Vector2(PAPER_SIZE.x - 20, 3), accent))
	var art_rect := Rect2(14, 46, 128, 188)
	sheet.add_child(_rect(art_rect.position - Vector2(2, 2), art_rect.size + Vector2(4, 4), INK))
	var art := TextureRect.new()
	art.texture = CardPresets.get_card_texture(String(style["card"]))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.position = art_rect.position
	art.size = art_rect.size
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(art)
	var col_x := 156.0
	var col_w := PAPER_SIZE.x - col_x - 14.0
	var y := 46.0
	var party := int(item.get("party", -1))
	if PartyManager.parties.has(party):
		var badge := PartyBadge.build(PartyManager.data_of(party), Vector2(26, 26), 22)
		badge.position = Vector2(col_x, y)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sheet.add_child(badge)
		var name_label := _label(String(PartyManager.data_of(party).get("name", "")), 14, INK, true)
		name_label.position = Vector2(col_x + 32, y + 3)
		name_label.size = Vector2(col_w - 32, 20)
		name_label.clip_text = true
		sheet.add_child(name_label)
		y += 32.0
	var headline := _label(String(style["headline"]), 24, INK, true)
	headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	headline.add_theme_constant_override("line_spacing", -4)
	headline.position = Vector2(col_x, y)
	headline.size = Vector2(col_w, 80)
	sheet.add_child(headline)
	y += 84.0
	var text := Label.new()
	text.text = String(item.get("text", ""))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.max_lines_visible = 3
	text.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	text.add_theme_font_size_override("font_size", 12)
	text.add_theme_color_override("font_color", INK_SOFT)
	text.position = Vector2(col_x, y)
	text.size = Vector2(col_w, 50)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(text)
	var chip := PanelContainer.new()
	UiSkin.apply_style(chip, "panel", UiSkin.flat(accent, UiTheme.RADIUS_S))
	chip.add_child(_label(String(style["status"]), 11, Color.WHITE if accent.get_luminance() < 0.6 else INK, true))
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(chip)
	chip.reset_size()
	var chip_size := chip.get_combined_minimum_size()
	chip.position = Vector2(PAPER_SIZE.x - 14.0 - chip_size.x, PAPER_SIZE.y - 14.0 - chip_size.y)
	for i in 2:
		sheet.add_child(_rect(Vector2(col_x, PAPER_SIZE.y - 30.0 + i * 8.0), Vector2(col_w * (0.45 - 0.15 * i), 3), LINE))
	return sheet

func _label(text: String, size: int, color: Color, mono: bool) -> Label:
	var label := Label.new()
	label.text = text
	if mono:
		label.add_theme_font_override("font", UiTheme.mono(true))
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _rect(pos: Vector2, rect_size: Vector2, color: Color) -> Control:
	var rect := ColorRect.new()
	rect.position = pos
	rect.size = rect_size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_finish()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		_finish()

func _finish() -> void:
	if _done:
		return
	_done = true
	finished.emit()
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(queue_free)
