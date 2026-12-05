class_name PopulismGlow
extends Control
## POPÜLİZM VURGUSU (0.0.380): popülizm bonusu etkin olan partinin sol
## paneldeki kartı kendi parti renginde YANAR. "POP" etiketinin yerine:
##   - kartın kenarından içeri doğru nabız gibi atan parti renginde ışıma,
##   - alt kenardan yükselen, titreyen alev dilleri (dış kısım parti rengi,
##     çekirdek açık), arada uçuşan kıvılcımlar.
## Plaketin (PanelContainer) içine, içerikten ÖNCE eklenir: yazıların arkasında
## kalır. Çizim içerik payı kadar dışarı taşar (outset: sol, üst, sağ, alt),
## kartın kenarını aşmaz (liste paneli kırpmasın). Faz saatten okunur.

const PERIOD := 1.6
const TONGUES := 11

var party_color := Color.WHITE
var radius := 16.0
var outset := Vector4.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = false

func _process(_delta: float) -> void:
	queue_redraw()

func _rect() -> Rect2:
	var pos := Vector2(-outset.x, -outset.y)
	var end := size + Vector2(outset.z, outset.w)
	return Rect2(pos, end - pos)

## Alev rengi: parti rengi; çok koyu renkler biraz açılır ki yansın.
func _flame_color() -> Color:
	var c := party_color
	if c.get_luminance() < 0.25:
		c = c.lightened(0.3)
	return c

func _draw() -> void:
	var t := float(Time.get_ticks_msec()) / 1000.0
	var rect := _rect()
	var pulse := 0.5 + 0.5 * sin(t * TAU / PERIOD)
	var base := _flame_color()
	var core := base.lightened(0.65)

	# 1) Alt kenardan yükselen alev dilleri (yazıların arkasında).
	var bottom := rect.end.y - 2.0
	var max_h := rect.size.y * 0.95
	for i in TONGUES:
		var u := (float(i) + 0.5) / float(TONGUES)
		var x := rect.position.x + radius * 0.6 + u * (rect.size.x - radius * 1.2)
		var seed := float(i) * 1.7
		var flicker := 0.55 + 0.25 * sin(t * 7.3 + seed * 3.1) + 0.2 * sin(t * 12.9 + seed)
		var h := max_h * flicker * (0.75 + 0.25 * sin(seed * 5.0))
		var w := rect.size.x / float(TONGUES) * 1.5
		var sway := sin(t * 3.4 + seed) * w * 0.25
		_tongue(Vector2(x, bottom), w, h, sway, Color(base, 0.42 + 0.15 * pulse))
		_tongue(Vector2(x, bottom), w * 0.6, h * 0.66, sway * 0.7, Color(base.lightened(0.35), 0.45 + 0.15 * pulse))
		_tongue(Vector2(x, bottom), w * 0.3, h * 0.38, sway * 0.5, Color(core, 0.55 + 0.2 * pulse))

	# 2) Kıvılcımlar: alttan yükselip sönen noktalar.
	for i in 10:
		var seed := float(i) * 2.3
		var life := fposmod(t * 0.55 + seed * 0.37, 1.0)
		var x := rect.position.x + fposmod(seed * 97.0, rect.size.x - 16.0) + 8.0 + sin(t * 2.0 + seed) * 4.0
		var y := bottom - life * rect.size.y * 0.9
		draw_circle(Vector2(x, y), 1.8 + (1.0 - life) * 1.6, Color(core, (1.0 - life) * 0.95))

	# 3) Kenardan içeri ışıma (nabız).
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	for k in 7:
		var inset := 1.5 + float(k) * 2.4
		var alpha := (0.85 - float(k) * 0.12) * (0.6 + 0.4 * pulse)
		_round_outline(rect.grow(-inset), maxf(0.0, r - inset), Color(base, maxf(0.0, alpha)), 3.0)

## Alev dili: alt ortası base, yukarı sivrilen damla.
func _tongue(base_point: Vector2, width: float, height: float, sway: float, color: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 14
	for s in steps + 1:
		var k := float(s) / float(steps)
		var y := -height * k
		var half := _half(width, k)
		pts.append(base_point + Vector2(-half + sway * k * k, y))
	for s in range(steps - 1, -1, -1):
		var k := float(s) / float(steps)
		var y := -height * k
		var half := _half(width, k)
		pts.append(base_point + Vector2(half + sway * k * k, y))
	if pts.size() >= 3:
		draw_colored_polygon(pts, color)

## Alev dilinin yarı genişliği: tabanda geniş, biraz şişip tepede sivrilir.
static func _half(width: float, k: float) -> float:
	return width * 0.5 * pow(1.0 - k, 0.7) * (1.0 + 0.3 * sin(PI * k))

func _round_outline(rect: Rect2, r: float, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	var corners := [
		[rect.position + Vector2(rect.size.x - r, r), -PI * 0.5],
		[rect.end - Vector2(r, r), 0.0],
		[rect.position + Vector2(r, rect.size.y - r), PI * 0.5],
		[rect.position + Vector2(r, r), PI],
	]
	for corner in corners:
		for i in 7:
			var a: float = float(corner[1]) + PI * 0.5 * float(i) / 6.0
			pts.append((corner[0] as Vector2) + Vector2(cos(a), sin(a)) * r)
	pts.append(pts[0])
	draw_polyline(pts, color, width, true)
