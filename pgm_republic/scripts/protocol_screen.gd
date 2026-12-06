class_name ProtocolScreen
extends Control
## BAŞKANLIK PROTOKOLÜ EKRANI (0.0.377): hamlelerdeki BAŞKANLIK düğmesi açar;
## oyun ekranının üstünde tam ekran pano (sahne değişmez, sıra ve oylamalar
## sürer). Hükümet kurma ekranının kardeşi, ama meclis diyagramı yok:
##   - Solda KABİNEN: Başkan + dokuz bakanlık. Elindeki makamlar serbest;
##     ortağa verilenler kilitli (geri alınamaz), teklif edilenler bekliyor.
##     Bir parti seçip elindeki makamlara dokununca teklif hazırlanır.
##   - Sağda PARTİLER: ortak taban pulları, güç, yakınlık ve durum. Satıra
##     dokunmak teklif hedefini seçer; bekleyen teklif geri çekilebilir.
##   - Altta GELEN TEKLİFLER: kart kart (makamlar, tur puanı); kabul / ret.
## Bir protokolün ortağıysan solda o protokolün kabinesi ve "Protokolden çekil".

signal closed

const GF := preload("res://scripts/government_formation.gd")
const CREAM := Color("FFF6E0")
const MUTED2 := Color("9A9082")
const FELT_INK := Color("0B3A28")
const ROW_H := 54.0

## Teklif hazırlanan parti (-1 yok) ve seçilen makamlar.
var _target := -1
var _draft: Array = []

var _subtitle: Label
## 0.0.380: meclis oylaması açılınca ekran kapanmaz; üstte "OY VER" düğmesi çıkar.
var _vote_button: Button
var _cabinet_box: VBoxContainer
var _list: VBoxContainer
var _own_pawns: Control
var _offers_row: HBoxContainer
var _icon_cache: Dictionary = {}
var _group_cache: Dictionary = {}

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 110

func _ready() -> void:
	add_child(TableSurface.felt())
	_build()
	refresh()

func _me() -> int:
	return CardManager.party_of(multiplayer.get_unique_id())

# --- Kurulum ------------------------------------------------------------------

func _build() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	column.add_child(_build_top())
	var upper := HBoxContainer.new()
	upper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	upper.add_theme_constant_override("separation", 16)
	column.add_child(upper)
	var cabinet := _board(14, 16)
	cabinet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upper.add_child(cabinet)
	_cabinet_box = VBoxContainer.new()
	_cabinet_box.add_theme_constant_override("separation", 10)
	cabinet.add_child(_cabinet_box)
	upper.add_child(_build_parties())
	column.add_child(_build_offers())

func _build_top() -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 52
	row.add_theme_constant_override("separation", 14)
	var seal := PresidentSeal.make(48, "", PresidentSeal.GOLD, null)
	seal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(seal)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", -4)
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(texts)
	var title := UiTheme.mono_label(L.t("Başkanlık Protokolü"), 32, CREAM, true)
	title.add_theme_color_override("font_shadow_color", FELT_INK)
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 3)
	texts.add_child(title)
	_subtitle = _small("", Color("D8EFE2"), 13)
	texts.add_child(_subtitle)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	_vote_button = Button.new()
	_vote_button.text = L.t("MECLİSTE OYLAMA · OY VER")
	_vote_button.focus_mode = Control.FOCUS_NONE
	_vote_button.custom_minimum_size = Vector2(250, 40)
	_vote_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_vote_button.add_theme_font_size_override("font_size", 15)
	UiSkin.skin_color_button(_vote_button, UiTheme.GOLD)
	_vote_button.tooltip_text = L.t("Protokol ekranını kapatıp meclis oylamasına geç; taslağın kaybolmaz.")
	_vote_button.pressed.connect(func(): closed.emit())
	_vote_button.visible = false
	row.add_child(_vote_button)
	var close := Button.new()
	close.text = L.t("Kapat")
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(110, 40)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.add_theme_font_size_override("font_size", 16)
	UiSkin.skin_color_button(close, UiTheme.TEAL)
	close.pressed.connect(func(): closed.emit())
	row.add_child(close)
	var menu_gap := Control.new()
	menu_gap.custom_minimum_size.x = 120
	row.add_child(menu_gap)
	return row

func _build_parties() -> Control:
	var board := _board(14, 16)
	board.custom_minimum_size.x = 520
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	board.add_child(box)
	box.add_child(_section(L.t("Partiler"), L.t("dokun: teklif hazırla")))
	var own := HBoxContainer.new()
	own.add_theme_constant_override("separation", 10)
	box.add_child(own)
	var own_label := _small(L.t("Sizin tabanınız"), UiTheme.TEXT_MUTED, 12)
	own_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	own_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	own_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	own.add_child(own_label)
	_own_pawns = GF.GroupPawns.new()
	own.add_child(_own_pawns)
	var own_gap := Control.new()
	own_gap.custom_minimum_size.x = 154
	own.add_child(own_gap)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)
	return board

func _build_offers() -> Control:
	var board := _board(12, 16)
	board.custom_minimum_size.y = 196
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	board.add_child(box)
	box.add_child(_section(L.t("Gelen teklifler"), L.t("kabul edersen başkan yardımcısı olursun, tabanının tamamı adaya gider")))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_offers_row = HBoxContainer.new()
	_offers_row.add_theme_constant_override("separation", 12)
	_offers_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(_offers_row)
	return board

# --- Tazeleme -----------------------------------------------------------------

func refresh() -> void:
	if _cabinet_box == null:
		return
	_group_cache.clear()
	_validate_draft()
	_subtitle.text = _status_text()
	_refresh_cabinet()
	_refresh_list()
	_refresh_offers()

## Mecliste oy bekleyen bir oylama var mı: "OY VER" düğmesi görünür.
func set_vote_alert(on: bool) -> void:
	if _vote_button != null:
		_vote_button.visible = on

func _status_text() -> String:
	if not CardManager.finalists.is_empty():
		return L.t("İkinci tur: %s - %s · bu turun sonunda sandık") % [CardManager._party_name(int(CardManager.finalists[0])), CardManager._party_name(int(CardManager.finalists[1]))]
	var parts: Array = []
	if CardManager.president != -1:
		parts.append(L.t("Başkan: %s") % CardManager._party_name(CardManager.president))
	if CardManager.presidential_ballot():
		parts.append(L.t("Başkanlık sandığı bu dönemin sonunda") if CardManager.election_this_round()
			else L.t("Sonraki başkanlık seçimi: %s") % GameRules.election_label(CardManager.next_election_round()))
	parts.append(L.t("protokoller SONRAKİ seçimin kabinesidir; seçimden sonra sıfırlanır"))
	return " · ".join(parts)

## Taslak hâlâ geçerli mi? (durum değişmiş olabilir)
func _validate_draft() -> void:
	var me := _me()
	if _target != -1 and not _can_target(_target):
		_target = -1
	var free := CardManager.protocol_free_posts(me)
	_draft = _draft.filter(func(p): return free.has(String(p)))
	if _target == -1:
		_draft.clear()

func _can_target(pid: int) -> bool:
	var me := _me()
	if CardManager.protocol_members(me).has(pid):
		return CardManager.candidate_block_reason(multiplayer.get_unique_id()) == "" and CardManager.protocol_owner_of(me) == -1
	return CardManager.protocol_offer_block_reason(multiplayer.get_unique_id(), pid, []) == ""

## KABİNE: kendi protokolün (düzenlenebilir) ya da ortağı olduğun protokol.
func _refresh_cabinet() -> void:
	_clear(_cabinet_box)
	var me := _me()
	var owner := CardManager.protocol_owner_of(me)
	var reason := CardManager.candidate_block_reason(multiplayer.get_unique_id())
	if owner != -1:
		_cabinet_box.add_child(_section(L.t("%s protokolündesin") % CardManager._party_name(owner), L.t("başkan yardımcısı adayısın")))
		_cabinet_box.add_child(_bloc_line(owner))
		_cabinet_box.add_child(_post_grid(owner, false))
		var leave := Button.new()
		leave.text = L.t("Protokolden çekil")
		leave.focus_mode = Control.FOCUS_NONE
		leave.custom_minimum_size = Vector2(220, 40)
		leave.size_flags_horizontal = Control.SIZE_SHRINK_END
		leave.add_theme_font_size_override("font_size", 15)
		leave.disabled = not CardManager.can_leave_protocol(multiplayer.get_unique_id())
		UiSkin.skin_color_button(leave, UiTheme.RED_DARK)
		leave.pressed.connect(func(): CardManager.protocol_action("leave"))
		_cabinet_box.add_child(leave)
		_cabinet_box.add_child(_note(L.t("Çekilirsen makamların protokol sahibine döner. Protokol sonraki seçim içindir: çekilmek görevdeki hükümetten ayrılmak değildir.")))
		return
	_cabinet_box.add_child(_section(L.t("Kabinen"), L.t("başkan adayısın") if CardManager.candidates().has(me) else ""))
	_cabinet_box.add_child(_bloc_line(me))
	_cabinet_box.add_child(_post_grid(me, reason == ""))
	_cabinet_box.add_child(_draft_bar())
	if reason != "":
		_cabinet_box.add_child(_note(reason))
	else:
		_cabinet_box.add_child(_note(L.t("Ortaklara verdiğin makamları geri alamazsın; yalnız elindeki makamları ortaklara ya da yeni partilere verebilirsin.")))

func _bloc_line(owner: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var members := CardManager.protocol_members(owner)
	for pid in [owner] + members.keys():
		var pawn := PartyBadge.build(PartyManager.data_of(int(pid)), Vector2(26, 26), 64)
		pawn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pawn)
	var label := _small(L.t("Protokol gücü %s · %d ortak") % [VoterGroups.percent_text(CardManager.protocol_bloc_share(owner)), members.size()], UiTheme.TEXT, 14)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	var points := 0
	for post in CardManager.protocol_cabinet(owner):
		if int(CardManager.protocol_cabinet(owner)[post]) == owner:
			points += GovernmentPresets.post_points(String(post))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var mine := _small(L.t("kazanırsa %s: +%d / tur") % [CardManager._party_name(owner), points], UiTheme.GOLD_DIM, 13)
	mine.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(mine)
	return row

## Makam kartları (2 sıra × 5).
func _post_grid(owner: int, editable: bool) -> Control:
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var cabinet := CardManager.protocol_cabinet(owner)
	var offers := CardManager.protocol_offers(owner)
	var offered := {}
	for pid in offers:
		for post in offers[pid]:
			offered[String(post)] = int(pid)
	for post_id in GovernmentPresets.post_ids():
		var holder := int(cabinet.get(post_id, owner))
		var state := "own"
		if post_id == GovernmentPresets.POST_PM:
			state = "head"
		elif holder != owner:
			state = "member"
		elif offered.has(post_id):
			state = "offer"
			holder = int(offered[post_id])
		elif _draft.has(post_id) and editable:
			state = "draft"
			holder = _target
		grid.add_child(_post_card(post_id, holder, state, editable and (state == "own" or state == "draft") and _target != -1, owner == _me()))
	return grid

func _post_card(post_id: String, holder: int, state: String, clickable: bool, mine: bool = true) -> Control:
	var color := _party_color(holder)
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.clip_contents = true
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(1, 104)
	var face := BoardBox.new()
	face.set_radius(12)
	match state:
		"head":
			face.fill = Color("FFF4D6")
			face.rings = [[0.0, 3.0, UiTheme.GOLD]]
			face.lips = [[4.0, UiTheme.GOLD_DIM]]
		"draft":
			face.fill = color.lerp(UiTheme.PANEL_DARK, 0.75)
			face.rings = [[0.0, 3.0, UiTheme.GOLD]]
			face.lips = [[4.0, UiTheme.GOLD_DIM]]
		"offer":
			face.fill = UiTheme.PANEL_DARK.lerp(UiTheme.SLOT, 0.5)
			face.rings = [[0.0, 2.0, color.lerp(UiTheme.SLOT, 0.4)]]
			face.lips = [[4.0, UiTheme.CARD_LIP]]
		"member":
			face.fill = color.lerp(UiTheme.PANEL_DARK, 0.82)
			face.rings = [[0.0, 2.0, color]]
			face.lips = [[4.0, color.darkened(0.35)]]
		_:
			face.fill = UiTheme.PANEL_DARK
			face.rings = [[0.0, 2.0, UiTheme.PANEL_LIGHT]]
			face.lips = [[4.0, UiTheme.CARD_LIP]]
	for s in ["normal", "focus", "disabled"]:
		button.add_theme_stylebox_override(s, face)
	var hover := face.copy()
	hover.fill = face.fill.lightened(0.25 if clickable else 0.0)
	button.add_theme_stylebox_override("hover", hover)
	var pressed := face.copy()
	pressed.offset_y = 2 if clickable else 0
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("hover_pressed", pressed)
	if clickable:
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_on_post_pressed.bind(post_id))
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 4
	box.offset_right = -4
	box.offset_top = 7
	box.offset_bottom = -6
	box.add_theme_constant_override("separation", 2)
	button.add_child(box)
	var top := HBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	top.add_child(_icon(post_id, 20, UiTheme.GOLD_DIM if state == "head" else UiTheme.TEAL, 2.2))
	if state == "member":
		top.add_child(_icon("lock", 14, UiTheme.TEXT_MUTED, 2.4))
	var title_text: String = L.t("Başkan") if state == "head" else L.t(String(GF.SHORT_TITLES.get(post_id, GovernmentPresets.post_title(post_id))))
	var title := UiTheme.mono_label(title_text, 12, UiTheme.TEXT, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.custom_minimum_size.x = 1
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(title)
	var pawn := PartyBadge.build(PartyManager.data_of(holder), Vector2(28, 28), 64)
	pawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pawn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pawn.modulate.a = 0.55 if state == "offer" else 1.0
	box.add_child(pawn)
	var captions := {"head": "+%d" % GovernmentPresets.PRESIDENT_POINTS, "own": L.t("elinde"), "member": L.t("ortakta"),
		"offer": L.t("teklifte"), "draft": L.t("teklife ekli")}
	var caption := String(captions[state]) if mine or state != "own" else L.t("sahibinde")
	var tag := _small(caption, UiTheme.GOLD_DIM if state in ["head", "draft"] else UiTheme.TEXT_MUTED, 11)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tag)
	return button

## Teklif çubuğu: hedef parti, seçilen makamlar, puanı ve gönder / vazgeç.
func _draft_bar() -> Control:
	var panel := PanelContainer.new()
	var style := BoardBox.new()
	style.fill = UiTheme.PANEL_DARK
	style.set_radius(12)
	style.rings = [[0.0, 2.0, UiTheme.GOLD if _target != -1 else UiTheme.PANEL_LIGHT]]
	style.content_margin_left = 12
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	if _target == -1:
		var hint := _small(L.t("Teklif için sağdaki listeden bir parti seç, sonra vermek istediğin bakanlıklara dokun."), UiTheme.TEXT_MUTED, 13)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(hint)
		return panel
	var member := CardManager.protocol_members(_me()).has(_target)
	var pawn := PartyBadge.build(PartyManager.data_of(_target), Vector2(30, 30), 64)
	pawn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pawn)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", -2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	var name_label := UiTheme.mono_label(CardManager._party_name(_target), 15, UiTheme.TEXT, true)
	name_label.clip_text = true
	name_label.custom_minimum_size.x = 1
	texts.add_child(name_label)
	var points := _draft.size() + (0 if member else GovernmentPresets.DEPUTY_PM_POINTS)
	var detail := L.t("%d bakanlık seçili") % _draft.size() if member \
		else L.t("başkan yardımcılığı + %d bakanlık · +%d / tur") % [_draft.size(), points]
	texts.add_child(_small(detail, UiTheme.TEXT_MUTED, 12))
	var cancel := Button.new()
	cancel.text = L.t("Vazgeç")
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.custom_minimum_size = Vector2(90, 38)
	UiSkin.skin_color_button(cancel, UiTheme.PANEL_LIGHT.darkened(0.25))
	cancel.pressed.connect(func():
		_target = -1
		_draft.clear()
		refresh())
	row.add_child(cancel)
	var send := Button.new()
	send.text = L.t("Makamları ver") if member else L.t("Teklif gönder")
	send.focus_mode = Control.FOCUS_NONE
	send.custom_minimum_size = Vector2(150, 38)
	send.add_theme_font_size_override("font_size", 16)
	send.disabled = CardManager.protocol_offer_block_reason(multiplayer.get_unique_id(), _target, _draft) != ""
	UiSkin.skin_color_button(send, UiTheme.GREEN_DARK)
	send.pressed.connect(_on_send_pressed)
	row.add_child(send)
	return panel

func _list_order() -> Array:
	var me := _me()
	var ids: Array = CardManager._group_profiles().keys().filter(func(p): return int(p) != me)
	ids.sort_custom(func(a, b): return CardManager.protocol_strength(int(a)) > CardManager.protocol_strength(int(b)))
	return ids

func _refresh_list() -> void:
	var me := _me()
	_own_pawns.totals = _groups_of(me)
	_own_pawns.queue_redraw()
	_clear(_list)
	for pid in _list_order():
		_list.add_child(_party_row(int(pid)))

## PARTİ SATIRI: pul, ad + yakınlık / durum, taban pulları, güç, durum etiketi.
func _party_row(pid: int) -> Control:
	var me := _me()
	var party: Dictionary = PartyManager.data_of(pid)
	var color := _party_color(pid)
	var owner_of := CardManager.protocol_owner_of(pid)
	var my_member := owner_of == me
	var offered := CardManager.protocol_offers(me).has(pid)
	var selectable := _can_target(pid)
	var row := Button.new()
	row.focus_mode = Control.FOCUS_NONE
	row.custom_minimum_size = Vector2(0, ROW_H)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var face := BoardBox.new()
	face.set_radius(12)
	if pid == _target:
		face.fill = color.lerp(UiTheme.PANEL_DARK, 0.78)
		face.rings = [[0.0, 3.0, UiTheme.GOLD]]
		face.lips = [[4.0, UiTheme.GOLD_DIM]]
	elif my_member:
		face.fill = color.lerp(UiTheme.PANEL_DARK, 0.82)
		face.rings = [[0.0, 3.0, color]]
		face.lips = [[4.0, color.darkened(0.35)]]
	else:
		face.fill = UiTheme.PANEL_DARK
		face.rings = [[0.0, 2.0, UiTheme.PANEL_LIGHT]]
		face.lips = [[4.0, UiTheme.CARD_LIP]]
	for s in ["normal", "focus", "disabled"]:
		row.add_theme_stylebox_override(s, face)
	var hover := face.copy()
	hover.fill = face.fill.lightened(0.3 if selectable else 0.0)
	row.add_theme_stylebox_override("hover", hover)
	var pressed := face.copy()
	pressed.offset_y = 2 if selectable else 0
	row.add_theme_stylebox_override("pressed", pressed)
	row.add_theme_stylebox_override("hover_pressed", pressed)
	if selectable:
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row.pressed.connect(_on_party_pressed.bind(pid))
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
	var name_label := UiTheme.mono_label(String(party.get("name", "?")), 15, UiTheme.TEXT, true)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.custom_minimum_size.x = 1
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(name_label)
	var sub := ""
	var sub_color := UiTheme.TEXT_MUTED
	if owner_of != -1 and owner_of != me:
		sub = L.t("%s protokolünde") % CardManager._party_name(owner_of)
	elif not CardManager.protocol_members(pid).is_empty():
		sub = L.t("aday · %d ortak") % CardManager.protocol_members(pid).size()
	else:
		var closeness := CardManager.group_closeness(me, pid)
		sub = L.t("yakınlık %s") % VoterGroups.percent_text(closeness * 100.0)
		sub_color = UiTheme.GREEN_DARK if closeness >= 0.66 else (UiTheme.GOLD_DIM if closeness >= 0.4 else UiTheme.CRISIS)
	var sub_label := _small(sub, sub_color, 11)
	sub_label.clip_text = true
	sub_label.custom_minimum_size.x = 1
	sub_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(sub_label)
	var pawns := GF.GroupPawns.new()
	pawns.totals = _groups_of(pid)
	pawns.mine = _groups_of(me)
	pawns.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	inner.add_child(pawns)
	var power := VBoxContainer.new()
	power.mouse_filter = Control.MOUSE_FILTER_IGNORE
	power.alignment = BoxContainer.ALIGNMENT_CENTER
	power.add_theme_constant_override("separation", -4)
	power.custom_minimum_size.x = 50
	inner.add_child(power)
	var value := UiTheme.mono_label(VoterGroups.percent_text(CardManager.protocol_strength(pid)), 17, UiTheme.TEXT, true)
	var unit := _small(L.t("güç"), UiTheme.TEXT_MUTED, 10)
	for label in [value, unit]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		power.add_child(label)
	var state_box := CenterContainer.new()
	state_box.custom_minimum_size.x = 96
	state_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(state_box)
	if offered:
		var cancel := Button.new()
		cancel.text = L.t("Geri çek")
		cancel.focus_mode = Control.FOCUS_NONE
		cancel.custom_minimum_size = Vector2(88, 30)
		cancel.add_theme_font_size_override("font_size", 13)
		cancel.tooltip_text = L.t("Teklif bekliyor")
		UiSkin.skin_color_button(cancel, UiTheme.GOLD_DIM)
		cancel.pressed.connect(func(): CardManager.protocol_action("cancel", pid))
		state_box.mouse_filter = Control.MOUSE_FILTER_PASS
		state_box.add_child(cancel)
	else:
		var tag: Label
		if my_member:
			tag = _tag(L.t("Bşk. Yrd."), UiTheme.GREEN_DARK, Color.WHITE)
		elif pid == CardManager.protocol_owner_of(me):
			tag = _tag(L.t("Adayın"), UiTheme.TEAL, Color.WHITE)
		elif pid == _target:
			tag = _tag(L.t("Seçili"), UiTheme.GOLD, UiTheme.TEXT_ON_GOLD)
		elif selectable:
			tag = _tag(L.t("Teklif et"), UiTheme.PANEL_LIGHT, UiTheme.TEXT_MUTED)
		else:
			tag = _tag(L.t("Kapalı"), UiTheme.SLOT, UiTheme.TEXT_DIM)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		state_box.add_child(tag)
	return row

## GELEN TEKLİFLER: kart kart.
func _refresh_offers() -> void:
	_clear(_offers_row)
	var me := _me()
	var offers := CardManager.protocol_offers_to(me)
	if offers.is_empty():
		var empty := _small(L.t("Henüz teklif yok. Sen de partilere teklif gönderebilirsin."), UiTheme.TEXT_MUTED, 13)
		empty.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_offers_row.add_child(empty)
		return
	for offer in offers:
		_offers_row.add_child(_offer_card(int(offer["owner"]), offer["posts"]))

func _offer_card(owner: int, posts: Array) -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(300, 0)
	var style := BoardBox.new()
	style.fill = Color("FBF6EA")
	style.set_radius(8)
	style.rings = [[0.0, 2.0, _party_color(owner)]]
	style.lips = [[3.0, UiTheme.CARD_LIP]]
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	head.add_child(PartyBadge.build(PartyManager.data_of(owner), Vector2(30, 30), 64))
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", -3)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(texts)
	texts.add_child(_small(L.t("TEKLİF"), UiTheme.TEXT_MUTED, 10))
	var name_label := UiTheme.mono_label(CardManager._party_name(owner), 15, UiTheme.TEXT, true)
	name_label.clip_text = true
	name_label.custom_minimum_size.x = 1
	texts.add_child(name_label)
	var power := _small(L.t("protokol gücü %s") % VoterGroups.percent_text(CardManager.protocol_bloc_share(owner)), UiTheme.TEXT_MUTED, 11)
	power.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(power)
	var titles: Array = [L.t("Başkan yardımcılığı")]
	for post in posts:
		titles.append(L.t(String(GF.SHORT_TITLES.get(String(post), GovernmentPresets.post_title(String(post))))))
	var list := _small(" · ".join(titles), UiTheme.TEXT, 12)
	list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.custom_minimum_size = Vector2(276, 0)
	box.add_child(list)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	box.add_child(foot)
	var points := UiTheme.mono_label(L.t("+%d / tur") % (GovernmentPresets.DEPUTY_PM_POINTS + posts.size()), 18, UiTheme.GOLD_DIM, true)
	points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	points.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(points)
	var reason := CardManager.protocol_accept_block_reason(multiplayer.get_unique_id(), owner)
	var decline := Button.new()
	decline.text = L.t("Reddet")
	decline.focus_mode = Control.FOCUS_NONE
	decline.custom_minimum_size = Vector2(84, 34)
	decline.disabled = CardManager.candidate_block_reason(multiplayer.get_unique_id()) != ""
	UiSkin.skin_color_button(decline, UiTheme.RED_DARK)
	decline.pressed.connect(func(): CardManager.protocol_action("decline", owner))
	foot.add_child(decline)
	var accept := Button.new()
	accept.text = L.t("Kabul et")
	accept.focus_mode = Control.FOCUS_NONE
	accept.custom_minimum_size = Vector2(96, 34)
	accept.disabled = reason != ""
	accept.tooltip_text = reason
	UiSkin.skin_color_button(accept, UiTheme.GREEN_DARK)
	accept.pressed.connect(func(): CardManager.protocol_action("accept", owner))
	foot.add_child(accept)
	if reason != "":
		var why := _small(reason, UiTheme.CRISIS, 11)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.custom_minimum_size = Vector2(276, 0)
		box.add_child(why)
	return panel

# --- Etkileşim ------------------------------------------------------------------

func _on_party_pressed(pid: int) -> void:
	if _target == pid:
		_target = -1
		_draft.clear()
	else:
		_target = pid
		_draft.clear()
	refresh()

func _on_post_pressed(post_id: String) -> void:
	if _target == -1:
		return
	if _draft.has(post_id):
		_draft.erase(post_id)
	else:
		_draft.append(post_id)
	refresh()

func _on_send_pressed() -> void:
	if _target == -1:
		return
	CardManager.protocol_action("offer", _target, _draft.duplicate())
	_target = -1
	_draft.clear()
	refresh()

# --- Parçalar -------------------------------------------------------------------

func _groups_of(pid: int) -> Dictionary:
	if not _group_cache.has(pid):
		_group_cache[pid] = CardManager.voter_group_totals(pid)
	return _group_cache[pid]

func _party_color(pid: int) -> Color:
	return PartyManager.data_of(pid).get("bg_color", UiTheme.PANEL_LIGHT)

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
	label.clip_text = true
	label.custom_minimum_size.x = 1
	row.add_child(label)
	if note != "":
		var small := _small(note, MUTED2, 12)
		small.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(small)
	return row

func _note(text: String) -> Label:
	var label := _small(text, UiTheme.TEXT_MUTED, 12)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 1
	return label

func _small(text: String, color: Color, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTheme.body_black())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

func _tag(text: String, bg: Color, fg: Color) -> Label:
	var label := UiTheme.mono_label(text, 13, fg, true)
	var style := BoardBox.new()
	style.fill = bg
	style.set_radius(8)
	style.lips = [[2.0, bg.darkened(0.3)]]
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	label.add_theme_stylebox_override("normal", style)
	return label

const LOCK_PATH := '<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V8a4 4 0 018 0v3"/>'

func _icon(key: String, side: int, color: Color, stroke: float) -> TextureRect:
	var cache_key := "%s@%d@%.1f" % [key, side, stroke]
	if not _icon_cache.has(cache_key):
		var path := LOCK_PATH if key == "lock" else String(GF.ICON_PATHS.get(key, ""))
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="#ffffff" stroke-width="%.1f" stroke-linecap="round" stroke-linejoin="round">%s</svg>' % [stroke, path]
		# 0.0.386: ekranın gerçek piksel boyunda (bkz. SvgRaster.crisp).
		_icon_cache[cache_key] = SvgRaster.crisp("%s:%s" % [get_script().resource_path.get_file(), cache_key], svg, 24.0, side * 2.0, side)
	var rect := TextureRect.new()
	rect.texture = _icon_cache[cache_key]
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.custom_minimum_size = Vector2(side, side)
	rect.modulate = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return rect

func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
