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
	# KONSEPT A .prow.pop: kartın kenarında 3 px parti renginde halka ve ondan
	# içeri doğru nabız gibi yayılıp sönen ışıma (alev / kıvılcım yok; alev
	# simgesi parti adının yanında).
	var t := float(Time.get_ticks_msec()) / 1000.0
	var rect := _rect()
	var pulse := 0.5 + 0.5 * sin(t * TAU / PERIOD)
	var base := party_color
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var spread := 3.0 + 7.0 * fposmod(t / PERIOD, 1.0)
	var fade := 1.0 - fposmod(t / PERIOD, 1.0)
	_round_outline(rect.grow(-spread), maxf(0.0, r - spread), Color(base, 0.55 * fade), 3.0)
	_round_outline(rect.grow(-1.5), maxf(0.0, r - 1.5), Color(base, 0.75 + 0.25 * pulse), 3.0)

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
