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

const SIDE_WIDTH := 270.0
## Sayfa renkleri meclis listesindeki satır renkleriyle aynı.
const PAGE_COLORS := [Color("A46BFF"), Color("21B36B"), Color("FFAA22")]
const TILE_HEIGHT := 50.0
## Konsept A: MECLİSE SUN her sayfada mor.
const SUBMIT_COLOR := Color("A46BFF")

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
	split.add_theme_constant_override("separation", 18)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 12)
	_main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(_main)
	var side_panel := PanelContainer.new()
	side_panel.custom_minimum_size = Vector2(SIDE_WIDTH, 0)
	# Konsept A .sum: açık mavi sütun (r14).
	var style := UiSkin.flat(UiTheme.ROW, 14)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	side_panel.add_theme_stylebox_override("panel", style)
	split.add_child(side_panel)
	_side = VBoxContainer.new()
	_side.add_theme_constant_override("separation", 12)
	side_panel.add_child(_side)
	var head := _label(L.t("ÖZET"), 12, UiTheme.TEXT_MUTED, true)
	_side.add_child(head)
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

## Özet satırı: solda simge + ad, sağda değer (konsept A .sum .r).
func _kv(key: String, value: String, color: Color = UiTheme.TEXT, icon: String = "") -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	if icon != "":
		row.add_child(UiIcons.rect(icon, 18.0, UiTheme.INK))
	var k := _label(key, 14, UiTheme.INK, true)
	k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	k.clip_text = true
	row.add_child(k)
	var v := _label(value, 14, color, true)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	_side.add_child(row)
	return row

## Seçmen etkisi: yazı yerine renkli yüz simgesi (kelime ipucunda).
func _kv_voter(effect: float) -> void:
	var row := _kv(L.t("Seçmen"), "", UiTheme.TEXT, "people")
	var face := UiIcons.rect("meh" if is_zero_approx(effect) else ("smile" if effect > 0.0 else "frown"), 20.0, EconomyPanel.voter_color(effect))
	face.mouse_filter = Control.MOUSE_FILTER_PASS
	face.tooltip_text = EconomyPanel.voter_word(effect)
	row.add_child(face)

## Özetin dibi: gereken oy, varsa engel nedeni ve MECLİSE SUN.
func _footer(needed: String, reason: String, action: Callable) -> void:
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(filler)
	var rule := ColorRect.new()
	rule.color = UiTheme.SLOT
	rule.custom_minimum_size = Vector2(0, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(rule)
	_kv(L.t("Gereken"), needed, UiTheme.TEXT, "parl")
	var button := Button.new()
	button.text = L.t("MECLİSE SUN")
	button.icon = UiIcons.texture("parl", 40, 2.6)
	button.add_theme_constant_override("icon_max_width", 20)
	button.add_theme_constant_override("h_separation", 8)
	button.tooltip_text = reason
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 50)
	button.add_theme_font_override("font", UiTheme.mono(true))
	button.add_theme_font_size_override("font_size", 17)
	UiSkin.skin_color_button(button, SUBMIT_COLOR if reason == "" else UiTheme.OFF)
	var ink := Color.WHITE if reason == "" else UiTheme.OFF_TEXT
	for prop in ["font_color", "font_hover_color", "font_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		button.add_theme_color_override(prop, ink)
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

## Seçili karonun çevresinde lacivert çerçeve, arada beyaz (konsept A .lp.on).
func _frame(child: Control, selected: bool) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.set_corner_radius_all(20)
	style.set_border_width_all(3)
	style.border_color = UiTheme.INK if selected else Color(0, 0, 0, 0)
	style.anti_aliasing = true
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
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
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
		# Konsept A .lp: grubun renginde düz karo, beyaz yarı saydam daire içinde simge.
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var tile_box := UiSkin.flat(VoterGroups.color(id).darkened(0.06) if state == "hover" else VoterGroups.color(id), 16)
			button.add_theme_stylebox_override(state, tile_box)
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 12
		row.offset_right = -10
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(row)
		var disc := PanelContainer.new()
		disc.add_theme_stylebox_override("panel", UiSkin.flat(Color(1, 1, 1, 0.3), 99))
		disc.custom_minimum_size = Vector2(30, 30)
		disc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var gicon := TextureRect.new()
		gicon.texture = GroupIconSvg.texture_px(String(VoterGroups.data(id).get("icon", id)), 32)
		gicon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		gicon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		gicon.custom_minimum_size = Vector2(16, 16)
		gicon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		gicon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		gicon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		disc.add_child(gicon)
		row.add_child(disc)
		var name := _label(VoterGroups.title(id), 16, UiTheme.ON_COLOR, true)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name.size_flags_vertical = Control.SIZE_EXPAND_FILL
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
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
	if _group != "":
		var opposite := String(VoterGroups.data(_group).get("opposite", ""))
		_kv(VoterGroups.title(_group), "", UiTheme.GREEN_DARK, "up").add_child(UiIcons.rect("smile", 20.0, UiTheme.GREEN))
		if opposite != "":
			_kv(VoterGroups.title(opposite), "", UiTheme.RED_DARK, "down").add_child(UiIcons.rect("frown", 20.0, UiTheme.RED))
		if _group == crisis:
			_kv(L.t("Kriz"), L.t("çok etkili"), UiTheme.GOLD_DIM, "bolt")
	_kv(L.t("Geçerse"), L.t("+%d puan") % CardManager.law_pass_score(CardManager.is_government_party(me)), UiTheme.GREEN_DARK, "target")
	_kv(L.t("Bedel"), _cost_text(), UiTheme.TEXT, "wallet")
	var reason := String(reason_for.call("group"))
	if reason == "" and _group == "":
		reason = L.t("Önce bir grup seç.")
	_footer(L.t("çoğunluk"), reason, func(): CardManager.propose_law(CardPresets.law_type(_group)))

# --- Vergi yasası --------------------------------------------------------------------

func _build_tax() -> void:
	var me := multiplayer.get_unique_id()
	var current := CardManager.tax_level()
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 14)
	_main.add_child(cards)
	for level in Economy.TAX_LEVELS:
		cards.add_child(EconomyPanel._policy_card(me, int(level), current, _tax, func(picked: int):
			_tax = picked
			rebuild()))
	var picked := _tax >= 0 and _tax != current
	_kv(L.t("Şimdi"), Economy.tax_title(current), UiTheme.TEXT, "clock")
	if picked:
		_kv(L.t("Teklif"), Economy.tax_title(_tax), UiTheme.GREEN, "next")
		var diff := CardManager.expected_revenue(_tax) - CardManager.expected_revenue(current)
		_kv(L.t("Hazine"), ("+" if diff >= 0.0 else "") + GameRules.amount(diff), UiTheme.GREEN if diff >= 0.0 else UiTheme.RED, "bank")
		_kv_voter(CardManager.tax_turn_effect(_tax))
	_kv(L.t("Bedel"), _cost_text(), UiTheme.TEXT, "wallet")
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
		# Konsept A: açık mavi satır; değişen madde altın halkalı.
		var style := StyleBoxFlat.new()
		style.bg_color = UiTheme.ROW
		style.set_corner_radius_all(14)
		style.anti_aliasing = true
		if is_changed:
			style.set_border_width_all(3)
			style.border_color = UiTheme.GOLD
		style.content_margin_left = 14
		style.content_margin_right = 8
		style.content_margin_top = 6
		style.content_margin_bottom = 6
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
		var value := _label(_article_text(id, _draft[id]), 15 if id != "seat_method" else 13,
			UiTheme.GOLD_DIM.darkened(0.2) if is_changed else UiTheme.TEXT, true)
		value.custom_minimum_size = Vector2(160, 0)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value.clip_text = true
		row.add_child(value)
		row.add_child(_stepper("›", func(): _step(id, 1)))
	if not changed.is_empty():
		_kv(L.t("Değişen"), L.t("%d madde") % changed.size(), UiTheme.GOLD_DIM.darkened(0.2), "refresh")
		for id in changed:
			_kv(L.t(String(ARTICLE_TITLES[id])), _article_text(String(id), _draft[id]), UiTheme.TEXT)
	_kv(L.t("Bedel"), L.t("yok"), UiTheme.TEXT, "wallet")
	var reason := String(reason_for.call("constitution"))
	if reason == "" and changed.is_empty():
		reason = L.t("Önce bir maddeyi değiştir.")
	_footer(L.t("%d (2/3)") % GovernmentManager.constitution_threshold_seats(), reason,
		func(): CardManager.propose_constitution(_draft.duplicate()))

func _stepper(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(34, 34)
	button.icon = UiIcons.texture("chevL" if text == "‹" else "chevR", 36, 3.0)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", 18)
	ParliamentFlow._flat_button(button, UiTheme.PANEL, UiTheme.INK, 10)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		(button.get_theme_stylebox(state) as StyleBoxFlat).set_content_margin_all(0)
	button.pressed.connect(action)
	return button
