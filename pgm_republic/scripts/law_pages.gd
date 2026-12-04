class_name LawPages
extends VBoxContainer
## YASA SAYFALARI (0.0.366, konsept B "karolar ve özet sütunu"): meclis
## penceresinde grup yasası, vergi yasası ve anayasa değişikliği AYNI
## iskeletle çizilir: solda dokunması kolay seçim karoları, sağda her üç
## yasada aynı yerde duran ÖZET sütunu (ne değişir, gereken oy, bedel) ve
## tek MECLİSE SUN düğmesi. Seçim yapılmadan düğme sönük; sıra başkasındayken
## sayfa yine gezilir, düğme nedenini yazar.

signal submitted
signal toast_requested(text: String)

const SIDE_WIDTH := 196.0
## Sayfa renkleri meclis listesindeki satır renkleriyle aynı.
const PAGE_COLORS := [Color("7647CC"), Color("1F8A4C"), Color("B58312")]
const TILE_HEIGHT := 48.0

## Ortak engel nedeni (ParliamentFlow._reason_for): "group" / "tax" / "constitution".
var reason_for: Callable = func(_id: String) -> String: return ""
var page := 0
var _group := ""
var _tax := -1
var _draft := {}
var _main: VBoxContainer
var _side: VBoxContainer

func _ready() -> void:
	add_theme_constant_override("separation", 8)
	size_flags_vertical = Control.SIZE_EXPAND_FILL

## Sayfa açılır; seçimler sıfırlanır (anayasa taslağı yürürlükteki kurallardan başlar).
func open(index: int) -> void:
	page = clampi(index, 0, 2)
	_group = ""
	_tax = -1
	_reset_draft()
	rebuild()

func _reset_draft() -> void:
	_draft = {"threshold": MultiplayerManager.election_threshold, "interval": MultiplayerManager.election_interval,
		"presidential": int(MultiplayerManager.world_settings.get("presidential", 0)),
		"seat_method": MultiplayerManager.seat_method,
		"province_seats": int(MultiplayerManager.world_settings["province_seats"]),
		"national_seats": int(MultiplayerManager.world_settings["national_seats"])}

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if _draft.is_empty():
		_reset_draft()
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 12)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 8)
	_main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(_main)
	var side_panel := PanelContainer.new()
	side_panel.custom_minimum_size = Vector2(SIDE_WIDTH, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = UiTheme.PANEL
	style.set_corner_radius_all(12)
	style.border_width_bottom = 3
	style.border_color = UiTheme.SLOT.darkened(0.08)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 10
	style.content_margin_bottom = 12
	side_panel.add_theme_stylebox_override("panel", style)
	split.add_child(side_panel)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 6)
	side_panel.add_child(_side)
	_side.add_child(_label(L.t("ÖZET"), 15, UiTheme.HEAD, true))
	match page:
		0:
			_build_group()
		1:
			_build_tax()
		2:
			_build_constitution()

# --- Ortak parçalar -------------------------------------------------------------------

func _label(text: String, size: int, color: Color, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if bold:
		label.add_theme_font_override("font", UiTheme.mono(true))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _note(text: String, color: Color = UiTheme.TEXT_MUTED) -> Label:
	var label := _label(text, 12, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

## Özet satırı: solda ad, sağda değer.
func _kv(key: String, value: String, color: Color = UiTheme.TEXT) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var k := _label(key, 13, UiTheme.TEXT_MUTED2, true)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k.clip_text = true
	row.add_child(k)
	var v := _label(value, 13, color, true)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	_side.add_child(row)

## Özetin dibi: gereken oy, varsa engel nedeni ve MECLİSE SUN.
func _footer(needed: String, reason: String, action: Callable) -> void:
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(filler)
	_side.add_child(UiTheme.rule(UiTheme.EDGE))
	_kv(L.t("Gereken"), needed)
	if reason != "":
		_side.add_child(_note(reason, UiTheme.RED_DARK))
	var button := Button.new()
	button.text = L.t("MECLİSE SUN")
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 46)
	button.add_theme_font_override("font", UiTheme.mono(true))
	button.add_theme_font_size_override("font_size", 15)
	var color: Color = PAGE_COLORS[page]
	UiSkin.skin_color_button(button, color if reason == "" else UiTheme.PANEL_LIGHT)
	if reason != "":
		for prop in ["font_color", "font_hover_color", "font_pressed_color"]:
			button.add_theme_color_override(prop, UiTheme.TEXT_DIM)
	button.set_meta("law_submit", true)
	button.pressed.connect(func():
		if reason != "":
			toast_requested.emit(reason)
			return
		action.call()
		submitted.emit())
	_side.add_child(button)

func _cost_text() -> String:
	return L.t("yok") if GameRules.LAW_FUNDS_COST <= 0 else GameRules.cost_text(GameRules.LAW_FUNDS_COST)

## Seçili karonun çevresinde koyu çerçeve (konseptteki gibi).
func _frame(child: Control, selected: bool) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.set_corner_radius_all(11)
	style.set_border_width_all(3)
	style.border_color = UiTheme.INK if selected else Color(0, 0, 0, 0)
	style.set_content_margin_all(3)
	frame.add_theme_stylebox_override("panel", style)
	frame.add_child(child)
	return frame

# --- Grup yasası ---------------------------------------------------------------------

func _build_group() -> void:
	var me := multiplayer.get_unique_id()
	var crisis := CardManager.crisis_group()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	_main.add_child(grid)
	# Karşıt gruplar üst üste.
	for group in VoterGroups.stacked_order(2):
		var id := String(group)
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, TILE_HEIGHT)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.set_meta("group", id)
		UiSkin.skin_color_button(button, VoterGroups.color(id).darkened(0.25))
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 8
		row.offset_right = -8
		row.offset_bottom = -4
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(row)
		var icon := VoterGroupIcon.make(id, 26.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var name := _label(VoterGroups.title(id), 14, UiTheme.ON_COLOR, true)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.size_flags_vertical = Control.SIZE_EXPAND_FILL
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		UiSkin._text_shadow(name, true)
		row.add_child(name)
		if id == crisis:
			var tag := _label(L.t("KRİZ"), 11, UiTheme.ON_COLOR, true)
			tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(tag)
		button.pressed.connect(func():
			_group = id
			rebuild())
		grid.add_child(_frame(button, id == _group))
		if TargetHelper.has(id):
			TargetHelper.attach_snake(button, id)
	_main.add_child(_note(L.t("Karşıt gruplar üst üste. Kriz grubu için yasa çok daha etkili.")))
	if _group == "":
		_side.add_child(_note(L.t("Bir seçmen grubu seç: o grup sana ısınır, karşıtı soğur.")))
	else:
		var opposite := String(VoterGroups.data(_group).get("opposite", ""))
		_kv(VoterGroups.title(_group), L.t("ısınır"), UiTheme.GREEN_DARK)
		if opposite != "":
			_kv(VoterGroups.title(opposite), L.t("soğur"), UiTheme.RED_DARK)
		if _group == crisis:
			_kv(L.t("Kriz"), L.t("çok etkili"), UiTheme.GOLD_DIM)
	_kv(L.t("Geçerse"), L.t("+%d puan") % CardManager.law_pass_score(CardManager.is_government_party(me)), UiTheme.GREEN_DARK)
	_kv(L.t("Bedel"), _cost_text())
	var reason := String(reason_for.call("group"))
	if reason == "" and _group == "":
		reason = L.t("Önce bir grup seç.")
	_footer(L.t("çoğunluk"), reason, func(): CardManager.propose_law(CardPresets.law_type(_group)))

# --- Vergi yasası --------------------------------------------------------------------

func _build_tax() -> void:
	var me := multiplayer.get_unique_id()
	var current := CardManager.tax_level()
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 6)
	_main.add_child(cards)
	for level in Economy.TAX_LEVELS:
		cards.add_child(EconomyPanel._policy_card(me, int(level), current, _tax, func(picked: int):
			_tax = picked
			rebuild()))
	_main.add_child(_note(L.t("Vergi indirimi seçmene yavaş yansır; seçimden birkaç dönem önce yap.")))
	var picked := _tax >= 0 and _tax != current
	_kv(L.t("Yürürlükte"), Economy.tax_title(current))
	if picked:
		_kv(L.t("Teklif"), Economy.tax_title(_tax), PAGE_COLORS[1].darkened(0.1))
		var diff := CardManager.expected_revenue(_tax) - CardManager.expected_revenue(current)
		_kv(L.t("Hazine"), ("+" if diff >= 0.0 else "") + GameRules.amount(diff), UiTheme.GREEN_DARK if diff >= 0.0 else UiTheme.RED_DARK)
		var effect := CardManager.tax_turn_effect(_tax)
		_kv(L.t("Seçmen"), EconomyPanel.voter_word(effect), EconomyPanel.voter_color(effect).darkened(0.15))
	else:
		_side.add_child(_note(L.t("Yeni bir vergi kademesi seç.")))
	_kv(L.t("Bedel"), _cost_text())
	var reason := String(reason_for.call("tax"))
	if reason == "" and not picked:
		reason = L.t("Önce bir kademe seç.")
	elif reason == "":
		reason = CardManager.tax_law_block_reason(me, _tax)
	_footer(L.t("çoğunluk"), reason, func(): CardManager.propose_law(CardPresets.tax_law_type(_tax)))

# --- Anayasa değişikliği -------------------------------------------------------------

const ARTICLES := ["presidential", "threshold", "interval", "seat_method", "province_seats", "national_seats"]
const ARTICLE_TITLES := {"presidential": "Hükümet sistemi", "threshold": "Seçim barajı", "interval": "Seçim sıklığı", "seat_method": "Sayım",
	"province_seats": "İl vekili", "national_seats": "Ülke vekili"}

func _current_rules() -> Dictionary:
	return {"threshold": MultiplayerManager.election_threshold, "interval": MultiplayerManager.election_interval,
		"presidential": int(MultiplayerManager.world_settings.get("presidential", 0)),
		"seat_method": MultiplayerManager.seat_method,
		"province_seats": int(MultiplayerManager.world_settings["province_seats"]),
		"national_seats": int(MultiplayerManager.world_settings["national_seats"])}

func _article_text(key: String, value: Variant) -> String:
	match key:
		"presidential":
			return L.t("Başkanlık") if int(value) else L.t("Parlamenter")
		"threshold":
			return L.t("%%%s") % String.num(float(value), 1).replace(".", ",")
		"interval":
			return L.t("%s yıl") % GameRules.years_text(float(value))
		"seat_method":
			return ElectionModel.method_title(String(value))
	return str(int(value))

func _changed(key: String, rules: Dictionary) -> bool:
	if key == "threshold" or key == "interval":
		return not is_equal_approx(float(_draft[key]), float(rules[key]))
	return str(_draft[key]) != str(rules[key])

func _step(key: String, direction: int) -> void:
	match key:
		"presidential":
			_draft[key] = clampi(int(_draft[key]) + direction, 0, 1)
		"threshold":
			_draft[key] = clampf(float(_draft[key]) + 0.5 * direction, 0.0, 10.0)
		"interval":
			_draft[key] = GameRules.snap_interval(float(_draft[key]) + GameRules.ELECTION_INTERVAL_STEP * direction)
		"seat_method":
			var methods: Array = ElectionModel.SEAT_METHODS
			_draft[key] = methods[clampi(methods.find(_draft[key]) + direction, 0, methods.size() - 1)]
		_:
			var options: Array = MultiplayerManager.WORLD_OPTIONS[key]
			var value := int(options[clampi(options.find(int(_draft[key])) + direction, 0, options.size() - 1)])
			var other := "national_seats" if key == "province_seats" else "province_seats"
			if value + int(_draft[other]) <= 0:
				return  # meclis boş kalamaz
			_draft[key] = value
	rebuild()

func _build_constitution() -> void:
	var rules := _current_rules()
	var changed: Array = []
	for key in ARTICLES:
		var id := String(key)
		var is_changed := _changed(id, rules)
		if is_changed:
			changed.append(id)
		var panel := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color("FFF1C9") if is_changed else UiTheme.PANEL
		style.set_corner_radius_all(10)
		style.border_width_bottom = 3
		style.border_color = UiTheme.GOLD_DIM if is_changed else UiTheme.SLOT.darkened(0.08)
		style.content_margin_left = 10
		style.content_margin_right = 8
		style.content_margin_top = 5
		style.content_margin_bottom = 5
		panel.add_theme_stylebox_override("panel", style)
		_main.add_child(panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		panel.add_child(row)
		var name := _label(L.t(String(ARTICLE_TITLES[id])), 14, UiTheme.TEXT, true)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(name)
		row.add_child(_stepper("‹", func(): _step(id, -1)))
		var value := _label(_article_text(id, _draft[id]), 14 if id != "seat_method" else 12,
			UiTheme.GOLD_DIM.darkened(0.2) if is_changed else UiTheme.TEXT, true)
		value.custom_minimum_size = Vector2(132, 0)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value.clip_text = true
		row.add_child(value)
		row.add_child(_stepper("›", func(): _step(id, 1)))
	_main.add_child(_note(L.t("Değişen madde altın renkte. Hepsi tek pakette oylanır.")))
	if changed.is_empty():
		_side.add_child(_note(L.t("Değiştirmek istediğin maddeyi ‹ › ile ayarla.")))
	else:
		_kv(L.t("Değişen"), L.t("%d madde") % changed.size(), UiTheme.GOLD_DIM.darkened(0.2))
		for id in changed:
			_kv(L.t(String(ARTICLE_TITLES[id])), _article_text(String(id), _draft[id]), UiTheme.TEXT)
	_kv(L.t("Bedel"), L.t("yok"))
	var reason := String(reason_for.call("constitution"))
	if reason == "" and changed.is_empty():
		reason = L.t("Önce bir maddeyi değiştir.")
	_footer(L.t("%d (2/3)") % GovernmentManager.constitution_threshold_seats(), reason,
		func(): CardManager.propose_constitution(_draft.duplicate()))

func _stepper(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(32, 30)
	button.add_theme_font_override("font", UiTheme.mono(true))
	button.add_theme_font_size_override("font_size", 16)
	UiSkin.skin_button(button)
	button.pressed.connect(action)
	return button
