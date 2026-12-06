class_name PartyBadge
extends RefCounted
## Parti rengi ve simgesinden güncel yuvarlak pulu üretir.
## Kendi partisi hardal kenarla vurgulanır.

## Kare kutuda, ortalanmış ve fareye geçirgen parti logosu (eski avatar
## madalyonunun yeri; 0.0.356'da avatar özelliği kaldırıldı).
static func medal(party: Dictionary, side: float) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(side, side)
	holder.size = Vector2(side, side)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var logo := build(party, Vector2(side, side), 128 if side > 60.0 else 64)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(logo)
	return holder

static func build(party: Dictionary, size: Vector2, icon_pixel_size: int, is_self: bool = false) -> Control:
	var wrap := Control.new()
	wrap.custom_minimum_size = size
	wrap.mouse_filter = Control.MOUSE_FILTER_STOP

	# KONSEPT A .emb: parti renginde düz daire, beyaz kenar; kendi partinde
	# dışta lacivert halka. StyleBoxFlat kenarı dolgunun DIŞINA çizer: eskiden
	# (BoardBox halkası dolgunun üstüne) yumuşatılmış dolgu kenarı halkanın
	# dışına taşıyor, logonun çevresinde birkaç piksellik renkli çember kalıyordu.
	var color: Color = party.get("bg_color", UiTheme.PANEL_LIGHT)
	var inset := 0.0
	if is_self:
		inset = maxf(1.5, size.y * 0.06)
		var outer := Panel.new()
		outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ring := StyleBoxFlat.new()
		ring.bg_color = UiTheme.INK
		ring.set_corner_radius_all(int(ceil(size.y)))
		ring.anti_aliasing = true
		outer.add_theme_stylebox_override("panel", ring)
		outer.set_anchors_preset(Control.PRESET_FULL_RECT)
		wrap.add_child(outer)
	var disc := Panel.new()
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(int(ceil(size.y)))
	style.set_border_width_all(int(roundf(maxf(1.5, size.y * 0.075))))
	style.border_color = UiTheme.PANEL
	style.anti_aliasing = true
	disc.add_theme_stylebox_override("panel", style)
	disc.set_anchors_preset(Control.PRESET_FULL_RECT)
	disc.offset_left = inset
	disc.offset_top = inset
	disc.offset_right = -inset
	disc.offset_bottom = -inset
	wrap.add_child(disc)

	if party.has("icon_index"):
		var icon := TextureRect.new()
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# 0.0.386: logo, rozetteki gerçek boyunda (kenar payları düşülmüş) çizilir.
		icon.texture = PartyPresets.get_icon_texture(party["icon_index"], icon_pixel_size, size.y * 0.56)
		icon.modulate = party.get("icon_color", Color.WHITE)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		# 0.0.268: ikon %7,5 büyük (pay 0,24 -> 0,22).
		var margin := size.y * 0.22
		icon.offset_left = margin
		icon.offset_top = margin - size.y * 0.03
		icon.offset_right = -margin
		icon.offset_bottom = -margin - size.y * 0.03
		wrap.add_child(icon)

	return wrap
