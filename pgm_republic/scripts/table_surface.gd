class_name TableSurface
extends RefCounted
## MASA YÜZEYLERİ (0.0.266): HTML konseptindeki yeşil çuha zemin ve ahşap
## bant / masa. Hepsi çizimle (geçiş, çizgi); boyuttan bağımsız keskin.

## Ekranı kaplayan yeşil çuha (en alta eklenir).
static func felt() -> Control:
	var c := Felt.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## Ahşap şerit. kind: "band" (üst bant) | "desk" (alt masa).
static func wood(kind: String) -> Control:
	var c := Wood.new()
	c.kind = kind
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

static func _radial(stops: Array, from: Vector2, to: Vector2) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(s): return float(s[0])))
	g.colors = PackedColorArray(stops.map(func(s): return s[1]))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = from
	tex.fill_to = to
	tex.width = 512
	tex.height = 512
	return tex

static func _linear(stops: Array) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(stops.map(func(s): return float(s[0])))
	g.colors = PackedColorArray(stops.map(func(s): return s[1]))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 4
	tex.height = 256
	return tex

## Yeşil çuha: radyal geçiş (50%, 40%), ince keçe dokusu, kenar kararması.
class Felt extends Control:
	## Doluysa zemin bu renk (oyun ekranı: haritanın denizi bütün ekranı kaplar).
	var color := Color(0, 0, 0, 0)
	static var _base: GradientTexture2D
	static var _vignette: GradientTexture2D
	static var _grain: NoiseTexture2D

	func _ready() -> void:
		resized.connect(queue_redraw)
		if _base == null:
			_base = TableSurface._radial([[0.0, Color("2E7A55")], [0.55, Color("1D5A3D")], [1.0, Color("0F3524")]],
				Vector2(0.5, 0.4), Vector2(1.28, 0.4))
			_vignette = TableSurface._radial([[0.0, Color(0, 0, 0, 0)], [0.5, Color(0, 0, 0, 0)], [1.0, Color(0, 0, 0, 0.45)]],
				Vector2(0.5, 0.45), Vector2(1.24, 0.45))
			var noise := FastNoiseLite.new()
			noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
			noise.frequency = 0.35
			noise.fractal_octaves = 3
			_grain = NoiseTexture2D.new()
			_grain.noise = noise
			_grain.width = 256
			_grain.height = 256
			_grain.seamless = true

	func _draw() -> void:
		# Konsept A: düz gök mavisi zemin (çuha, doku, kararma yok).
		draw_rect(Rect2(Vector2.ZERO, size), color if color.a > 0.0 else UiTheme.BG)

## Ahşap: dikey geçiş, dikey damar çizgileri, üst parlama, alt koyuluk, gölge.
class Wood extends Control:
	var kind := "band"
	static var _band: GradientTexture2D
	static var _desk: GradientTexture2D
	static var _drop: GradientTexture2D

	func _ready() -> void:
		resized.connect(queue_redraw)
		if _band == null:
			_band = TableSurface._linear([[0.0, Color("C88A4D")], [0.4, Color("A8693A")], [1.0, Color("8A5129")]])
			_desk = TableSurface._linear([[0.0, Color("C88A4D")], [0.06, Color("A8693A")], [1.0, Color("8A5129")]])
			_drop = TableSurface._linear([[0.0, Color(0, 0, 0, 0.42)], [1.0, Color(0, 0, 0, 0)]])

	func _draw() -> void:
		# Konsept A: ahşap yok; bant ve masa zeminle aynı (görünmez).
		return
		var d := UiTheme.d(1.0)
		var r := Rect2(Vector2.ZERO, size)
		# Gölge: bandın altına, masanın üstüne düşer.
		var drop := 20.0 * d
		if kind == "band":
			draw_texture_rect(_drop, Rect2(0, size.y, size.x, drop), false)
		else:
			draw_texture_rect(_drop, Rect2(0, 0, size.x, -drop), false)
		draw_texture_rect(_band if kind == "band" else _desk, r, false)
		# Damar: 25 px'de bir açık (6 px) ve koyu (3 px) dikey çizgi.
		var step := 25.0 * d
		var x := 0.0
		while x < size.x:
			draw_rect(Rect2(x, 0, 6.0 * d, size.y), Color(1, 1, 1, 0.04))
			draw_rect(Rect2(x + 22.0 * d, 0, 3.0 * d, size.y), Color(0, 0, 0, 0.05))
			x += step
		draw_rect(Rect2(0, 0, size.x, (2.0 if kind == "band" else 3.0) * d), Color(1.0, 0.86, 0.67, 0.5))
		if kind == "band":
			draw_rect(Rect2(0, size.y - 3.0 * d, size.x, 3.0 * d), Color(0, 0, 0, 0.25))

## Haritanın denizi (konsept: #93d2d7 ve beyazımsı dalga deseni; kenarda
## deniz yeşili çizgi). Kendi zemini ve dalgaları; harita bunun üstüne oturur.
## Konsept A denizi: düz açık mavi, dalga yok.

static func sea() -> Panel:
	var p := Sea.new()
	var b := BoardBox.new()
	b.fill = UiTheme.SEA
	b.set_radius(UiTheme.RADIUS)
	p.add_theme_stylebox_override("panel", b)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

class Sea extends Panel:
	## Desen hücresinin genişliği (tasarım birimi).
	const CELL_W := 26.0 * 1.29 / 1.5
	## Dalga deseninin yatay kayması: harita katmanı kayarken desen haritayla
	## birlikte akar (0.0.267; eskiden zemin sabit, anlık görüntüdeki deniz
	## üstünde kayıyordu, iki desen birbirine yapışık gibi görünüyordu).
	var scroll := 0.0:
		set(value):
			scroll = value
			if _waves != null:
				_waves.queue_redraw()
	## Dalgalar kenar çizgisinin içinde, kırpılan ayrı katmanda. 0.0.355: desen
	## TEK HÜCRELİK bir dokuya (ekran pikseli çözünürlüğünde) bir kez çizilir ve
	## döşenir; eskiden binlerce yumuşatılmış çizgi parçası her karede yeniden
	## çiziliyordu (~150 bin çizim nesnesi, boşta bile 7 ms).
	var _waves: Control
	var _tile: ImageTexture
	var _tile_scale := 0.0
	var _period := Vector2.ONE

	func _ready() -> void:
		clip_contents = true
		_waves = Control.new()
		_waves.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_waves.clip_contents = true
		_waves.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		_waves.draw.connect(_draw_waves)
		add_child(_waves)
		resized.connect(_build)
		_build()

	func _build() -> void:
		var inset := UiTheme.d(3)
		_waves.position = Vector2(inset, inset)
		_waves.size = (size - Vector2(inset, inset) * 2.0).max(Vector2.ZERO)
		_waves.queue_redraw()

	## Desen hücresi 26x12 (harita birimi, ≈1,29 ölçek) -> tasarım birimi;
	## doku ekran ölçeğinde (keskin) üretilir.
	func _ensure_tile(scale: float) -> void:
		if _tile != null and is_equal_approx(scale, _tile_scale):
			return
		_tile_scale = scale
		var k := 1.29 / 1.5
		var ch := 12.0 * k
		var w := maxi(2, int(round(CELL_W * scale)))
		var h := maxi(2, int(round(ch * scale)))
		var pts := PackedStringArray()
		for i in 9:
			var u := float(i) / 8.0
			pts.append("%.3f,%.3f" % [(2.0 + 16.0 * u) * k, ch * 0.5 + (1.0 - 2.0 * sin(u * TAU)) * k])
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%.3f" height="%.3f" viewBox="0 0 %.3f %.3f"><polyline points="%s" fill="none" stroke="#e6f6f7" stroke-opacity="0.6" stroke-width="%.3f" stroke-linecap="round" stroke-linejoin="round"/></svg>' % [
			CELL_W, ch, CELL_W, ch, " ".join(pts), maxf(1.0 / scale, 1.29 / 1.5)]
		var image := Image.new()
		image.load_svg_from_string(svg, scale)
		if image.get_width() != w or image.get_height() != h:
			image.resize(w, h, Image.INTERPOLATE_BILINEAR)
		_tile = ImageTexture.create_from_image(image)
		# Döşeme periyodu (tasarım birimi): yuvarlanmış piksel boyutundan.
		_period = Vector2(float(w), float(h)) / scale

	func _draw_waves() -> void:
		# Konsept A: düz deniz, dalga deseni çizilmez.
		return
		var scale := maxf(0.25, (get_viewport().get_final_transform() * _waves.get_global_transform()).get_scale().x)
		_ensure_tile(scale)
		var shift := fposmod(scroll, _period.x) - _period.x
		_waves.draw_set_transform(Vector2(shift, 0.0), 0.0, Vector2.ONE / scale)
		_waves.draw_texture_rect(_tile, Rect2(Vector2.ZERO, (_waves.size + Vector2(_period.x * 2.0, 0.0)) * scale), true)

## Sahnenin düz renkli "Background" zeminini çuhayla değiştirir (en arkaya).
static func cover(root: Control) -> Control:
	var old := root.get_node_or_null("Background") as CanvasItem
	if old != null:
		old.visible = false
	var f := felt()
	root.add_child(f)
	root.move_child(f, 0)
	return f
