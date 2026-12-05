extends Control
## HÜKÜMET KURMA EKRANI (0.0.374): görevi alan oyuncuda açılır; diğerleri
## GameScreen'de "Hükümet kuruluyor" perdesini görür. TEK EKRAN, adım yok:
##   - Sol üstte MECLİS: oyun içindeki meclis diyagramının kendisi
##     (ParliamentDiagram). Ortakların sandalyeleri önce ve tam renkli, öteki
##     partiler soluk; yayın ortasındaki çizgi salt çoğunluk.
##   - Sağ üstte PARTİLER: her satırda pul, ad, sandalye, görevli partiye
##     ideolojik yakınlık ve seçmen dağılımı çubuğu (sekiz grup rengi).
##     Liste yakınlığa ya da sandalyeye göre sıralanır; satıra dokununca parti
##     ortak olur / çıkar. Ortaklar kendiliğinden Başbakan Yardımcısıdır.
##   - Altta GÖREV KARTLARI (Başbakanlık + dokuz bakanlık): dokundukça görev
##     ortaklar arasında sırayla döner. Başbakanlık kimdeyse ANA İKTİDAR
##     PARTİSİ odur.
##   - Sağ altta ortakların HER TUR alacağı puan ve "Teklifi sun".
## Arayüz tamamen kodla kurulur (sahne yalnız kök düğüm).

const CREAM := Color("FFF6E0")
const MINT := Color("D8EFE2")
const MUTED2 := Color("9A9082")
const FELT_INK := Color("0B3A28")
const ROW_H := 54.0
## Ortak olmayan partilerin diyagramdaki solukluğu (SLOT rengine doğru).
const FADE := 0.72

## Görev simgeleri (24×24 çizgi SVG; beyaz çizilip boyanır).
const ICON_PATHS := {
	"pm": '<path d="M12 3l2.6 5.6 6 .7-4.5 4.1 1.2 6L12 16.4 6.7 19.4l1.2-6L3.4 9.3l6-.7z"/>',
	"deputy_pm": '<path d="M5 15l7-7 7 7"/><path d="M5 20l7-7 7 7"/>',
	"ministry_interior": '<path d="M12 3l8 4v5c0 5-3.5 8-8 9-4.5-1-8-4-8-9V7z"/><path d="M9 12l2 2 4-4"/>',
	"ministry_foreign": '<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18"/>',
	"ministry_finance": '<circle cx="12" cy="12" r="9"/><path d="M15 9h-4a2 2 0 000 4h2a2 2 0 010 4H9M12 6v2M12 17v1"/>',
	"ministry_justice": '<path d="M12 4v16M7 20h10M5 8h14"/><path d="M5 8l-3 6a3 3 0 006 0zM19 8l-3 6a3 3 0 006 0z"/>',
	"ministry_education": '<path d="M3 9l9-5 9 5-9 5z"/><path d="M7 11v5c3 2 7 2 10 0v-5"/>',
	"ministry_health": '<path d="M9 3h6v6h6v6h-6v6H9v-6H3V9h6z"/>',
	"ministry_defense": '<path d="M12 3l8 3v6c0 4-3 7-8 9-5-2-8-5-8-9V6z"/><path d="M12 7v10M8 11h8"/>',
	"ministry_agriculture": '<path d="M12 21V9"/><path d="M12 9c-3 0-5-2-5-5 3 0 5 2 5 5zM12 9c3 0 5-2 5-5-3 0-5 2-5 5z"/><path d="M12 15c-3 0-5-2-5-5 3 0 5 2 5 5zM12 15c3 0 5-2 5-5-3 0-5 2-5 5z"/>',
	"ministry_labor": '<rect x="3" y="7" width="18" height="13" rx="2"/><path d="M9 7V5a2 2 0 012-2h2a2 2 0 012 2v2M3 13h18"/>',
	"clock": '<circle cx="12" cy="13" r="8"/><path d="M12 9v4l3 2M9 2h6"/>',
}
## Görev kartındaki kısa ad (dar kart).
const SHORT_TITLES := {
	"pm": "Başbakanlık", "ministry_interior": "İçişleri",
	"ministry_foreign": "Dışişleri", "ministry_finance": "Maliye", "ministry_justice": "Adalet",
	"ministry_education": "Milli Eğitim", "ministry_health": "Sağlık", "ministry_defense": "Milli Savunma",
	"ministry_agriculture": "Tarım", "ministry_labor": "Çalışma",
}
const SORT_CLOSENESS := "closeness"
const SORT_SEATS := "seats"

## Hükümete girecek partiler (peer_id); ilki her zaman görevli parti.
var _partners: Array = []
## post_id -> peer_id (yalnız Başbakanlık ve bakanlıklar; yardımcılar teklifte eklenir)
var _assignments: Dictionary = {}
var _sort_mode := SORT_SEATS

var _timer_label: Label
var _tries_box: HBoxContainer
var _return_button: Button
var _return_armed := false
var _seat_total: Label
var _majority_tag: Label
var _diagram: ParliamentDiagram
var _majority_mark: MajorityMark
var _list: VBoxContainer
var _sort_buttons: Dictionary = {}
var _own_pawns: GroupPawns
var _slots: HBoxContainer
var _shares: VBoxContainer
var _propose_button: Button
var _last_shown_second: int = -1
var _icon_cache: Dictionary = {}
var _group_cache: Dictionary = {}

func _ready() -> void:
	AudioManager.play_game_music()
	add_child(TableSurface.felt())
	_partners = [PartyManager.party_of(multiplayer.get_unique_id())]
	for post_id in GovernmentPresets.post_ids():
		_assignments[post_id] = _partners[0]
	_build()
	GovernmentManager.phase_changed.connect(_on_phase_changed)
	_refresh()

## Görev artık bizde değilse (teklif reddedilip sıra devrettiyse) burada
## kalmanın anlamı yok.
func _on_phase_changed() -> void:
	if GovernmentManager.phase != GovernmentManager.Phase.FORMING or not GovernmentManager.is_my_mandate():
		SceneTransition.fade_to_scene("res://scenes/GameScreen.tscn")

func _process(_delta: float) -> void:
	var second := int(ceil(GovernmentManager.phase_seconds_left()))
	if second != _last_shown_second:
		_last_shown_second = second
		_timer_label.text = GameRules.format_seconds(GovernmentManager.phase_seconds_left())

# --- Kurulum ------------------------------------------------------------------

func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	column.add_child(_build_top())
	var upper := HBoxContainer.new()
	upper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	upper.add_theme_constant_override("separation", 16)
	column.add_child(upper)
	upper.add_child(_build_chamber())
	upper.add_child(_build_parties())
	var lower := HBoxContainer.new()
	lower.custom_minimum_size.y = 200
	lower.add_theme_constant_override("separation", 16)
	column.add_child(lower)
	lower.add_child(_build_cabinet())
	lower.add_child(_build_shares())

## Başlık, teklif hakları ve süre.
func _build_top() -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 52
	row.add_theme_constant_override("separation", 14)
	var title := UiTheme.mono_label(L.t("Hükümeti Kur"), 34, CREAM, true)
	title.add_theme_color_override("font_shadow_color", FELT_INK)
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_tries_box = HBoxContainer.new()
	_tries_box.add_theme_constant_override("separation", 6)
	_tries_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_tries_box)
	# 0.0.359: GÖREVİ İADE ET (isteğe bağlı): ilk basış onay ister, ikincisi
	# kalan bütün hakları bırakır ve görev sıradaki partiye geçer.
	_return_button = Button.new()
	_return_button.text = L.t("Görevi iade et")
	_return_button.focus_mode = Control.FOCUS_NONE
	_return_button.custom_minimum_size = Vector2(0, 40)
	_return_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_return_button.add_theme_font_size_override("font_size", 15)
	UiSkin.skin_color_button(_return_button, UiTheme.RED_DARK)
	_return_button.pressed.connect(_on_return_pressed)
	row.add_child(_return_button)
	var pill := PanelContainer.new()
	var pill_style := BoardBox.new()
	pill_style.fill = UiTheme.PANEL
	pill_style.set_radius(14)
	pill_style.lips = [[4.0, UiTheme.EDGE]]
	pill_style.content_margin_left = 14
	pill_style.content_margin_right = 14
	pill_style.content_margin_top = 6
	pill_style.content_margin_bottom = 6
	pill.add_theme_stylebox_override("panel", pill_style)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pill)
	var pill_row := HBoxContainer.new()
	pill_row.add_theme_constant_override("separation", 8)
	pill.add_child(pill_row)
	pill_row.add_child(_icon("clock", 20, UiTheme.TEXT_ON_GOLD, 2.6))
	_timer_label = UiTheme.mono_label("", 22, UiTheme.TEXT_ON_GOLD, true)
	pill_row.add_child(_timer_label)
	# Sağ üstteki Menü düğmesine (SettingsOverlay) yer.
	var menu_gap := Control.new()
	menu_gap.custom_minimum_size.x = 120
	row.add_child(menu_gap)
	return row

## MECLİS: oyun içindeki diyagram + salt çoğunluk çizgisi.
func _build_chamber() -> Control:
	var board := _board(14, 18)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	board.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	box.add_child(head)
	var section := _section(L.t("Meclis"))
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(section)
	_seat_total = UiTheme.mono_label("", 22, UiTheme.TEXT, true)
	_seat_total.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_seat_total)
	_majority_tag = _tag("", UiTheme.GREEN_DARK, Color.WHITE)
	_majority_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_majority_tag)
	var holder := MarginContainer.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.add_theme_constant_override("margin_top", 26)
	box.add_child(holder)
	_diagram = ParliamentDiagram.new()
	_diagram.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_diagram.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.add_child(_diagram)
	_majority_mark = MajorityMark.new()
	_majority_mark.diagram = _diagram
	_majority_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Çizgi kendi katmanında, diyagramın üstünde; diyagram yeniden
	# boyutlanınca o da yeniden çizilir.
	holder.add_child(_majority_mark)
	_diagram.resized.connect(_majority_mark.queue_redraw)
	return board

## PARTİLER: sıralama düğmeleri, satırlar, grup renk açıklaması.
func _build_parties() -> Control:
	var board := _board(14, 16)
	board.custom_minimum_size.x = 540
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	board.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	box.add_child(head)
	var section := _section(L.t("Partiler"))
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(section)
	var sort_label := _small(L.t("Sırala:"), UiTheme.TEXT_MUTED, 12)
	sort_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sort_label)
	for mode in [SORT_CLOSENESS, SORT_SEATS]:
		var button := Button.new()
		button.text = L.t("Yakınlık") if mode == SORT_CLOSENESS else L.t("Sandalye")
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 30)
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(_on_sort_pressed.bind(mode))
		head.add_child(button)
		_sort_buttons[mode] = button
	# Karşılaştırma için görevli partinin kendi tabanı (aynı pullarla).
	var own := HBoxContainer.new()
	own.add_theme_constant_override("separation", 10)
	box.add_child(own)
	var own_label := _small(L.t("Sizin tabanınız"), UiTheme.TEXT_MUTED, 12)
	own_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	own_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	own_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	own.add_child(own_label)
	_own_pawns = GroupPawns.new()
	_own_pawns.tooltip_text = " "
	own.add_child(_own_pawns)
	var own_gap := Control.new()
	own_gap.custom_minimum_size.x = 144
	own.add_child(own_gap)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)
	var legend := HFlowContainer.new()
	legend.add_theme_constant_override("h_separation", 10)
	legend.add_theme_constant_override("v_separation", 2)
	box.add_child(legend)
	for group in VoterGroups.GROUP_IDS:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(10, 10)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var dot_style := BoardBox.new()
		dot_style.fill = VoterGroups.color(String(group))
		dot_style.set_radius(5)
		dot.add_theme_stylebox_override("panel", dot_style)
		item.add_child(dot)
		item.add_child(_small(VoterGroups.title(String(group)), UiTheme.TEXT_MUTED, 11))
		legend.add_child(item)
	var ring_item := HBoxContainer.new()
	ring_item.add_theme_constant_override("separation", 4)
	var ring := Panel.new()
	ring.custom_minimum_size = Vector2(12, 12)
	ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ring_style := BoardBox.new()
	ring_style.draw_fill = false
	ring_style.set_radius(6)
	ring_style.rings = [[0.0, 2.0, UiTheme.GOLD]]
	ring.add_theme_stylebox_override("panel", ring_style)
	ring_item.add_child(ring)
	ring_item.add_child(_small(L.t("ortak güçlü grup"), UiTheme.GOLD_DIM, 11))
	legend.add_child(ring_item)
	return board

func _build_cabinet() -> Control:
	var board := _board(12, 14)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	board.add_child(box)
	box.add_child(_section(L.t("Kabine"), L.t("göreve dokun: ortaklar arasında sırayla döner")))
	_slots = HBoxContainer.new()
	_slots.add_theme_constant_override("separation", 8)
	_slots.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_slots)
	return board

func _build_shares() -> Control:
	var board := _board(12, 16)
	board.custom_minimum_size.x = 300
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	board.add_child(box)
	box.add_child(_section(L.t("Tur puanı"), L.t("her tur başında")))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_shares = VBoxContainer.new()
	_shares.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shares.add_theme_constant_override("separation", 4)
	scroll.add_child(_shares)
	_propose_button = Button.new()
	_propose_button.text = L.t("Kabineyi kur") if CardManager.president != -1 else L.t("Teklifi sun")
	_propose_button.custom_minimum_size.y = 42
	_propose_button.add_theme_font_size_override("font_size", 18)
	UiSkin.skin_color_button(_propose_button, UiTheme.GREEN_DARK)
	_propose_button.pressed.connect(_on_propose_pressed)
	box.add_child(_propose_button)
	return board

# --- Tazeleme -----------------------------------------------------------------

func _refresh() -> void:
	var seats := _coalition_seats()
	var total := GovernmentManager.total_seats()
	var has_majority := seats * 2 > total
	_seat_total.text = "%d / %d" % [seats, total]
	_majority_tag.text = L.t("Başkanlık") if CardManager.president != -1 else (L.t("Çoğunluk var") if has_majority else L.t("Çoğunluk yok"))
	_majority_tag.add_theme_stylebox_override("normal", _tag_style(UiTheme.GREEN_DARK if has_majority else Color("F3D7D2"),
		UiTheme.GREEN_DARK.darkened(0.3) if has_majority else Color(0, 0, 0, 0)))
	_majority_tag.add_theme_color_override("font_color", Color.WHITE if has_majority else UiTheme.CRISIS)
	_return_button.visible = CardManager.president == -1
	_tries_box.visible = CardManager.president == -1
	_refresh_tries()
	_refresh_diagram(total)
	_refresh_list()
	_refresh_slots()
	_refresh_shares()

func _coalition_seats() -> int:
	var seats := 0
	for peer_id in _partners:
		seats += GovernmentManager.seats_of(peer_id)
	return seats

func _refresh_tries() -> void:
	_clear(_tries_box)
	_tries_box.add_child(_small(L.t("Teklif hakkı"), MINT, 13))
	var left := GovernmentManager.attempts_left()
	for i in GovernmentManager.MAX_ATTEMPTS:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(14, 14)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var style := BoardBox.new()
		style.set_radius(7)
		if i < left:
			style.fill = UiTheme.GOLD
			style.lips = [[2.0, UiTheme.GOLD_DIM]]
		else:
			style.fill = Color(1, 0.98, 0.94, 0.2)
		dot.add_theme_stylebox_override("panel", style)
		_tries_box.add_child(dot)

## Diyagram: önce ortaklar (seçilme sırasıyla, tam renk), sonra öteki
## partiler (sandalyeye göre, soluk), en sonda kimsenin olmayan koltuklar.
func _refresh_diagram(total: int) -> void:
	var entries: Array = []
	var used := 0
	for peer_id in _partners:
		var seats := GovernmentManager.seats_of(peer_id)
		entries.append({"seats": seats, "color": _party_color(peer_id)})
		used += seats
	var others: Array = GovernmentManager.seated_party_ids().filter(func(p): return not _partners.has(int(p)))
	others.sort_custom(func(a, b): return GovernmentManager.seats_of(a) > GovernmentManager.seats_of(b))
	for peer_id in others:
		var seats := GovernmentManager.seats_of(int(peer_id))
		entries.append({"seats": seats, "color": _party_color(int(peer_id)).lerp(UiTheme.SLOT, FADE)})
		used += seats
	if used < total:
		entries.append({"seats": total - used, "color": UiTheme.SLOT})
	_diagram.set_results(entries)
	# Ortadaki levha meclisin tamamını değil koalisyonun sandalyesini gösterir.
	_diagram._count_label.text = str(_coalition_seats())
	_diagram._place_count_plate()
	_majority_mark.label = L.t("çoğunluk %d") % (total / 2 + 1)
	_majority_mark.reached = _coalition_seats() * 2 > total
	_majority_mark.queue_redraw()

func _party_ids() -> Array:
	var ids: Array = CardManager._group_profiles().keys() if CardManager.president != -1 else GovernmentManager.seated_party_ids()
	return ids.duplicate()

## Görevli parti listede yok (koalisyonun doğal üyesi); ötekiler seçilen ölçüte göre.
func _list_order() -> Array:
	var mandate := int(_partners[0])
	var ids: Array = _party_ids().filter(func(p): return int(p) != mandate)
	if _sort_mode == SORT_CLOSENESS:
		ids.sort_custom(func(a, b):
			var ca := CardManager.group_closeness(mandate, int(a))
			var cb := CardManager.group_closeness(mandate, int(b))
			if is_equal_approx(ca, cb):
				return GovernmentManager.seats_of(a) > GovernmentManager.seats_of(b)
			return ca > cb)
	else:
		ids.sort_custom(func(a, b): return GovernmentManager.seats_of(a) > GovernmentManager.seats_of(b))
	return ids

func _refresh_list() -> void:
	for mode in _sort_buttons.keys():
		var button: Button = _sort_buttons[mode]
		UiSkin.skin_color_button(button, UiTheme.TEAL if mode == _sort_mode else UiTheme.PANEL_LIGHT.darkened(0.25))
	_own_pawns.totals = _groups_of(int(_partners[0]))
	_own_pawns.queue_redraw()
	_clear(_list)
	for peer_id in _list_order():
		_list.add_child(_party_row(int(peer_id)))

## PARTİ SATIRI: pul, ad + lider, seçmen dağılımı, yakınlık, sandalye, durum.
func _party_row(peer_id: int) -> Control:
	var party: Dictionary = PartyManager.data_of(peer_id)
	var color := _party_color(peer_id)
	var mandate := int(_partners[0])
	var is_mandate := peer_id == mandate
	var is_in := _partners.has(peer_id)
	var row := Button.new()
	row.focus_mode = Control.FOCUS_NONE
	row.custom_minimum_size = Vector2(0, ROW_H)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var face := BoardBox.new()
	face.set_radius(12)
	if is_in:
		face.fill = color.lerp(UiTheme.PANEL_DARK, 0.82)
		face.rings = [[0.0, 3.0, color]]
		face.lips = [[4.0, color.darkened(0.35)]]
	else:
		face.fill = UiTheme.PANEL_DARK
		face.rings = [[0.0, 2.0, UiTheme.PANEL_LIGHT]]
		face.lips = [[4.0, UiTheme.CARD_LIP]]
	for state in ["normal", "focus", "disabled"]:
		row.add_theme_stylebox_override(state, face)
	var hover := face.copy()
	hover.fill = face.fill.lightened(0.3)
	row.add_theme_stylebox_override("hover", hover)
	var pressed := face.copy()
	pressed.offset_y = 2
	row.add_theme_stylebox_override("pressed", pressed)
	row.add_theme_stylebox_override("hover_pressed", pressed)
	if not is_mandate:
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.pressed.connect(_on_partner_toggled.bind(peer_id))
	var inner := HBoxContainer.new()
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inner.offset_left = 10
	inner.offset_right = -10
	inner.offset_top = 6
	inner.offset_bottom = -9
	inner.add_theme_constant_override("separation", 10)
	row.add_child(inner)
	var pawn := PartyBadge.build(party, Vector2(36, 36), 96)
	pawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pawn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(pawn)
	var middle := VBoxContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.add_theme_constant_override("separation", -2)
	inner.add_child(middle)
	var name_row := middle
	var name_label := UiTheme.mono_label(String(party.get("name", "?")), 15, UiTheme.TEXT, true)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.custom_minimum_size.x = 1
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_child(name_label)
	if not is_mandate:
		var closeness := CardManager.group_closeness(mandate, peer_id)
		var near := _small(L.t("yakınlık %s") % VoterGroups.percent_text(closeness * 100.0), _closeness_color(closeness), 11)
		near.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_row.add_child(near)
	var pawns := GroupPawns.new()
	pawns.totals = _groups_of(peer_id)
	pawns.mine = _groups_of(mandate)
	pawns.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(pawns)
	var seats_box := VBoxContainer.new()
	seats_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seats_box.alignment = BoxContainer.ALIGNMENT_CENTER
	seats_box.add_theme_constant_override("separation", -4)
	seats_box.custom_minimum_size.x = 44
	inner.add_child(seats_box)
	var seats_label := UiTheme.mono_label(str(GovernmentManager.seats_of(peer_id)), 22, UiTheme.TEXT, true)
	var seats_unit := _small(L.t("sandalye"), UiTheme.TEXT_MUTED, 10)
	for label in [seats_label, seats_unit]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		seats_box.add_child(label)
	var state_box := CenterContainer.new()
	state_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state_box.custom_minimum_size.x = 90
	inner.add_child(state_box)
	var tag: Label
	if is_mandate:
		tag = _tag(L.t("Görevli"), UiTheme.TEAL, Color.WHITE)
	elif is_in:
		tag = _tag(_deputy_title(), UiTheme.GREEN_DARK, Color.WHITE)
	else:
		tag = _tag(L.t("Ortak yap"), UiTheme.PANEL_LIGHT, UiTheme.TEXT_MUTED)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state_box.add_child(tag)
	return row

func _deputy_title() -> String:
	return L.t("Bşk. Yrd.") if CardManager.president != -1 else L.t("Başb. Yrd.")

func _closeness_color(closeness: float) -> Color:
	if closeness >= 0.66:
		return UiTheme.GREEN_DARK
	if closeness >= 0.4:
		return UiTheme.GOLD_DIM
	return UiTheme.CRISIS

func _groups_of(peer_id: int) -> Dictionary:
	if not _group_cache.has(peer_id):
		_group_cache[peer_id] = CardManager.voter_group_totals(peer_id)
	return _group_cache[peer_id]

## GÖREV KARTLARI: simge, kısa ad, atanan partinin pulu, puan, alt renk şeridi.
func _refresh_slots() -> void:
	_clear(_slots)
	for post_id in GovernmentPresets.post_ids():
		var peer_id := int(_assignments.get(post_id, _partners[0]))
		var color := _party_color(peer_id)
		var is_pm: bool = post_id == GovernmentPresets.POST_PM
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.clip_contents = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.x = 1
		var face := BoardBox.new()
		face.set_radius(12)
		if is_pm:
			face.fill = Color("FFF4D6")
			face.fill_bottom = Color("FDEEC4")
			face.rings = [[0.0, 3.0, UiTheme.GOLD]]
			face.lips = [[4.0, UiTheme.GOLD_DIM]]
		else:
			face.fill = UiTheme.PANEL_DARK
			face.rings = [[0.0, 2.0, UiTheme.PANEL_LIGHT]]
			face.lips = [[4.0, UiTheme.CARD_LIP]]
		for state in ["normal", "focus", "disabled"]:
			button.add_theme_stylebox_override(state, face)
		var hover := face.copy()
		hover.fill = face.fill.lightened(0.25)
		button.add_theme_stylebox_override("hover", hover)
		var pressed := face.copy()
		pressed.offset_y = 2
		button.add_theme_stylebox_override("pressed", pressed)
		button.add_theme_stylebox_override("hover_pressed", pressed)
		if _partners.size() > 1:
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_on_post_pressed.bind(post_id))
		_slots.add_child(button)
		var strip := BoardBox.new()
		strip.fill = color
		strip.radius_tl = 0
		strip.radius_tr = 0
		strip.radius_bl = 12
		strip.radius_br = 12
		var strip_panel := Panel.new()
		strip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strip_panel.add_theme_stylebox_override("panel", strip)
		strip_panel.anchor_left = 0
		strip_panel.anchor_right = 1
		strip_panel.anchor_top = 1
		strip_panel.anchor_bottom = 1
		strip_panel.offset_top = -8
		button.add_child(strip_panel)
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 4
		box.offset_right = -4
		box.offset_top = 8
		box.offset_bottom = -12
		box.add_theme_constant_override("separation", 4)
		button.add_child(box)
		var icon := _icon(post_id, 24, UiTheme.GOLD_DIM if is_pm else UiTheme.TEAL, 2.2)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(icon)
		var title := UiTheme.mono_label(GovernmentPresets.post_title(post_id) if CardManager.president != -1 and is_pm else L.t(String(SHORT_TITLES.get(post_id, GovernmentPresets.post_title(post_id)))), 12, UiTheme.TEXT, true)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title.custom_minimum_size = Vector2(1, 30)
		title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(title)
		var pawn := PartyBadge.build(PartyManager.data_of(peer_id), Vector2(30, 30), 64)
		pawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pawn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(pawn)
		var points := _small("+%d" % GovernmentPresets.post_points(post_id), UiTheme.GOLD_DIM, 11)
		points.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		points.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(points)

## Teklifte gönderilecek tam kabine: görevler + her ortağa Başbakan
## Yardımcılığı (Başbakanlığı tutan parti dışında).
func _full_assignments() -> Dictionary:
	var full := _assignments.duplicate()
	for peer_id in _partners:
		full[GovernmentPresets.deputy_key(int(peer_id))] = int(peer_id)
	return GovernmentPresets.with_deputies(full)

## Her ortağın tur başı puanı ve dökümü (Başbakanlık / bakanlık / yardımcılık).
func _refresh_shares() -> void:
	_clear(_shares)
	var full := _full_assignments()
	for peer_id in _partners:
		var points := 0
		var ministries := 0
		var is_head := false
		var is_deputy := false
		for post_id in full.keys():
			if int(full[post_id]) != int(peer_id):
				continue
			points += GovernmentPresets.post_points(String(post_id))
			if String(post_id) == GovernmentPresets.POST_PM:
				is_head = true
			elif GovernmentPresets.is_deputy(String(post_id)):
				is_deputy = true
			else:
				ministries += 1
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_shares.add_child(row)
		var pawn := PartyBadge.build(PartyManager.data_of(peer_id), Vector2(26, 26), 64)
		pawn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pawn)
		var texts := VBoxContainer.new()
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.add_theme_constant_override("separation", -2)
		row.add_child(texts)
		var name_label := UiTheme.mono_label(String(PartyManager.data_of(peer_id).get("name", "?")), 14, UiTheme.TEXT, true)
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.custom_minimum_size.x = 1
		texts.add_child(name_label)
		var parts: Array = []
		if is_head:
			parts.append(GovernmentPresets.post_title(GovernmentPresets.POST_PM))
		if is_deputy:
			parts.append(_deputy_title())
		if ministries > 0:
			parts.append(L.t("1 bakanlık") if ministries == 1 else L.t("%d bakanlık") % ministries)
		var detail := _small(" · ".join(parts), UiTheme.TEXT_MUTED, 11)
		detail.clip_text = true
		detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		detail.custom_minimum_size.x = 1
		texts.add_child(detail)
		var value := UiTheme.mono_label("+%d" % points, 20, UiTheme.TEXT, true)
		value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(value)

# --- Etkileşim ------------------------------------------------------------------

func _on_sort_pressed(mode: String) -> void:
	if _sort_mode == mode:
		return
	_sort_mode = mode
	_refresh_list()

func _on_partner_toggled(peer_id: int) -> void:
	if peer_id == _partners[0]:
		return
	if _partners.has(peer_id):
		_partners.erase(peer_id)
		# Çıkan ortağın görevleri görevli partiye düşer.
		for post_id in _assignments.keys():
			if int(_assignments[post_id]) == peer_id:
				_assignments[post_id] = _partners[0]
	else:
		_partners.append(peer_id)
	_refresh()

func _on_post_pressed(post_id: String) -> void:
	if (CardManager.president != -1 and post_id == GovernmentPresets.POST_PM) or _partners.size() < 2:
		return
	var index := _partners.find(int(_assignments.get(post_id, _partners[0])))
	_assignments[post_id] = _partners[(index + 1) % _partners.size()]
	_refresh_slots()
	_refresh_shares()

func _on_return_pressed() -> void:
	if not _return_armed:
		_return_armed = true
		_return_button.text = L.t("Emin misin? Haklar sıfırlanır")
		get_tree().create_timer(3.0).timeout.connect(func():
			if is_instance_valid(_return_button):
				_return_armed = false
				_return_button.text = L.t("Görevi iade et"))
		return
	_return_button.disabled = true
	GovernmentManager.return_mandate()

func _on_propose_pressed() -> void:
	_propose_button.disabled = true
	GovernmentManager.submit_government_proposal(_full_assignments())
	SceneTransition.fade_to_scene("res://scenes/GameScreen.tscn")

# --- Parçalar -------------------------------------------------------------------

func _party_color(peer_id: int) -> Color:
	return PartyManager.data_of(peer_id).get("bg_color", UiTheme.PANEL_LIGHT)

## Krem pano (UiSkin.board); kenar payları verilen ölçüde.
func _board(pad_y: float, pad_x: float) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := UiSkin.board()
	style.content_margin_left = pad_x
	style.content_margin_right = pad_x
	style.content_margin_top = pad_y
	style.content_margin_bottom = pad_y
	style.dot_radius = 0.0
	panel.add_theme_stylebox_override("panel", style)
	return panel

## Bölüm başlığı (konsept .sech): hardal nokta + başlık, sağda küçük not.
func _section(title: String, note: String = "") -> Control:
	var row := HBoxContainer.new()
	var label := UiTheme.mono_label(title, 18, UiTheme.HEAD, true)
	var dot := BoardBox.new()
	dot.draw_fill = false
	dot.dot_radius = 6
	dot.dot_pos = Vector2(6, 12)
	dot.dot_color = UiTheme.GOLD
	dot.dot_lip = 2
	dot.dot_lip_color = UiTheme.GOLD_DIM
	dot.content_margin_left = 20
	label.add_theme_stylebox_override("normal", dot)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	if note != "":
		var small := _small(note, MUTED2, 12)
		small.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(small)
	return row

func _small(text: String, color: Color, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTheme.body_black())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _tag_style(bg: Color, lip: Color) -> BoardBox:
	var style := BoardBox.new()
	style.fill = bg
	style.set_radius(8)
	if lip.a > 0.0:
		style.lips = [[2.0, lip]]
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style

func _tag(text: String, bg: Color, fg: Color) -> Label:
	var label := UiTheme.mono_label(text, 13, fg, true)
	label.add_theme_stylebox_override("normal", _tag_style(bg, bg.darkened(0.3)))
	return label

## Verilen kutuyu çizen, tıklamayı geçiren katman.
func _layer(style: StyleBox, rect: Rect2) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", style)
	panel.position = rect.position
	panel.size = rect.size
	return panel

## Çizgi simgesi (ICON_PATHS), tam boyda rasterleşir ve boyanır.
func _icon(key: String, side: int, color: Color, stroke: float) -> TextureRect:
	var cache_key := "%s@%d@%.1f" % [key, side, stroke]
	if not _icon_cache.has(cache_key):
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="#ffffff" stroke-width="%.1f" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % [stroke, String(ICON_PATHS.get(key, ""))]
		var image := Image.new()
		image.load_svg_from_string(svg, float(side) * 2.0 / 24.0)
		image.generate_mipmaps()
		_icon_cache[cache_key] = ImageTexture.create_from_image(image)
	var rect := TextureRect.new()
	rect.texture = _icon_cache[cache_key]
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(side, side)
	rect.modulate = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return rect

func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

## SALT ÇOĞUNLUK ÇİZGİSİ: diyagram koltukları açıya göre soldan sağa
## doldurduğu için çoğunluk sınırı yayın tam ortasıdır. Çizgi yayın üstünden
## içteki boşluğa iner; üstünde "çoğunluk N" yazar. Ortaklar çoğunluğu
## geçince çizgi yeşil.
class MajorityMark extends Control:
	var diagram: ParliamentDiagram
	var label: String = ""
	var reached := false

	func _draw() -> void:
		if diagram == null or diagram.size.x <= 0.0:
			return
		var origin := Vector2(diagram.size.x * 0.5, diagram.size.y * 0.98)
		var radius := diagram.arc_width() * 0.5
		var color := UiTheme.GREEN_DARK if reached else UiTheme.INK
		var top := origin.y - radius - 6.0
		draw_line(Vector2(origin.x, top), Vector2(origin.x, origin.y - radius * 0.46), color, 3.0, true)
		var font := UiTheme.body_black()
		var text_w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, Vector2(origin.x - text_w * 0.5, top - 6.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)

## ORTAK TABAN PULLARI (0.0.376): sekiz seçmen grubu pulu yan yana
## (VoterGroups.GROUP_IDS sırasıyla). Pulun büyüklüğü grubun partinin
## seçmeni içindeki payı; grup hem bu partinin hem görevli partinin
## tabanında güçlüyse (STRONG ve üstü) pulun çevresinde altın halka.
## İpucunda grup adı ve iki partinin payı.
class GroupPawns extends Control:
	const SLOT := 20.0
	const HEIGHT := 28.0
	const STRONG := 0.15
	const R_MIN := 3.0
	const R_MAX := 8.5
	var totals: Dictionary = {}
	var mine: Dictionary = {}

	func _init() -> void:
		custom_minimum_size = Vector2(SLOT * VoterGroups.GROUP_IDS.size(), HEIGHT)
		mouse_filter = Control.MOUSE_FILTER_PASS
		tooltip_text = " "

	static func shares(values: Dictionary) -> Dictionary:
		var sum := 0.0
		for group in VoterGroups.GROUP_IDS:
			sum += maxf(0.0, float(values.get(group, 0.0)))
		var out := {}
		for group in VoterGroups.GROUP_IDS:
			out[group] = maxf(0.0, float(values.get(group, 0.0))) / sum if sum > 0.0 else 0.0
		return out

	func _draw() -> void:
		var own := shares(totals)
		var other := shares(mine)
		var y := size.y * 0.5
		for i in VoterGroups.GROUP_IDS.size():
			var group: String = VoterGroups.GROUP_IDS[i]
			var center := Vector2(SLOT * (i + 0.5), y)
			var share := float(own[group])
			if share < 0.01:
				draw_circle(center, R_MIN, UiTheme.SLOT, true, -1.0, true)
				continue
			var radius := lerpf(R_MIN + 1.5, R_MAX, clampf(share / 0.5, 0.0, 1.0))
			if not mine.is_empty() and share >= STRONG and float(other[group]) >= STRONG:
				draw_circle(center, radius + 1.5, UiTheme.PANEL_DARK, true, -1.0, true)
				draw_arc(center, radius + 2.8, 0.0, TAU, 32, UiTheme.GOLD, 2.4, true)
			var color := VoterGroups.color(group)
			draw_circle(center + Vector2(0, 1.2), radius, color.darkened(0.35), true, -1.0, true)
			draw_circle(center, radius, color, true, -1.0, true)

	func _get_tooltip(at_position: Vector2) -> String:
		var index := clampi(int(at_position.x / SLOT), 0, VoterGroups.GROUP_IDS.size() - 1)
		var group: String = VoterGroups.GROUP_IDS[index]
		var text := "%s: %s" % [VoterGroups.title(group), VoterGroups.percent_text(float(shares(totals)[group]) * 100.0)]
		if not mine.is_empty():
			text += "\n" + L.t("Sizin tabanınızda: %s") % VoterGroups.percent_text(float(shares(mine)[group]) * 100.0)
		return text
