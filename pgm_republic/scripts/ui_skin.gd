class_name UiSkin
extends RefCounted
## Arayüzün GÖRÜNEN her yüzeyini (panel, düğme, oyuk, çerçeve) üreten yardımcı.
##
## 0.0.381 · KONSEPT A (ŞEKER): tamamen düz. Paneller beyaz, satırlar açık
## mavi, sekmeler hap; düğmeler tombul, altlarında düz yarı saydam gölge
## şeridi; basınca gömülür. Gradyan, parlama, kabartma, gölge yok.
# --- Temel yüzeyler (HTML konseptiyle birebir; ölçüler UiTheme.d ile) -------

## Yuvarlak köşeli düz yüzey.
static func flat(bg: Color, radius: int = UiTheme.RADIUS) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	box.corner_detail = 10
	return box

static func _bb(fill: Color, radius_px: float) -> BoardBox:
	var b := BoardBox.new()
	b.fill = fill
	b.set_radius(UiTheme.d(radius_px))
	return b

## ANA PANO (konsept A .panel): beyaz, büyük yuvarlak köşe, kenarsız, gölgesiz.
## border / thick / radius parametreleri eski çağrılar için durur.
static func board(bg: Color = UiTheme.PANEL, _border: Color = UiTheme.TEAL, _thick: int = 0,
		_radius: int = 0) -> BoardBox:
	var b := _bb(bg, 0)
	b.set_radius(UiTheme.RADIUS_PANEL)
	b.set_content_margin_all(10)
	return b

## BANT KUTUSU / KASA (konsept A .kasa): beyaz, yuvarlak.
static func plate(bg: Color = UiTheme.PANEL, _border: Color = UiTheme.TEAL) -> BoardBox:
	var b := _bb(bg, 0)
	b.set_radius(UiTheme.RADIUS_PANEL)
	b.set_content_margin_all(8)
	return b

## İÇ KART (konsept A .sec / .prow): açık mavi satır, kenarsız.
static func card(bg: Color = UiTheme.PANEL_DARK, _edge: Color = UiTheme.PANEL_LIGHT,
		_lip: Color = UiTheme.CARD_LIP, _lip_px: float = 4.0) -> BoardBox:
	var b := _bb(bg, 0)
	b.set_radius(UiTheme.RADIUS)
	b.set_content_margin_all(7)
	return b

## OYUK: yazı kutusu, çubuk yuvası (düz, açık mavi-gri).
static func groove(bg: Color = UiTheme.SLOT) -> BoardBox:
	var b := _bb(bg, 0)
	b.set_radius(UiTheme.RADIUS_S)
	b.set_content_margin_all(7)
	return b

## SEKME (konsept A .tab): dört köşe yuvarlak; pasif açık mavi, seçili lacivert.
static func tab_box(active: bool, state: String = "normal") -> BoardBox:
	var b := _bb(UiTheme.INK if active else UiTheme.PANEL_LIGHT, 0)
	b.set_radius(UiTheme.RADIUS)
	if state == "hover" and not active:
		b.fill = UiTheme.PANEL_LIGHT.darkened(0.04)
	b.content_margin_left = 8
	b.content_margin_right = 8
	b.content_margin_top = 4
	b.content_margin_bottom = 4
	return b

## TOMBUL DÜĞME (konsept A .act): düz renk gövde, altında düz, yarı saydam
## lacivert gölge şeridi (0 5px 0). Üstüne gelince açılır; basınca şeride gömülür.
const BUTTON_DROP := 5.0

static func button_box(color: Color, state: String = "normal") -> BoardBox:
	var face := color
	if state == "disabled":
		face = UiTheme.OFF
	var b := _bb(face, 0)
	b.set_radius(16)
	b.lips = [[BUTTON_DROP, UiTheme.DROP]]
	var pad := 8.0
	b.content_margin_left = 14
	b.content_margin_right = 14
	b.content_margin_top = pad
	b.content_margin_bottom = pad
	match state:
		"hover":
			b.fill = face.lightened(0.07)
		"pressed":
			var sink := 3.0
			b.offset_y = sink
			b.lips = [[BUTTON_DROP - sink, UiTheme.DROP]]
			b.content_margin_top = pad + sink
			b.content_margin_bottom = maxf(0.0, pad - sink)
	return b

## MENÜ DÜĞMESİ (konsept A: lacivert, altında düz gölge).
static func menu_box(state: String = "normal") -> BoardBox:
	return button_box(UiTheme.INK, state)

## KÜÇÜK DÜĞME (vergi kademesi vb.): düz, gölgesiz.
static func chip_box(color: Color, state: String = "normal") -> BoardBox:
	var b := _bb(color, 0)
	b.set_radius(UiTheme.RADIUS_S)
	if state == "hover":
		b.fill = color.lightened(0.06) if color.get_luminance() < 0.8 else color.darkened(0.04)
	elif state == "pressed":
		b.fill = color.darkened(0.06)
	b.content_margin_left = 8
	b.content_margin_right = 8
	b.content_margin_top = 2
	b.content_margin_bottom = 2
	return b

## Kaydırıcı topuzu: lacivert yuvarlak, beyaz halka (vektörden, keskin).
static var _knob: ImageTexture

static func knob_texture() -> Texture2D:
	if _knob == null:
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="26" height="26"><circle cx="13" cy="13" r="11" fill="#%s" stroke="#%s" stroke-width="3"/></svg>' % [
			UiTheme.INK.to_html(false), UiTheme.PANEL.to_html(false)]
		# 0.0.386: ekranın gerçek piksel boyunda (keskin topuz).
		_knob = SvgRaster.crisp("knob:%s" % UiTheme.INK.to_html(false), svg, 26.0, 26.0, 26.0)
	return _knob
## Hedef/seçim halkası: içi boş, kalın renkli kenar.
static func ring(color: Color, width: int = 3, radius: int = UiTheme.RADIUS) -> StyleBoxFlat:
	var box := flat(Color(0, 0, 0, 0), radius)
	box.draw_center = false
	box.border_color = color
	box.set_border_width_all(width)
	return box

## İnce çubuk yuvası.
static func track_box() -> BoardBox:
	var track := groove()
	track.set_radius(99)
	track.set_content_margin_all(2)
	return track

## Bir Panel/PanelContainer'a karton zemin uygular.
static func skin_panel(panel: Control) -> void:
	panel.add_theme_stylebox_override("panel", board())

## Nötr (krem) düğme: dört durum.
static func skin_button(button: Button) -> void:
	skin_color_button(button, UiTheme.PANEL_LIGHT)

## HAMLE SİMGELERİ (assets/icons/actions/<ad>.svg, beyaz; yazı rengine boyanır).
const ACTION_ICON_PATH := "res://assets/icons/actions/%s.svg"

## display: simgenin düğmede göründüğü boy (icon_max_width). 0.0.386: ekranın
## gerçek piksel boyunda (1:1) çizilir; düzende 48 px kalır.
static func action_icon(icon_name: String, display: float = 24.0) -> Texture2D:
	var path := ACTION_ICON_PATH % icon_name
	if icon_name == "" or not FileAccess.file_exists(path):
		return null
	return SvgRaster.crisp_file(path, 48.0, display)

## Simge yazının üstünde, ortada (hamle ve oy düğmeleri).
static func set_top_icon(button: Button, icon_name: String, size: int) -> void:
	var tex := action_icon(icon_name, size)
	if tex == null:
		return
	button.icon = tex
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.expand_icon = false
	button.add_theme_constant_override("icon_max_width", size)
	button.add_theme_constant_override("h_separation", 1)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tint_icon(button)

## Simge yazının solunda (geniş düğmeler).
static func set_side_icon(button: Button, icon_name: String, size: int) -> void:
	var tex := action_icon(icon_name, size)
	if tex == null:
		return
	button.icon = tex
	button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	button.add_theme_constant_override("icon_max_width", size)
	button.add_theme_constant_override("h_separation", 6)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_tint_icon(button)

## Simge yazıyla aynı renkte görünsün.
static func _tint_icon(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var font_key := "font_color" if state == "normal" else "font_%s_color" % state
		var c := button.get_theme_color(font_key) if button.has_theme_color_override(font_key) else button.get_theme_color("font_color")
		button.add_theme_color_override("icon_%s_color" % state, c)
	button.add_theme_color_override("icon_disabled_color", button.get_theme_color("font_disabled_color"))

## Açık renkli zeminde koyu, koyu zeminde beyaz yazı.
static func text_on(color: Color) -> Color:
	# Konsept A: turuncu (#ffaa22) üstünde beyaz, altın (#ffc53d) üstünde koyu yazı.
	if color.get_luminance() > 0.74:
		if color.s > 0.45:
			return UiTheme.TEXT_ON_GOLD
		# Koyu modda lacivert mürekkep açık renktir: üstündeki yazı koyu.
		return UiTheme.INK_TEXT if UiTheme.DARK else UiTheme.TEXT
	return UiTheme.ON_COLOR

## İSTENEN RENKTE tombul düğme (katıl, oy ver, hamle düğmeleri). Krem / açık
## renkli düğmelerde koyu yazı; renkli düğmelerde beyaz yazı ve altında sert
## yazı gölgesi (HTML: text-shadow 0 3px 0 rgba(0,0,0,.22)).
static func skin_color_button(button: Button, color: Color) -> void:
	button.set_meta("skin_color", color)
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, button_box(color, state))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover_pressed", button_box(color, "pressed"))
	var ink := text_on(color)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(key, ink)
	button.add_theme_color_override("font_disabled_color", UiTheme.TEXT_DIM)
	button.add_theme_font_override("font", UiTheme.mono(true))
	_text_shadow(button, ink == UiTheme.ON_COLOR)

## Renkli zemindeki beyaz yazının sert gölgesi.
static func _text_shadow(control: Control, on: bool, alpha: float = 0.22, px: float = 3.0) -> void:
	# Konsept A: düz tarz, yazı gölgesi yok.
	on = false
	if on:
		control.add_theme_color_override("font_shadow_color", Color(0, 0, 0, alpha))
		control.add_theme_constant_override("shadow_offset_x", 0)
		control.add_theme_constant_override("shadow_offset_y", maxi(1, int(round(UiTheme.d(px)))))
		control.add_theme_constant_override("shadow_outline_size", 0)
	else:
		control.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))

## Küçük düğme (vergi kademesi, çip boyu): ince kalınlık, gölgesiz. Renk
## skin_color_button'da verilen renktir.
static func compact(button: Button, pad_x: int = 6, _lip: int = 3) -> void:
	var color: Color = button.get_meta("skin_color", UiTheme.PANEL_LIGHT)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := chip_box(color, state)
		box.content_margin_left = pad_x
		box.content_margin_right = pad_x
		button.add_theme_stylebox_override(state, box)
	button.add_theme_stylebox_override("hover_pressed", chip_box(color, "pressed"))
	_text_shadow(button, false)

## SEKME düğmesi (VEKİL / PUAN, harita katmanları, sağ sütun sekmeleri):
## HTML .tab — pasif krem, seçili hardal; yazı PGM Display.
static func skin_tab(button: Button, active: bool, dim: bool = false) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, tab_box(active, state))
	button.add_theme_stylebox_override("hover_pressed", tab_box(active, "pressed"))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var ink := UiTheme.INK_TEXT if active else UiTheme.TAB_TEXT
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(key, ink)
	button.add_theme_color_override("font_disabled_color", Color(UiTheme.TAB_TEXT, 0.45))
	button.add_theme_font_override("font", UiTheme.mono(true))
	button.modulate.a = 0.45 if dim else 1.0
	_text_shadow(button, false)

## MENÜ düğmesi (deniz yeşili).
static func skin_menu_button(button: Button) -> void:
	for state in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(state, menu_box(state))
	button.add_theme_stylebox_override("hover_pressed", menu_box("pressed"))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(key, UiTheme.INK_TEXT)
	button.add_theme_font_override("font", UiTheme.mono(true))
	_text_shadow(button, true, 0.25, 2.0)
	# Konsept G: üç çizgili menü simgesi + "Menü".
	button.icon = UiIcons.texture("menu", 40, 2.6)
	button.add_theme_constant_override("icon_max_width", 20)
	button.add_theme_constant_override("h_separation", 8)
	for key in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		button.add_theme_color_override(key, UiTheme.INK_TEXT)

## Renkli bir "yüzey" (parti rengi, çizgi, dolgu): yuvarlak köşeli düz panel.
static func color_surface(color: Color) -> Panel:
	var rect := Panel.new()
	rect.add_theme_stylebox_override("panel", flat(color, 3))
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect

## KONTURLU İKON: ikonun arkasına aynı ikonun koyu kopyaları kaydırılarak
## çizilir (kalın dış çizgi). Mipmap'li LINEAR süzgeç.
static func outlined_icon(texture: Texture2D, size: float, outline: float = 2.0,
		tint: Color = Color.WHITE, outline_color: Color = UiTheme.INK) -> Control:
	var wrap := Control.new()
	wrap.custom_minimum_size = Vector2(size, size)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var offsets: Array[Vector2] = [
		Vector2(-outline, 0), Vector2(outline, 0), Vector2(0, -outline), Vector2(0, outline),
		Vector2(-outline, -outline), Vector2(outline, -outline),
		Vector2(-outline, outline), Vector2(outline, outline)]
	for offset in offsets:
		wrap.add_child(_icon_layer(texture, offset, outline_color))
	wrap.add_child(_icon_layer(texture, Vector2.ZERO, tint))
	return wrap

static func _icon_layer(texture: Texture2D, offset: Vector2, color: Color) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.modulate = color
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.offset_left = offset.x
	rect.offset_right = offset.x
	rect.offset_top = offset.y
	rect.offset_bottom = offset.y
	return rect

## Ekrana yayılan karton panel zemini (arka plan katmanı olarak eklenir).
static func panel_background() -> Panel:
	var rect := Panel.new()
	rect.add_theme_stylebox_override("panel", board())
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	return rect

## Ekranlardaki elle yazılmış StyleBoxFlat'ler bu kapıdan geçer: hepsi masa
## oyunu diline çevrilir (yuvarlak köşe, mürekkep kenar yerine deniz yeşili,
## sert gölge yerine karton kalınlığı, düğme durumlarında gömülme).
static func apply_style(control: Control, key: StringName, original: StyleBox) -> void:
	var shared: StyleBox = original
	if original is StyleBoxFlat:
		var flat_in := original as StyleBoxFlat
		var box := flat_in.duplicate() as StyleBoxFlat
		box.anti_aliasing = true
		box.corner_detail = 10
		var round_corners := flat_in.corner_radius_top_left < 40 and flat_in.corner_radius_bottom_right < 40
		if round_corners:
			var r := UiTheme.RADIUS_S if minf(control.custom_minimum_size.y, 999.0) < 30.0 else UiTheme.RADIUS
			box.corner_radius_top_left = maxi(flat_in.corner_radius_top_left, r)
			box.corner_radius_top_right = maxi(flat_in.corner_radius_top_right, r)
			box.corner_radius_bottom_left = maxi(flat_in.corner_radius_bottom_left, r)
			box.corner_radius_bottom_right = maxi(flat_in.corner_radius_bottom_right, r)
		# Konsept A: açık zeminde mürekkep kenar yok (düz yüzey).
		if (box.border_color.is_equal_approx(UiTheme.INK) or box.border_color.is_equal_approx(UiTheme.TEAL)) and box.bg_color.get_luminance() > 0.5 and box.draw_center:
			box.set_border_width_all(0)
		# Sert gölge (boyutsuz, kaydırılmış) düz yarı saydam gölge şeridine dönüşür.
		if flat_in.shadow_size == 0 and flat_in.shadow_offset != Vector2.ZERO:
			box.shadow_size = 1
			box.shadow_color = UiTheme.DROP
			box.shadow_offset = Vector2(0, maxf(flat_in.shadow_offset.y, 4.0))
		if flat_in.draw_center and flat_in.bg_color.a > 0.0 and (key == &"pressed" or key == &"hover_pressed"):
			box.bg_color = flat_in.bg_color.darkened(0.05)
		elif flat_in.draw_center and flat_in.bg_color.a > 0.0 and (key == &"hover" or key == &"focus"):
			box.bg_color = flat_in.bg_color.lightened(0.07)
		shared = box
	control.add_theme_stylebox_override(key, shared)

## Pasif hamleler de kalınlığını korur; yalnız gövde ve yazı söner.
## Button.disabled kullanılmaz: basınca engelin nedeni açıklanabilir.
static func skin_action_button(button: Button, color: Color, available: bool) -> void:
	# Reapplying identical styles reallocates BoardBoxes and invalidates layout.
	var skin_key := [color, available]
	if button.get_meta("action_skin_key", []) == skin_key:
		return
	button.set_meta("action_skin_key", skin_key)
	# Pasif hamle: HTML'deki YARDIM gibi gri gövde, açık yazı.
	skin_color_button(button, color if available else UiTheme.OFF)
	# Konsept A .act: köşe 22 px.
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		var box := button.get_theme_stylebox(state) as BoardBox
		if box != null:
			# Yuvarlak hamle düğmesi (konsept D): tam daire.
			box.set_radius(float(button.get_meta("round", 44.0)) * 0.5)
	if not available:
		for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(key, UiTheme.OFF_TEXT)
	_tint_icon(button)

## ORTAK TEMA (main_theme.tres) açılışta masa oyunu yüzeyleriyle doldurulur:
## sahnelerin hepsi aynı tema kaynağını kullandığı için tek yerden değişir.
static var _theme_installed := false

static func install_theme(force: bool = false) -> void:
	if _theme_installed and not force:
		return
	_theme_installed = true
	_knob = null
	var theme := load("res://assets/ui/main_theme.tres") as Theme
	if theme == null:
		return
	theme.default_font = UiTheme.body()
	for state in ["normal", "hover", "pressed", "disabled"]:
		theme.set_stylebox(state, "Button", button_box(UiTheme.PANEL_LIGHT, state))
	theme.set_stylebox("hover_pressed", "Button", button_box(UiTheme.PANEL_LIGHT, "pressed"))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_font("font", "Button", UiTheme.mono(true))
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme.set_color(key, "Button", UiTheme.TEXT)
	theme.set_color("font_disabled_color", "Button", UiTheme.OFF_TEXT)
	for cls in ["Label", "CheckButton", "CheckBox", "OptionButton", "LineEdit"]:
		theme.set_color("font_color", cls, UiTheme.TEXT)
	theme.set_color("default_color", "RichTextLabel", UiTheme.TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", UiTheme.TEXT_DIM)
	theme.set_color("caret_color", "LineEdit", UiTheme.INK)
	theme.set_color("selection_color", "LineEdit", Color(UiTheme.BLUE, 0.3))
	theme.set_stylebox("panel", "Panel", board())
	theme.set_stylebox("panel", "PanelContainer", board())
	var tip := flat(UiTheme.INK, UiTheme.RADIUS_S)
	tip.content_margin_left = 10
	tip.content_margin_right = 10
	tip.content_margin_top = 6
	tip.content_margin_bottom = 6
	theme.set_stylebox("panel", "TooltipPanel", tip)
	theme.set_color("font_color", "TooltipLabel", UiTheme.INK_TEXT)
	var rule := flat(UiTheme.SLOT, 2)
	rule.content_margin_top = 1
	rule.content_margin_bottom = 1
	theme.set_stylebox("separator", "HSeparator", rule)
	theme.set_stylebox("separator", "VSeparator", rule)
	var field := groove(UiTheme.ROW)
	field.set_radius(UiTheme.RADIUS)
	field.content_margin_left = 12
	field.content_margin_right = 12
	theme.set_stylebox("normal", "LineEdit", field)
	theme.set_stylebox("read_only", "LineEdit", field)
	var focus := field.copy()
	focus.rings = [[0.0, 3.0, UiTheme.INK]]
	theme.set_stylebox("focus", "LineEdit", focus)
	var track := groove()
	track.set_radius(99)
	track.set_content_margin_all(4)
	for cls in ["HScrollBar", "VScrollBar"]:
		theme.set_stylebox("scroll", cls, track)
		for key in ["grabber", "grabber_highlight", "grabber_pressed"]:
			var grab := _bb(UiTheme.EDGE if key == "grabber" else UiTheme.INK, 0)
			grab.set_radius(99)
			theme.set_stylebox(key, cls, grab)
	theme.set_stylebox("slider", "HSlider", track)
	var fill_area := _bb(UiTheme.BLUE, 0)
	fill_area.set_radius(99)
	theme.set_stylebox("grabber_area", "HSlider", fill_area)
	theme.set_stylebox("grabber_area_highlight", "HSlider", fill_area)
	for key in ["grabber", "grabber_highlight", "grabber_disabled"]:
		theme.set_icon(key, "HSlider", knob_texture())
