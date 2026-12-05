class_name ParliamentFlow
extends Control
## MECLİS (0.0.366): MECLİS düğmesiyle açılan pencere. Sekme yok: bütün
## hamleler TEK SAYFADA sıra sıra (gensoru, grup yasası, vergi yasası,
## anayasa değişikliği, erken seçim). Yasaların kendi sayfası açılır; alt
## menüsü olmayan gensoru ve erken seçim bir kez daha onaylatılır. Sıra
## başkasındayken de açılır: her şeye bakılır, hamle yapılamaz.
## Hangi sekmenin kapandığı CardManager'dan okunur (otorite orada): pencereyi
## kapatmak hakkı yenilemez. Oylama başlayınca pencere çekilir, oylama ve
## gerekirse hükümet kurma bitince kendiliğinden geri gelir.
## YASA sekmesi seçenekleri (grup yasası / vergi / anayasa) aynı pencerede
## açılır: yasa tasarlama alanı law_host'a gömülüdür (bkz. GameScreen),
## "Geri" meclis sekmelerine döndürür.

signal law_tab_requested(tab: int)
signal toast_requested(text: String)

const WIDTH := 892.0
const STAGE_TITLES := {"censure": "GENSORU", "law": "YASA"}
const STAGE_COLORS := {"censure": Color("FF5D5D"), "law": Color("A46BFF")}
## Konsept A: meclis listesindeki hamlelerin simgeleri.
const ENTRY_ICONS := {"censure": "x", "group": "people", "tax": "coin", "constitution": "news", "early": "ballot"}
## Hamle satırlarının renkleri (0.0.366).
const GROUP_LAW_COLOR := Color("A46BFF")
const TAX_LAW_COLOR := Color("21B36B")
const CONSTITUTION_COLOR := Color("FFAA22")
const EARLY_COLOR := Color("4C8DFF")
const LAW_PAGE_TITLES := ["GRUP YASASI", "VERGİ YASASI", "ANAYASA DEĞİŞİKLİĞİ"]

## Oyuncu pencereyi açtı mı (oylama sonrası kendiliğinden geri gelsin diye).
var engaged := false
var _panel: PanelContainer
var _body: VBoxContainer
var _tabs_row: HBoxContainer
var _content: VBoxContainer
## Yasa sayfalarının kutusu (hiç silinmez).
var law_host: VBoxContainer
var law_pages: LawPages
var _tab := ""
var _law_page := false
var _shown_key := ""
var _dim: ColorRect
## 0.0.300: MECLİS düğmesi hiç sönmez. Yapılacak iş yokken (ya da sıra başkasındayken)
## pencere yine açılır; sekmeler ve seçenekler sönük, yalnız görüntülenir.
var _view_only := false
## Onay sayfası açık hamle ("censure" / "early"; "" = yok).
var _confirm := ""
## Açık yasa sayfası (0 grup, 1 vergi, 2 anayasa).
var _law_index := 0
## Bu sıra yapılabilir meclis hamlesi vardı (hepsi bitince pencere kapanır).
var _acting := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 115
	_dim = ColorRect.new()
	_dim.color = Color(0.114, 0.169, 0.31, 0.55)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	# 0.0.352: pencerenin dışına tıklamak meclisi kapatır.
	_dim.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			close_flow())
	add_child(_dim)
	_panel = PanelContainer.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	# Konsept A pencere: beyaz, köşe 26, altında 10 px düz gölge.
	var style := BoardBox.new()
	style.fill = UiTheme.PANEL
	style.set_radius(26.0)
	style.lips = [[10.0, UiTheme.DROP]]
	style.set_content_margin_all(24)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	_body.custom_minimum_size = Vector2(WIDTH, 0)
	_panel.add_child(_body)
	_tabs_row = HBoxContainer.new()
	_tabs_row.add_theme_constant_override("separation", 6)
	_body.add_child(_tabs_row)
	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", 10)
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(_content)
	law_host = VBoxContainer.new()
	law_host.add_theme_constant_override("separation", 6)
	law_host.hide()
	law_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(law_host)
	# 0.0.366 (konsept B): yasa sayfaları kendi bileşeninde.
	law_pages = LawPages.new()
	law_pages.reason_for = _reason_for
	law_pages.submitted.connect(leave_law_page)
	law_pages.toast_requested.connect(func(text: String): toast_requested.emit(text))
	law_host.add_child(law_pages)
	hide()

## MECLİS düğmesi: tek sayfalık hamle listesiyle açılır (0.0.366). Sıra
## başkasındayken de açılır; liste ve yasa sayfaları görüntülenir, hamle yapılamaz.
func open_flow() -> void:
	engaged = true
	_tab = "list"
	_law_page = false
	_confirm = ""
	_shown_key = ""
	refresh()

func close_flow() -> void:
	engaged = false
	_law_page = false
	_confirm = ""
	hide()

## Yasa sayfası (0 grup, 1 vergi, 2 anayasa) aynı pencerede açılır.
func open_law_page(tab: int) -> void:
	engaged = true
	_tab = "law"
	_law_index = tab
	_law_page = true
	_confirm = ""
	_shown_key = ""
	law_pages.open(tab)
	refresh()
	law_tab_requested.emit(tab)
	relayout()

## Yasa sayfasından hamle listesine dönüş (geri ya da teklif sunuldu).
func leave_law_page() -> void:
	if not _law_page:
		return
	_law_page = false
	_tab = "list"
	_shown_key = ""
	refresh()

## Gömülü yasa alanı boyut değiştirdi: pencere yeniden ortalanır.
func relayout() -> void:
	_place()
	_place.call_deferred()

## Durum değişti: sayfa yeniden çizilir; oylama sırasında gizlenir.
func refresh() -> void:
	var me := multiplayer.get_unique_id()
	if not engaged:
		hide()
		return
	if CardManager.is_turn_blocked():
		# Oylama / hükümet kurma sürüyor: pencere çekilir, sonra geri gelir.
		hide()
		_law_page = false
		_confirm = ""
		if CardManager.current_turn_peer_id() != me:
			engaged = false
		return
	var acting := CardManager.can_act() and _any_open(me)
	if _acting and not acting and CardManager.is_my_turn():
		# Bu turun meclis işlerinin hepsi yapıldı.
		_acting = false
		engaged = false
		_law_page = false
		_confirm = ""
		hide()
		toast_requested.emit(L.t("Meclis işleri bu tur için tamam."))
		return
	_acting = acting
	_view_only = not acting
	# Onay beklenen hamle artık yapılamıyorsa listeye dönülür.
	if _confirm != "" and _reason_for(_confirm) != "":
		_confirm = ""
	var key := "%s|%s|%d|%s|%s|%d|%d" % [_tab, _law_page, _law_index, _confirm, _view_only,
		CardManager.current_turn_peer_id(), CardManager.round_number]
	for entry in _entries(me):
		key += "|" + String(entry["reason"])
	var was_visible := visible
	show()
	if key == _shown_key and was_visible:
		return
	_shown_key = key
	_build()
	if not was_visible:
		_animate_in.call_deferred("")

func _first_open(me: int) -> String:
	for stage in CardManager.PARL_STAGES:
		if CardManager.parliament_stage_available(me, String(stage)):
			return String(stage)
	return ""

func _any_open(me: int) -> bool:
	return _first_open(me) != ""

# --- Hamleler ---------------------------------------------------------------------

## Meclis hamleleri sırasıyla. kind "page": kendi yasa sayfası açılır (sıra
## başkasındayken de bakılabilir); kind "confirm": alt menüsü yok, onaylatılır.
## reason: "" = şu an yapılabilir, değilse neden.
func _entries(me: int) -> Array:
	return [
		{"id": "censure", "title": L.t("GENSORU"), "kind": "confirm", "color": STAGE_COLORS["censure"],
			"cost": GameRules.CENSURE_FUNDS_COST,
			"text": L.t("Hükümeti düşürmek için oylama iste. EVET diyenler çoğunluktaysa hükümet düşer.")},
		{"id": "group", "title": L.t("GRUP YASASI"), "kind": "page", "page": 0, "color": GROUP_LAW_COLOR,
			"cost": GameRules.LAW_FUNDS_COST,
			"text": L.t("Bir seçmen grubu için yasa: o grup sana ısınır, karşıtı soğur. Geçerse puan.")},
		{"id": "tax", "title": L.t("VERGİ YASASI"), "kind": "page", "page": 1, "color": TAX_LAW_COLOR,
			"cost": GameRules.LAW_FUNDS_COST,
			"text": L.t("Vergi kademesini değiştir: hazineyi ve seçmenin ruh hâlini etkiler.")},
		{"id": "constitution", "title": L.t("ANAYASA DEĞİŞİKLİĞİ"), "kind": "page", "page": 2, "color": CONSTITUTION_COLOR,
			"cost": 0,
			"text": L.t("Baraj, seçim sıklığı, sayım yöntemi ve vekil sayısı. Üçte iki çoğunluk gerekir.")},
		{"id": "early", "title": L.t("ERKEN SEÇİM ÖNERGESİ"), "kind": "confirm", "color": EARLY_COLOR,
			"cost": GameRules.EARLY_ELECTION_FUNDS_COST,
			"text": L.t("Kabul edilirse bu dönemin sonunda sandık kurulur.")},
	].filter(func(entry: Dictionary): return entry["id"] != "censure" or (CardManager.president == -1 and CardManager.finalists.is_empty())).map(func(entry: Dictionary) -> Dictionary:
		entry["reason"] = _reason_for(String(entry["id"]))
		return entry)

## Hamle neden yapılamıyor ("" = yapılabilir).
func _reason_for(id: String) -> String:
	var me := multiplayer.get_unique_id()
	match id:
		"censure":
			if CardManager.can_censure(me):
				return ""
		"group":
			if CardManager.can_propose_law(me, CardPresets.law_type(String(VoterGroups.stacked_order(2)[0]))):
				return ""
		"tax":
			if CardManager.can_propose_tax_law(me):
				return ""
		"constitution":
			if CardManager.can_propose_constitution(me):
				return ""
		"early":
			if CardManager.can_early_election(me):
				return ""
	if CardManager.game_finished:
		return L.t("Oyun bitti.")
	if not CardManager.is_my_turn():
		return L.t("Sıra sende değil.")
	if CardManager.last_seats.is_empty():
		return L.t("İlk seçimden sonra açılır.")
	if CardManager.is_party_member(me):
		return L.t("Partinin genel başkanı yürütür.")
	if not CardManager.has_seats(me):
		return L.t("Mecliste vekilin yok.")
	var cost := 0.0
	match id:
		"censure":
			if CardManager.parliament_closed_stages(me).has("censure"):
				return L.t("Bu tur gensoru verdin.")
			if CardManager.is_government_party(me):
				return L.t("Hükümet partisi gensoru veremez.")
			if not GovernmentManager.has_government():
				return L.t("Kurulmuş bir hükümet yok.")
			cost = GameRules.CENSURE_FUNDS_COST
		"group":
			if CardManager.has_proposed_law_this_round(me, "group"):
				return L.t("Partin bu dönem grup yasası sundu.")
			cost = GameRules.LAW_FUNDS_COST
		"tax":
			return CardManager.tax_law_block_reason(me)
		"constitution":
			if CardManager.has_proposed_law_this_round(me, "constitution"):
				return L.t("Partin bu dönem anayasa değişikliği sundu.")
		"early":
			if CardManager.early_election_pending:
				return L.t("Erken seçim kararı zaten alındı.")
			if CardManager.early_request_used(me):
				return L.t("Bu seçim döneminde önerge verdin.")
			if CardManager.election_this_round():
				return L.t("Seçim zaten bu turun sonunda.")
			cost = GameRules.EARLY_ELECTION_FUNDS_COST
	if not GovernmentManager.can_submit_law():
		return L.t("Mecliste başka bir oylama sürüyor.")
	if cost > 0.0 and CardManager.funds_of(me) < cost:
		return L.t("Parti kasası yetmiyor (%s gerekir).") % GameRules.cost_text(cost)
	return L.t("Şu an yapılamaz.")

func _on_entry_pressed(entry: Dictionary) -> void:
	if String(entry["kind"]) == "page":
		open_law_page(int(entry["page"]))
		return
	var reason := String(entry["reason"])
	if reason != "":
		toast_requested.emit(reason)
		return
	_confirm = String(entry["id"])
	_shown_key = ""
	refresh()
	if _confirm == "censure":
		_censure_flash()

func _on_confirmed(id: String) -> void:
	_confirm = ""
	_shown_key = ""
	match id:
		"censure":
			CardManager.censure()
		"early":
			CardManager.early_election()
	refresh()

# --- Çizim ------------------------------------------------------------------------

func _clear(box: Control) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

func _build() -> void:
	var me := multiplayer.get_unique_id()
	_clear(_tabs_row)
	_tabs_row.hide()
	_clear(_content)
	law_host.visible = _law_page
	_content.size_flags_vertical = Control.SIZE_FILL if _law_page else Control.SIZE_EXPAND_FILL
	if _law_page:
		_content.add_child(_header(L.t(String(LAW_PAGE_TITLES[clampi(_law_index, 0, 2)])), true))
		law_pages.rebuild()
	elif _confirm != "":
		_build_confirm(_confirm)
	else:
		_content.add_child(_header(L.t("MECLİS"), false))
		if _view_only:
			_content.add_child(_notice(_reason_for("censure") if not CardManager.is_my_turn() or CardManager.game_finished
				else L.t("Bu tur yapılabilecek meclis hamlesi yok. Yine de yasalara bakabilirsin.")))
		var list := VBoxContainer.new()
		list.add_theme_constant_override("separation", 6)
		_content.add_child(list)
		for entry in _entries(me):
			list.add_child(_entry_row(entry))
		var filler := Control.new()
		filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
		filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_content.add_child(filler)
		var away := Button.new()
		away.text = L.t("Haritaya dön")
		away.focus_mode = Control.FOCUS_NONE
		away.custom_minimum_size = Vector2(170, 44)
		away.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		UiSkin.skin_button(away)
		away.pressed.connect(close_flow)
		_content.add_child(away)
	relayout()

## Sayfa başlığı: solda (yasa sayfasında) "‹ Meclis", ortada başlık.
func _header(title: String, back: bool) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	if back:
		# Konsept A: ‹ Meclis (açık mavi) ve VERGİ / GRUP / ANAYASA hapları.
		var button := Button.new()
		button.text = L.t("Meclis")
		button.icon = UiIcons.texture("chevL", 36, 2.8)
		button.add_theme_constant_override("icon_max_width", 18)
		button.add_theme_constant_override("h_separation", 8)
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(0, 40)
		button.add_theme_font_override("font", UiTheme.mono(true))
		button.add_theme_font_size_override("font_size", 15)
		_flat_button(button, UiTheme.ROW, UiTheme.INK, 14)
		button.pressed.connect(leave_law_page)
		row.add_child(button)
		var tabs := HBoxContainer.new()
		tabs.add_theme_constant_override("separation", 6)
		tabs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tabs)
		for index in [1, 0, 2]:
			var tab := Button.new()
			tab.text = [L.t("GRUP"), L.t("VERGİ"), L.t("ANAYASA")][index]
			tab.focus_mode = Control.FOCUS_NONE
			tab.custom_minimum_size = Vector2(0, 30)
			tab.add_theme_font_override("font", UiTheme.mono(true))
			tab.add_theme_font_size_override("font_size", 12)
			var on: bool = index == _law_index
			_flat_button(tab, UiTheme.INK if on else UiTheme.PANEL_LIGHT, UiTheme.INK_TEXT if on else UiTheme.TEXT_MUTED, 99)
			tab.pressed.connect(func(): open_law_page(index))
			tabs.add_child(tab)
	var label := Label.new()
	label.text = title
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if back else HORIZONTAL_ALIGNMENT_LEFT
	label.add_theme_font_override("font", UiTheme.mono(true))
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", UiTheme.INK)
	row.add_child(label)
	if not back:
		var sub := Label.new()
		sub.text = L.t("bakmak serbest · hamle sırayla") if _view_only else L.t("sıra sende · bir hamle seç")
		sub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 13)
		sub.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		row.add_child(sub)
	return box

## Düz (gölgesiz) hap / kutu düğme: zemin, yazı ve simge rengi.
static func _flat_button(button: Button, bg: Color, ink: Color, radius: int) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := UiSkin.flat(bg.darkened(0.05) if state == "hover" else bg, radius)
		box.content_margin_left = 14
		box.content_margin_right = 14
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		button.add_theme_stylebox_override(state, box)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for prop in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color",
			"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		button.add_theme_color_override(prop, ink)

## Sönük uyarı şeridi (neden yapılamadığı).
func _notice(text: String) -> Control:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = UiTheme.SLOT
	style.set_corner_radius_all(6)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED2)
	panel.add_child(label)
	return panel

## Bir hamle satırı: solda renk şeridi, başlık ve açıklama, sağda durum.
func _entry_row(entry: Dictionary) -> Button:
	var ok := String(entry["reason"]) == ""
	var color: Color = entry["color"]
	var page := String(entry["kind"]) == "page"
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 66)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.set_meta("entry_id", String(entry["id"]))
	_flat_button(button, UiTheme.ROW, UiTheme.INK, 14)
	button.pressed.connect(_on_entry_pressed.bind(entry))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 6
	row.offset_top = 6
	row.offset_right = -12
	row.offset_bottom = -9
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	# Konsept A: renkli yuvarlak köşeli simge karosu.
	var tile := PanelContainer.new()
	tile.add_theme_stylebox_override("panel", UiSkin.flat(color if ok or page else UiTheme.OFF, 12))
	tile.custom_minimum_size = Vector2(46, 46)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tile_icon := UiIcons.rect(String(ENTRY_ICONS.get(String(entry["id"]), "parl")), 24.0, Color.WHITE, 2.6)
	tile_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	tile.add_child(tile_icon)
	row.add_child(tile)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 2)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(texts)
	var title := Label.new()
	title.text = String(entry["title"])
	title.add_theme_font_override("font", UiTheme.mono(true))
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", UiTheme.INK if ok or page else UiTheme.OFF_TEXT)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(title)
	var text := Label.new()
	text.text = String(entry["text"]) if ok else String(entry["reason"])
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_font_size_override("font_size", 12)
	text.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(text)
	# Sağda durum: açık hamlede bedel ve ok; kapalıda "BAK" (sayfa) ya da "KAPALI".
	var tag := Label.new()
	if ok:
		var cost := float(entry["cost"])
		tag.text = (L.t("%s  ›") % GameRules.cost_text(cost)) if cost > 0.0 else L.t("AÇ  ›") if page else L.t("SEÇ  ›")
	else:
		tag.text = L.t("BAK  ›") if page else L.t("KAPALI")
	tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.size_flags_vertical = Control.SIZE_FILL
	tag.add_theme_font_override("font", UiTheme.mono(true))
	tag.add_theme_font_size_override("font_size", 14)
	tag.add_theme_color_override("font_color", UiTheme.INK if ok else UiTheme.OFF_TEXT)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(tag)
	return button

## ONAY (0.0.366): alt menüsü olmayan hamle (gensoru, erken seçim) bir kez daha sorulur.
func _build_confirm(id: String) -> void:
	var entry: Dictionary = {}
	for candidate in _entries(multiplayer.get_unique_id()):
		if String(candidate["id"]) == id:
			entry = candidate
	var color: Color = entry["color"]
	var title := Label.new()
	title.text = String(entry["title"])
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", UiTheme.mono(true))
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", color.darkened(0.15))
	_content.add_child(title)
	_content.add_child(UiTheme.rule(UiTheme.EDGE))
	var lines: Array = []
	if id == "censure":
		lines = [L.t("Hükümeti düşürmek için meclisten oylama istiyorsun."),
			L.t("EVET diyen vekiller HAYIR diyenlerden fazlaysa hükümet düşer ve yeni hükümet kurulur."),
			L.t("Reddedilirse küçük bir itibar kaybı yaşarsın.")]
	else:
		lines = [L.t("Meclise erken seçim önergesi veriyorsun."),
			L.t("Kabul edilirse bu dönemin sonunda sandık kurulur."),
			L.t("Önerge her seçim döneminde bir kez verilebilir.")]
	for i in lines.size():
		_explain(String(lines[i]), UiTheme.TEXT if i < 2 else UiTheme.TEXT_MUTED)
	var cost := float(entry["cost"])
	_explain(L.t("Bedel: %s") % GameRules.cost_text(cost) if cost > 0.0 else L.t("Bedelsiz"), UiTheme.TEXT_MUTED)
	var filler := Control.new()
	filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
	filler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(filler)
	var question := Label.new()
	question.text = L.t("Emin misin?")
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.add_theme_font_override("font", UiTheme.mono(true))
	question.add_theme_font_size_override("font_size", 18)
	question.add_theme_color_override("font_color", UiTheme.TEXT)
	_content.add_child(question)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_content.add_child(row)
	var cancel := Button.new()
	cancel.text = L.t("VAZGEÇ")
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.custom_minimum_size = Vector2(0, 52)
	cancel.add_theme_font_override("font", UiTheme.mono(true))
	cancel.add_theme_font_size_override("font_size", 16)
	UiSkin.skin_button(cancel)
	cancel.pressed.connect(func():
		_confirm = ""
		_shown_key = ""
		refresh())
	row.add_child(cancel)
	var ok := _big_button(L.t("GENSORU VER") if id == "censure" else L.t("ÖNERGEYİ VER"), color, _on_confirmed.bind(id))
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.custom_minimum_size = Vector2(0, 52)
	row.add_child(ok)

func _explain(text: String, color: Color = UiTheme.TEXT) -> void:
	_content.add_child(explain_label(text, color))

func _big_button(text: String, color: Color, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 56)
	button.add_theme_font_override("font", UiTheme.mono(true))
	button.add_theme_font_size_override("font_size", 17)
	UiSkin.skin_color_button(button, color)
	button.pressed.connect(action)
	return button

## SEKİZ SEÇMEN GRUBU DÜĞMESİ (iki sütun): grup yasası ekranı. Düğmeye
## basmak yasayı sunar.
static func group_grid(on_pick: Callable, available: Callable = func(_group: String) -> bool: return true) -> GridContainer:
	var crisis := CardManager.crisis_group()
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	# Karşıt gruplar üst üste (0.0.301).
	for group in VoterGroups.stacked_order(2):
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, 48)
		button.disabled = not bool(available.call(group))
		UiSkin.skin_color_button(button, VoterGroups.color(group).darkened(0.35))
		# Simge + grup adı (gündemdeki krizse "· kriz").
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 10
		row.add_theme_constant_override("separation", 8)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(row)
		var icon := VoterGroupIcon.make(group, 26.0)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		var label := Label.new()
		label.text = VoterGroups.title(group) + (L.t("  · kriz") if group == crisis else "")
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.size_flags_vertical = Control.SIZE_EXPAND_FILL
		label.add_theme_font_override("font", UiTheme.mono(true))
		label.add_theme_font_size_override("font_size", 14)
		# Renkli düğmelerdeki gibi beyaz yazı, altında sert gölge.
		label.add_theme_color_override("font_color", UiTheme.ON_COLOR)
		UiSkin._text_shadow(label, true)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(label)
		button.pressed.connect(func(): on_pick.call(group))
		grid.add_child(button)
		# HEDEF YARDIMCISI (0.0.334): hedef grubun düğmesinde sıra yılanı.
		if TargetHelper.has(group):
			TargetHelper.attach_snake(button, group)
	return grid

## Meclis penceresindeki açıklama satırı (yasa sayfası da kullanır).
static func explain_label(text: String, color: Color = UiTheme.TEXT) -> Label:
	var label := PopupKit.note(text, color, WIDTH)
	label.add_theme_font_size_override("font_size", 14)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label

# --- Yerleşim ve animasyon --------------------------------------------------------

## SABİT BOY (0.0.260): sekmeler ve yasa sayfaları arasında pencere boyu
## değişmez. Boy, en büyük sayfaya göre bir kez ölçülür (FIXED_SIZE) ve
## ekrandan büyükse ekrana sığdırılır; içerik ondan büyükse pencere büyür.
const FIXED_SIZE := Vector2(940, 600)
var fixed_size := FIXED_SIZE

func _place() -> void:
	_panel.size = Vector2.ZERO
	_panel.reset_size()
	var view := get_viewport_rect().size
	var size := _panel.get_combined_minimum_size()
	size = Vector2(maxf(size.x, minf(fixed_size.x, view.x - 16.0)), maxf(size.y, minf(fixed_size.y, view.y - 16.0)))
	_panel.size = size
	_panel.pivot_offset = size * 0.5
	_panel.position = Vector2((view.x - size.x) * 0.5, clampf((view.y - size.y) * 0.5 - 40.0, 8.0, maxf(8.0, view.y - size.y - 8.0)))

## Gensoru onayı: kırmızı parlama (diğer hamlelerden güçlü).
func _censure_flash() -> void:
	AudioManager.play("censure_open")
	var flash := ColorRect.new()
	flash.color = Color(0.85, 0.1, 0.15, 0.55)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	move_child(flash, 1)
	var ft := create_tween()
	ft.tween_property(flash, "color:a", 0.0, 0.7)
	ft.tween_callback(flash.queue_free)

func _animate_in(_stage: String) -> void:
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.9, 0.9)
	_panel.modulate.a = 0.0
	var tw2 := create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw2.tween_property(_panel, "modulate:a", 1.0, 0.15)
