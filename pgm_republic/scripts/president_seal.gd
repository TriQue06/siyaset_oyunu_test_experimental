class_name PresidentSeal
extends Control
## BAŞKANLIK MÜHRÜ (0.0.371): başkanlık sisteminin tek görsel imzası. Vektör
## çizim: tırtıklı altın dış halka, lacivert disk, defne dalları, ortada
## yıldız (ya da başkanın parti logosu) ve istenirse altta kırmızı kurdele.
## Seçim gecesinde, parti listesinde, hükümet panelinde ve aday panelinde
## aynı mühür kullanılır. Statik draw_seal başka çizimlerin içine de çizer.

const NAVY := Color("1F2F5C")
const NAVY_DARK := Color("141F3F")
const GOLD := Color("F2B632")
const GOLD_DARK := Color("B58312")
const RIBBON := Color("A12424")

## Ortadaki logo (boşsa yıldız) ve dış halkanın vurgu rengi (başkanın partisi).
var icon: Texture2D
var accent := GOLD
var ribbon_text := ""
## 0..1: mühür "basılırken" parlama halkası.
var glow := 0.0

func _draw() -> void:
	var r := minf(size.x, size.y - (size.y * 0.18 if ribbon_text != "" else 0.0)) * 0.5
	var c := Vector2(size.x * 0.5, r)
	draw_seal(self, c, r, accent, icon, glow)
	if ribbon_text != "":
		draw_ribbon(self, Vector2(c.x, c.y + r * 0.86), r * 1.5, maxf(18.0, r * 0.34), ribbon_text)

## Mührü verilen merkeze çizer.
static func draw_seal(ci: CanvasItem, c: Vector2, r: float, accent: Color = GOLD, icon: Texture2D = null, glow: float = 0.0) -> void:
	if glow > 0.0:
		ci.draw_circle(c, r * (1.0 + 0.25 * glow), Color(GOLD, 0.35 * glow))
	# Gölge ve tırtıklı dış halka.
	ci.draw_circle(c + Vector2(0, r * 0.07), r, Color(0, 0, 0, 0.22))
	var teeth := 36
	var points := PackedVector2Array()
	for i in teeth * 2:
		var a := TAU * float(i) / float(teeth * 2) - PI * 0.5
		var rr := r if i % 2 == 0 else r * 0.92
		points.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(points, GOLD_DARK)
	ci.draw_circle(c, r * 0.88, GOLD)
	ci.draw_circle(c, r * 0.8, accent if accent != GOLD else GOLD_DARK)
	ci.draw_circle(c, r * 0.74, NAVY)
	ci.draw_arc(c, r * 0.7, 0.0, TAU, 64, Color(GOLD, 0.55), maxf(1.0, r * 0.025), true)
	# Defne dalları: iki yanda yukarı kıvrılan yaprak dizileri.
	for side: float in [-1.0, 1.0]:
		for k in 7:
			var t := float(k) / 6.0
			var a := PI * 0.5 + side * lerpf(0.35, 1.9, t)
			var p := c + Vector2(cos(a), sin(a)) * r * 0.56
			var dir := Vector2(cos(a + side * PI * 0.5), sin(a + side * PI * 0.5))
			_leaf(ci, p, dir, r * 0.13, r * 0.055)
	# Orta: logo ya da beş köşeli yıldız.
	if icon != null:
		ci.draw_circle(c, r * 0.36, accent)
		ci.draw_texture_rect(icon, Rect2(c - Vector2.ONE * r * 0.26, Vector2.ONE * r * 0.52), false)
	else:
		ci.draw_colored_polygon(star(c, r * 0.32, r * 0.13), GOLD)
	ci.draw_arc(c, r * 0.88, 0.0, TAU, 64, Color(1, 1, 1, 0.35), maxf(1.0, r * 0.02), true)

static func _leaf(ci: CanvasItem, p: Vector2, dir: Vector2, length: float, width: float) -> void:
	var n := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array([p - dir * length * 0.5, p + n * width, p + dir * length * 0.5, p - n * width])
	ci.draw_colored_polygon(pts, GOLD)

static func star(c: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + TAU * float(i) / 10.0
		pts.append(c + Vector2(cos(a), sin(a)) * (outer if i % 2 == 0 else inner))
	return pts

## Mührün altındaki kurdele (çatal uçlu).
static func draw_ribbon(ci: CanvasItem, c: Vector2, width: float, height: float, text: String) -> void:
	var w := width * 0.5
	var h := height * 0.5
	var tail := height * 0.55
	for side: float in [-1.0, 1.0]:
		var x0 := c.x + side * (w - tail * 0.2)
		var x1 := c.x + side * (w + tail)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(x0, c.y - h * 0.6), Vector2(x1, c.y - h * 0.6),
			Vector2(x1 - side * tail * 0.45, c.y + h * 0.2), Vector2(x1, c.y + h + h * 0.4), Vector2(x0, c.y + h + h * 0.4)]), RIBBON.darkened(0.3))
	ci.draw_rect(Rect2(c.x - w, c.y - h, width, height), RIBBON)
	ci.draw_rect(Rect2(c.x - w, c.y - h, width, maxf(1.0, height * 0.12)), Color(1, 1, 1, 0.25))
	var font := UiTheme.mono()
	var fs := int(clampf(height * 0.62, 9.0, 30.0))
	while fs > 8 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width - 10.0:
		fs -= 1
	ci.draw_string(font, Vector2(c.x - w, c.y + fs * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, width, fs, Color.WHITE)

## Satır içi küçük mühür rozeti (parti listesi, hükümet paneli).
static func make(diameter: float, ribbon: String = "", accent_color: Color = GOLD, logo: Texture2D = null) -> PresidentSeal:
	var seal := PresidentSeal.new()
	seal.custom_minimum_size = Vector2(diameter, diameter * (1.18 if ribbon != "" else 1.0))
	seal.ribbon_text = ribbon
	seal.accent = accent_color
	seal.icon = logo
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return seal

## PARTİ LİSTESİ ÇİPİ: partinin başkanlık seçimindeki yeri. Kind:
## "president" (dönen mühür), "candidate" (lacivert ADAY, üstünden altın ışık
## geçer), "finalist" (kırmızı 2. TUR), "endorse" (ok + desteklenen adayın
## piyonu), "neutral" (soluk TARAFSIZ). Karar değişince çip "basılır".
class Chip extends Control:
	var kind := "candidate"
	var target_color := Color.WHITE
	var target_icon: Texture2D
	var party_color := Color.WHITE
	var logo: Texture2D
	var pop := 1.0
	var _t := 0.0

	func setup(p_kind: String, height: float) -> void:
		kind = p_kind
		mouse_filter = Control.MOUSE_FILTER_PASS
		var font := UiTheme.mono(true)
		var fs := maxf(8.0, height * 0.62)
		var w := height
		match kind:
			"candidate":
				w = font.get_string_size(L.t("ADAY"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x + height + 8.0
			"finalist":
				w = font.get_string_size(L.t("2. TUR"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x + 14.0
			"endorse":
				w = height * 2.1
			"neutral":
				w = font.get_string_size(L.t("TARAFSIZ"), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * 0.9)).x + 12.0
			"president":
				w = height * 1.15
		custom_minimum_size = Vector2(w, height)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	## Karar yeni değişti: çip büyüyüp yerine oturur.
	func stamp() -> void:
		pop = 0.0
		var tween := create_tween()
		tween.tween_property(self, "pop", 1.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func _process(delta: float) -> void:
		_t += delta
		if is_visible_in_tree():
			queue_redraw()

	func _draw() -> void:
		var h := size.y
		var s := clampf(pop, 0.0, 1.4)
		if s < 1.0 or not is_equal_approx(s, 1.0):
			draw_set_transform(size * 0.5 * (1.0 - s), 0.0, Vector2.ONE * s)
		var font := UiTheme.mono(true)
		var fs := int(maxf(8.0, h * 0.62))
		match kind:
			"president":
				var c := Vector2(size.x * 0.5, h * 0.5)
				var r := h * 0.5
				draw_circle(c, r * (1.08 + 0.06 * sin(_t * 2.4)), Color(GOLD, 0.25))
				PresidentSeal.draw_seal(self, c, r, party_color, logo)
				# Mühürde dönen parıltı
				var a := fmod(_t * 1.4, TAU)
				draw_arc(c, r * 0.9, a, a + 0.6, 8, Color(1, 1, 1, 0.55), maxf(1.0, r * 0.12), true)
			"candidate":
				var rect := Rect2(Vector2.ZERO, size)
				draw_style_box(UiSkin.flat(NAVY, int(h * 0.5)), rect)
				draw_colored_polygon(PresidentSeal.star(Vector2(h * 0.55, h * 0.5), h * 0.36, h * 0.15), GOLD)
				draw_string(font, Vector2(h, h * 0.5 + fs * 0.36), L.t("ADAY"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
				# Üstünden geçen altın ışık
				var x := fmod(_t * 60.0, size.x + 40.0) - 20.0
				draw_line(Vector2(x, h), Vector2(x + h * 0.5, 0), Color(GOLD, 0.45), maxf(2.0, h * 0.18))
			"finalist":
				draw_style_box(UiSkin.flat(RIBBON, int(h * 0.3)), Rect2(Vector2.ZERO, size))
				draw_string(font, Vector2(0, h * 0.5 + fs * 0.36), L.t("2. TUR"), HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, Color.WHITE)
				var pulse := 0.5 + 0.5 * sin(_t * 4.0)
				draw_style_box(_ring(Color(GOLD, 0.6 * pulse), int(h * 0.3)), Rect2(Vector2.ZERO, size))
			"endorse":
				var y := h * 0.5
				var r := h * 0.5
				var ax := size.x - r * 2.0
				var shift := 2.0 * sin(_t * 5.0)
				draw_line(Vector2(1, y), Vector2(ax - 4 + shift, y), party_color.darkened(0.15), maxf(2.0, h * 0.16), true)
				draw_colored_polygon(PackedVector2Array([Vector2(ax + shift, y), Vector2(ax - 6 + shift, y - 5), Vector2(ax - 6 + shift, y + 5)]), party_color.darkened(0.15))
				var c := Vector2(size.x - r, y)
				draw_circle(c + Vector2(0, r * 0.12), r, target_color.darkened(0.35))
				draw_circle(c, r, target_color)
				if target_icon != null:
					draw_texture_rect(target_icon, Rect2(c - Vector2.ONE * r * 0.62, Vector2.ONE * r * 1.24), false)
			"neutral":
				draw_style_box(UiSkin.flat(UiTheme.SLOT, int(h * 0.3)), Rect2(Vector2.ZERO, size))
				draw_string(font, Vector2(0, h * 0.5 + fs * 0.32), L.t("TARAFSIZ"), HORIZONTAL_ALIGNMENT_CENTER, size.x, int(fs * 0.9), UiTheme.TEXT_MUTED)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	func _ring(color: Color, radius: int) -> StyleBoxFlat:
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = color
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(radius)
		return sb
