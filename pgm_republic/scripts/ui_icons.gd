class_name UiIcons
extends RefCounted
## KONSEPT A SİMGELERİ: 24x24 çizgi simgeler (yuvarlak uçlu, 2,3 kalınlık).
## Beyaz çizilir, kullanımda istenen renge boyanır (modulate / self_modulate).
## Her boyut için ekran pikselinde ayrı rasterleşir (keskin kalır).

const STROKE := 2.3
const PATHS := {
	"cards": "<rect x='3' y='6' width='11' height='15' rx='2'/><path d='M8 3h11a2 2 0 0 1 2 2v13'/>",
	"parl": "<path d='M3 21h18M5 21V11M9.7 21V11M14.3 21V11M19 21V11M2.5 9 12 3.5 21.5 9z'/>",
	"aid": "<path d='M12 20s-8-4.5-8-10.5A4.5 4.5 0 0 1 12 7a4.5 4.5 0 0 1 8 2.5C20 15.5 12 20 12 20z'/><path d='M12 10v5M9.5 12.5h5'/>",
	"next": "<path d='M4 12h14M13 6l6 6-6 6'/>",
	"crown": "<path d='M4 18h16M4 18 3 7l5 4 4-6 4 6 5-4-1 11'/>",
	"coin": "<circle cx='12' cy='12' r='9'/><path d='M12 7v10M9.5 9.5h4a1.5 1.5 0 0 1 0 3h-3a1.5 1.5 0 0 0 0 3h4'/>",
	"wallet": "<path d='M3 8h16a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2zM3 8l12-4 1.5 4'/><path d='M16 14h2'/>",
	"menu": "<path d='M4 7h16M4 12h16M4 17h16'/>",
	"mega": "<path d='M3 10v4h3l8 5V5L6 10z'/><path d='M17.5 9a4 4 0 0 1 0 6'/>",
	"org": "<path d='M3 11 12 4l9 7v9H3z'/><path d='M10 20v-5h4v5'/>",
	"invest": "<path d='M3 20h18M5 16l4.5-4.5 3 3L19 8'/><path d='M15 8h4v4'/>",
	"check": "<path d='M5 12.5l4.5 4.5L19 7'/>",
	"x": "<path d='M6 6l12 12M18 6 6 18'/>",
	"dash": "<path d='M6 12h12'/>",
	"fire": "<path d='M12 3c.5 3.5 6 5.5 6 11a6 6 0 0 1-12 0c0-3 1.7-4.6 3-6.5.6 1.6 1.5 2.5 2.6 2.8C11.2 7.6 11 5 12 3z'/>",
	"bolt": "<path d='M13 2 4.5 14H11l-1 8 8.5-12H12z'/>",
	"chart": "<path d='M5 20v-7M12 20V5M19 20v-10M3 20h18'/>",
	"ballot": "<path d='M4 12h16v8H4zM8 12V4h8v8M10.5 8l1.3 1.3L14 7'/>",
	"heart": "<path d='M12 20s-8-4.5-8-10.5A4.5 4.5 0 0 1 12 7a4.5 4.5 0 0 1 8 2.5C20 15.5 12 20 12 20z'/>",
	"heartf": "<path fill='#ffffff' d='M12 20s-8-4.5-8-10.5A4.5 4.5 0 0 1 12 7a4.5 4.5 0 0 1 8 2.5C20 15.5 12 20 12 20z'/>",
	"bank": "<path d='M3 10 12 4l9 6M5 10v8M9.7 10v8M14.3 10v8M19 10v8M3 20h18'/>",
	"up": "<path d='M12 19V5M6 11l6-6 6 6'/>",
	"down": "<path d='M12 5v14M6 13l6 6 6-6'/>",
	"refresh": "<path d='M20 11a8 8 0 0 0-14.5-4.5L4 8M4 4v4h4M4 13a8 8 0 0 0 14.5 4.5L20 16M20 20v-4h-4'/>",
	"shield": "<path d='M12 3 4 6v6c0 4.5 3.5 7.8 8 9 4.5-1.2 8-4.5 8-9V6z'/>",
	"clock": "<circle cx='12' cy='12' r='9'/><path d='M12 7v5l3 2'/>",
	"people": "<circle cx='9' cy='8' r='3.2'/><path d='M3 20a6 6 0 0 1 12 0'/><circle cx='17' cy='9' r='2.5'/><path d='M16 14.2a5 5 0 0 1 5.5 5'/>",
	"flag": "<path d='M5 21V4h12l-2.5 4.5L17 13H5'/>",
	"target": "<circle cx='12' cy='12' r='9'/><circle cx='12' cy='12' r='5'/><circle cx='12' cy='12' r='1.2'/>",
	"info": "<circle cx='12' cy='12' r='9'/><path d='M12 11v6M12 7.5v.5'/>",
	"lock": "<rect x='5' y='11' width='14' height='10' rx='2'/><path d='M8 11V8a4 4 0 0 1 8 0v3'/>",
	"chevL": "<path d='M15 5l-7 7 7 7'/>",
	"chevR": "<path d='M9 5l7 7-7 7'/>",
	"smile": "<circle cx='12' cy='12' r='9'/><path d='M8.5 14a4 4 0 0 0 7 0M9 9.5v.5M15 9.5v.5'/>",
	"meh": "<circle cx='12' cy='12' r='9'/><path d='M8.5 15h7M9 9.5v.5M15 9.5v.5'/>",
	"frown": "<circle cx='12' cy='12' r='9'/><path d='M8.5 16.5a4 4 0 0 1 7 0M9 9.5v.5M15 9.5v.5'/>",
	"dots": "<circle cx='7' cy='7' r='2.2' fill='#ffffff'/><circle cx='17' cy='7' r='2.2' fill='#ffffff'/><circle cx='7' cy='17' r='2.2' fill='#ffffff'/><circle cx='17' cy='17' r='2.2' fill='#ffffff'/>",
	"tri": "<path d='M12 4l9 16H3z'/>",
	"news": "<rect x='3' y='4' width='18' height='16' rx='2'/><path d='M7 8h10M7 12h10M7 16h6'/>",
	"pack": "<path d='M6 3l2 1.5L10 3l2 1.5L14 3l2 1.5L18 3v18l-2-1.5-2 1.5-2-1.5-2 1.5-2-1.5L6 21z'/><path d='M9 11h6M9 14h6'/>",
	"tool": "<path d='M14 6a4 4 0 0 0 5 5l-9 9-3-3 9-9a4 4 0 0 1-2-2z'/>",
	"cap": "<path d='M2 9l10-5 10 5-10 5z'/><path d='M6 11v5c3 2.5 9 2.5 12 0v-5'/>",
	"pray": "<path d='M12 3v18M7 8h10'/>",
	"pin": "<path d='M12 21s-7-6.2-7-11.5a7 7 0 0 1 14 0C19 14.8 12 21 12 21z'/><circle cx='12' cy='9.5' r='2.5'/>",
}

static func svg(icon_name: String, stroke := STROKE) -> String:
	return "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24' fill='none' stroke='#ffffff' stroke-width='%.2f' stroke-linecap='round' stroke-linejoin='round'>%s</svg>" % [stroke, String(PATHS.get(icon_name, ""))]

## Beyaz simge dokusu; düzende px piksel kare (önbellekli). px, simgenin
## gösterildiği boyun iki katıdır (rect(): px = 2 x boy). 0.0.386: doku
## ekranın gerçek piksel boyunda (1:1) ve mipmap'li rasterleşir, pencere
## boyu değişince yeniden çizilir (bkz. SvgRaster.crisp).
static func texture(icon_name: String, px: int, stroke := STROKE) -> Texture2D:
	px = clampi(px, 6, 512)
	if not PATHS.has(icon_name):
		push_warning("UiIcons: simge yok: %s" % icon_name)
		return null
	return SvgRaster.crisp("ui:%s@%d@%.2f" % [icon_name, px, stroke], svg(icon_name, stroke), 24.0, float(px), float(px) * 0.5)

## Hazır TextureRect: size tasarım birimi; ekran ölçeği 2'ye kadar keskin.
static func rect(icon_name: String, size: float, color: Color = UiTheme.INK, stroke := STROKE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = texture(icon_name, int(ceil(size * 2.0)), stroke)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.self_modulate = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return r

## Control içine doğrudan çizim (draw callback'lerinde).
static func draw(ci: CanvasItem, icon_name: String, rect2: Rect2, color: Color, stroke := STROKE) -> void:
	var tex := texture(icon_name, int(ceil(rect2.size.x * 2.0)), stroke)
	if tex != null:
		ci.draw_texture_rect(tex, rect2, false, color)
