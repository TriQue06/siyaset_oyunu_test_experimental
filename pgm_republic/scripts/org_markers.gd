class_name OrgMarkers
extends Node2D
## TEŞKİLAT İŞARETLERİ (0.0.352): ProvinceMap'in çocuğu. Oyuncunun kendi
## teşkilatları ilin ortasında, parti renginde ve koyu konturlu birer şekil:
## 1. seviye daire, 2. seviye üçgen, 3. seviye (destansı) kare.
## Harita görünüm panelindeki "Teşkilat" işaretiyle açılır.

const OUTLINE := Color(0.11, 0.12, 0.13)
## Şeklin harita birimindeki yarıçapı (ekranda ~10 px).
const RADIUS := 11.0
const OUTLINE_WIDTH := 2.6
## Şekil boyları (0.0.356): küçük daireden büyük üçgene (daire < kare < üçgen).
const LEVEL_SCALE := [1.0, 0.8, 1.22, 1.0]

var _levels: Dictionary = {}   # province_id -> seviye (1..3)
var _color := Color.WHITE
var _only_id := ""

func set_levels(levels: Dictionary, color: Color) -> void:
	color.a = 1.0
	if levels == _levels and color == _color:
		return
	_levels = levels.duplicate()
	_color = color
	queue_redraw()

## İl incelemesi: yalnız bu ilin işareti.
func set_only_province(province_id: String) -> void:
	if _only_id == province_id:
		return
	_only_id = province_id
	queue_redraw()

func _draw() -> void:
	for province_id in _levels.keys():
		if _only_id != "" and String(province_id) != _only_id:
			continue
		draw_shape(self, GameMap.center_of(String(province_id)), int(_levels[province_id]), RADIUS, _color)

## Seviye şekli (gösterge de aynısını kullanır). canvas: çizilecek öğe.
static func draw_shape(canvas: CanvasItem, center: Vector2, level: int, r: float, fill: Color,
		outline: Color = OUTLINE, width: float = OUTLINE_WIDTH) -> void:
	r *= float(LEVEL_SCALE[clampi(level, 0, LEVEL_SCALE.size() - 1)])
	var points := shape_points(center, level, r)
	if points.is_empty():
		return
	# Altta hafif gölge, sonra dolgu ve kapalı kontur.
	var shadow := PackedVector2Array()
	for p in points:
		shadow.append(p + Vector2(0, r * 0.22))
	canvas.draw_colored_polygon(shadow, Color(0, 0, 0, 0.28))
	var loop := points.duplicate()
	loop.append(points[0])
	# Krem hale: şekil, aynı renkteki ilin üstünde de seçilsin.
	canvas.draw_polyline(loop, Color("FFF8EA"), width * 2.6, true)
	canvas.draw_colored_polygon(points, fill)
	canvas.draw_polyline(loop, outline, width, true)
	if level >= 3:
		# Destansı: karenin içinde ikinci, altın çerçeve.
		var inner := shape_points(center, 3, r * 0.55)
		var inner_loop := inner.duplicate()
		inner_loop.append(inner[0])
		canvas.draw_polyline(inner_loop, Color(UiTheme.GOLD, 0.95), maxf(1.0, width * 0.6), true)

static func shape_points(center: Vector2, level: int, r: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	match level:
		1:
			for i in 20:
				points.append(center + Vector2.from_angle(TAU * i / 20.0) * r)
		2:
			var h := r * 1.18
			points.append_array([center + Vector2(0, -h), center + Vector2(h * 0.94, h * 0.62), center + Vector2(-h * 0.94, h * 0.62)])
		_:
			if level >= 3:
				var s := r * 0.9
				points.append_array([center + Vector2(-s, -s), center + Vector2(s, -s), center + Vector2(s, s), center + Vector2(-s, s)])
	return points
