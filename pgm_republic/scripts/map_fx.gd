class_name MapFx
extends Node2D
## HARİTA HAMLE ANİMASYONLARI (0.0.353, konsept: konseptler/konsept_harita_animasyonlari.html).
## ProvinceMap'in çocuğu; hamle olunca ve logdaki odak düğmesine basınca
## ilin üstünde, hamleyi yapan partinin renginde oynar.
##   miting (M2)          : megafon rozeti iner, il merkezden dalga dalga boyanır
##   rastgele miting (R1) : zar haritada yuvarlanıp ile oturur, ardından miting
##   yatırım (Y2)         : fabrika rozeti, sikke yağmuru, altın dolgu yükselir;
##                          kademe büyüdükçe sikke ve parıltı artar
##   teşkilat (T1/T2/T3-A): daire çakılır / daire üçgene döner + bayrak /
##                          kare altın taçla oturur, kenarda altın ışık turu
##   teşkilat bonusu (TB) : üç daire kavis çizerek üç ile düşer
##   afet yardımı (A1)    : paraşütlü koliler iner, afet nabzı yatışır
## Boyutlar ekran pikseliyle (harita ölçeğinden bağımsız) çizilir.

const INK := Color(0.11, 0.12, 0.13)
const CREAM := Color("FFF8EA")
const GOLD := Color("E8B13A")
const GOLD_FILL := Color("F2CF6B")

var _anims: Array = []   # {"type", "id", "color", "t", "dur", "fx", "seed"}

@onready var _map = get_parent()

func _ready() -> void:
	set_process(false)
	_warm_up.call_deferred()

## Shader ilk çizimde derlenir (~300 ms): oyun ekranı açılırken görünmez bir
## katmanla bir kez çizdirilir, ilk hamle animasyonu takılmasın.
func _warm_up() -> void:
	if GameMap.ids.is_empty():
		return
	var probe := {"layers": {}}
	var layer := _layer(probe, String(GameMap.ids[0]))
	layer.mat.set_shader_parameter("base_alpha", 0.0)
	layer.mat.set_shader_parameter("mode", 1)
	await get_tree().process_frame
	await get_tree().process_frame
	_free_layers(probe)
	GameMap.map_changed.connect(func(): _bounds_cache.clear())

## Hamleye göre animasyon; bilinmeyen tür false döner (eski parıltı oynar).
func play(kind: String, province_id: String, color: Color, fx: Dictionary = {}) -> bool:
	if not GameMap.ids.has(province_id):
		return false
	color.a = 1.0
	var type := ""
	var dur := 0.0
	match kind:
		"miting":
			type = "miting"; dur = 2.3
		CardPresets.LOCAL_ORGANIZING:
			type = "random"; dur = 3.6
		"invest":
			type = "invest"; dur = 2.6
		"organization":
			var level := int(fx.get("level", 1))
			type = "org%d" % clampi(level, 1, 3)
			dur = float([1.6, 1.8, 2.8][clampi(level, 1, 3) - 1])
		CardPresets.EPIC_ORGANIZATION:
			type = "org3"; dur = 2.8
		CardPresets.ORGANIZATION_BONUS:
			type = "bonus"; dur = 1.9
		"aid":
			type = "aid"; dur = 2.4
	if type == "":
		return false
	# Aynı il ve türde süren animasyon baştan başlar.
	for old in _anims:
		if old["id"] == province_id and old["type"] == type:
			_free_layers(old)
	_anims = _anims.filter(func(a): return not (a["id"] == province_id and a["type"] == type))
	_anims.append({"type": type, "id": province_id, "color": color, "t": 0.0, "dur": dur, "fx": fx,
		"seed": absi(hash(province_id))})
	set_process(true)
	queue_redraw()
	return true

func is_playing() -> bool:
	return not _anims.is_empty()

func _process(delta: float) -> void:
	for a in _anims:
		a["t"] = float(a["t"]) + delta
	for a in _anims:
		if float(a["t"]) >= float(a["dur"]):
			_free_layers(a)
	_anims = _anims.filter(func(a): return float(a["t"]) < float(a["dur"]))
	if _anims.is_empty():
		set_process(false)
	queue_redraw()

func _draw() -> void:
	if _anims.is_empty():
		return
	var px := 1.0 / maxf(0.0001, (get_viewport().get_final_transform() * get_global_transform_with_canvas()).get_scale().x)
	for a in _anims:
		var t := float(a["t"])
		match String(a["type"]):
			"miting":
				_draw_miting(a, t, px)
			"random":
				_draw_random(a, t, px)
			"invest":
				_draw_invest(a, t, px)
			"org1":
				_draw_org1(a, t, px)
			"org2":
				_draw_org2(a, t, px)
			"org3":
				_draw_org3(a, t, px)
			"bonus":
				_draw_bonus(a, t, px)
			"aid":
				_draw_aid(a, t, px)

# --- Yardımcılar -------------------------------------------------------------------

static func _ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)

## Hafif taşmalı yaylanma (0 -> 1, ortada ~1.1).
static func _ease_back(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	var c := 1.9
	return 1.0 + (c + 1.0) * pow(x - 1.0, 3.0) + c * pow(x - 1.0, 2.0)

## 0..1 arası ilerleme (gecikme ve süreyle).
static func _phase(t: float, delay: float, length: float) -> float:
	return clampf((t - delay) / maxf(0.001, length), 0.0, 1.0)

## Sona doğru solma (son fade saniye).
static func _fade_end(a: Dictionary, fade: float = 0.4) -> float:
	return clampf((float(a["dur"]) - float(a["t"])) / fade, 0.0, 1.0)

func _center(id: String) -> Vector2:
	return GameMap.center_of(id)

func _radius(id: String) -> float:
	var box := _bounds(id)
	return maxf(box.size.x, box.size.y) * 0.55

## İL DOLGUSU GPU'DA (0.0.355): her (animasyon, il) için bir katman; ilin
## üçgenleri bir kez yüklenir, dalga / yükselen dolgu / düz renk her pikselde
## shader'la hesaplanır. Kare başına yalnız shader değerleri değişir (eskiden
## binlerce köşe her karede GDScript'te boyanıyordu: 20+ ms).
const FILL_SHADER := """
shader_type canvas_item;
uniform vec4 tint : source_color = vec4(1.0);
uniform float base_alpha = 0.0;
uniform int mode = 0;
uniform vec2 center;
uniform float rmax = 1.0;
uniform float band = 1.0;
uniform vec4 waves = vec4(-1.0);
uniform float level_y = 0.0;
uniform float soft = 1.0;
varying vec2 local_pos;
void vertex() {
	local_pos = VERTEX;
}
void fragment() {
	float a = base_alpha;
	if (mode == 1) {
		float d = distance(local_pos, center);
		for (int i = 0; i < 4; i++) {
			float w = waves[i];
			if (w > 0.0 && w < 1.0) {
				float ring = 1.0 - abs(d - w * rmax) / band;
				if (ring > 0.0) {
					a += ring * 0.55 * (1.0 - w);
				}
			}
		}
		a = min(a, 0.85);
	} else if (mode == 2) {
		a = base_alpha * clamp((local_pos.y - level_y) / soft + 0.5, 0.0, 1.0);
	}
	COLOR = vec4(tint.rgb, clamp(a, 0.0, 1.0));
}
"""
static var _fill_shader: Shader

class FillLayer extends Node2D:
	var mesh: ArrayMesh
	var mat: ShaderMaterial
	func _draw() -> void:
		if mesh != null:
			draw_mesh(mesh, null)

var _bounds_cache: Dictionary = {}

func _bounds(id: String) -> Rect2:
	if not _bounds_cache.has(id):
		_bounds_cache[id] = _map.region_bounds(id)
	return _bounds_cache[id]

## Animasyonun bu ildeki dolgu katmanı (yoksa kurulur).
func _layer(a: Dictionary, id: String) -> FillLayer:
	var layers: Dictionary = a.get("layers", {})
	a["layers"] = layers
	if layers.has(id) and is_instance_valid(layers[id]):
		return layers[id]
	if _fill_shader == null:
		_fill_shader = Shader.new()
		_fill_shader.code = FILL_SHADER
	var layer := FillLayer.new()
	layer.show_behind_parent = true
	var tris: PackedVector2Array = _map._region_tris.get(id, PackedVector2Array())
	if not tris.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = tris
		layer.mesh = ArrayMesh.new()
		layer.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	layer.mat = ShaderMaterial.new()
	layer.mat.shader = _fill_shader
	layer.material = layer.mat
	add_child(layer)
	layers[id] = layer
	return layer

func _free_layers(a: Dictionary) -> void:
	for layer in (a.get("layers", {}) as Dictionary).values():
		if is_instance_valid(layer):
			layer.queue_free()
	a["layers"] = {}

## İli düz renkle boyar (alpha 0: görünmez).
func _tint(a: Dictionary, id: String, color: Color, alpha: float) -> void:
	if alpha <= 0.003 and not (a.get("layers", {}) as Dictionary).has(id):
		return
	var m := _layer(a, id).mat
	m.set_shader_parameter("mode", 0)
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("base_alpha", maxf(0.0, alpha))

## Koyu daire rozet + parti renginde halka; içine simge (draw_icon(pos, px)).
func _badge(pos: Vector2, px: float, color: Color, alpha: float, scale: float, icon: String) -> void:
	if alpha <= 0.0 or scale <= 0.0:
		return
	var r := 17.0 * px * scale
	draw_circle(pos + Vector2(0, 3.0 * px), r, Color(0, 0, 0, 0.3 * alpha))
	draw_circle(pos, r, Color(INK, 0.95 * alpha))
	draw_arc(pos, r, 0.0, TAU, 32, Color(color.lightened(0.15), alpha), 3.0 * px * scale, true)
	var s := px * scale
	var fg := Color(1, 1, 1, alpha)
	match icon:
		"megaphone":
			draw_colored_polygon(PackedVector2Array([pos + Vector2(-8, -3) * s, pos + Vector2(6, -9) * s,
				pos + Vector2(6, 9) * s, pos + Vector2(-8, 3) * s]), fg)
			draw_rect(Rect2(pos + Vector2(-11, -3) * s, Vector2(3, 6) * s), fg)
			draw_arc(pos + Vector2(8, 0) * s, 5.0 * s, -0.9, 0.9, 8, fg, 1.6 * s, true)
		"factory":
			draw_colored_polygon(PackedVector2Array([pos + Vector2(-10, 9) * s, pos + Vector2(-10, -1) * s,
				pos + Vector2(-4, 3) * s, pos + Vector2(-4, -1) * s, pos + Vector2(2, 3) * s, pos + Vector2(2, -9) * s,
				pos + Vector2(7, -9) * s, pos + Vector2(7, 9) * s]), fg)
			draw_rect(Rect2(pos + Vector2(-7, 4) * s, Vector2(3, 3) * s), Color(GOLD, alpha))
			draw_rect(Rect2(pos + Vector2(-1, 4) * s, Vector2(3, 3) * s), Color(GOLD, alpha))
		"crate":
			draw_rect(Rect2(pos + Vector2(-8, -7) * s, Vector2(16, 14) * s), Color("C79A5A", alpha))
			draw_rect(Rect2(pos + Vector2(-8, -7) * s, Vector2(16, 14) * s), Color(INK, alpha), false, 1.5 * s)
			draw_line(pos + Vector2(-8, -7) * s, pos + Vector2(8, 7) * s, Color(INK, alpha), 1.2 * s)
			draw_line(pos + Vector2(8, -7) * s, pos + Vector2(-8, 7) * s, Color(INK, alpha), 1.2 * s)

func _coin(pos: Vector2, px: float, alpha: float, size: float = 1.0) -> void:
	var r := 7.0 * px * size
	draw_circle(pos + Vector2(0, 1.5 * px), r, Color(0, 0, 0, 0.25 * alpha))
	draw_circle(pos, r, Color(GOLD, alpha))
	draw_arc(pos, r, 0.0, TAU, 16, Color(INK, alpha), 1.6 * px, true)
	draw_arc(pos, r * 0.55, 0.0, TAU, 12, Color(INK, 0.6 * alpha), 1.0 * px, true)

func _shape(pos: Vector2, level: int, r: float, color: Color, alpha: float, px: float, rotation: float = 0.0) -> void:
	if r <= 0.05 or alpha <= 0.0:
		return
	draw_set_transform(pos, rotation, Vector2.ONE)
	OrgMarkers.draw_shape(self, Vector2.ZERO, level, r, Color(color, alpha), Color(INK, alpha), 2.4 * px)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# --- M2 · Miting: megafon dalgası ------------------------------------------------

func _draw_miting(a: Dictionary, t: float, px: float, offset: float = 0.0) -> void:
	t -= offset
	if t < 0.0:
		return
	var id := String(a["id"])
	var color: Color = a["color"]
	var c := _center(id)
	var rmax := _radius(id) * 1.15
	var fade := _fade_end(a)
	var waves := Vector4(-1, -1, -1, -1)
	for i in 4:
		waves[i] = _phase(t, 0.25 + i * 0.3, 1.3)
	var m := _layer(a, id).mat
	m.set_shader_parameter("mode", 1)
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("base_alpha", 0.32 * _ease_out(_phase(t, 0.9, 0.6)) * fade)
	m.set_shader_parameter("center", c)
	m.set_shader_parameter("rmax", rmax)
	m.set_shader_parameter("band", maxf(rmax * 0.22, 8.0 * px))
	m.set_shader_parameter("waves", waves)
	var drop := _ease_back(_phase(t, 0.0, 0.45))
	var pos := c + Vector2(0, -70.0 * px * (1.0 - drop))
	_badge(pos, px, color, clampf(t / 0.2, 0.0, 1.0) * fade, 1.0, "megaphone")

# --- R1 · Rastgele miting: zar yuvarlanır ------------------------------------------

func _draw_random(a: Dictionary, t: float, px: float) -> void:
	var id := String(a["id"])
	var c := _center(id)
	var ids: Array = GameMap.ids
	var seed := int(a["seed"])
	# Zarın uğradığı üç il (ile göre sabit; tekrar oynatınca aynı yol).
	var path: Array = []
	for k in 3:
		path.append(GameMap.center_of(String(ids[(seed / (k + 1) + k * 7) % ids.size()])))
	path.append(c)
	var roll := 1.3
	if t < roll + 0.15:
		var u := _ease_out(t / roll) * float(path.size() - 1)
		var k := mini(int(u), path.size() - 2)
		var f := u - k
		var p: Vector2 = (path[k] as Vector2).lerp(path[k + 1], f)
		p.y -= sin(f * PI) * 26.0 * px  # sekme
		_die(p, px, u * 2.6)
	else:
		var ring := _phase(t, roll, 0.7)
		if ring < 1.0:
			draw_arc(c, (16.0 + 70.0 * ring) * px, 0.0, TAU, 40, Color(a["color"], 1.0 - ring), 3.0 * px, true)
	_draw_miting(a, t, px, roll)

func _die(pos: Vector2, px: float, rotation: float) -> void:
	var s := 13.0 * px
	draw_set_transform(pos, rotation, Vector2.ONE)
	draw_rect(Rect2(Vector2(-s, -s) + Vector2(0, 2.5 * px), Vector2(s, s) * 2.0), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(Vector2(-s, -s), Vector2(s, s) * 2.0), CREAM)
	draw_rect(Rect2(Vector2(-s, -s), Vector2(s, s) * 2.0), INK, false, 2.4 * px)
	for pip in [Vector2(-6, -6), Vector2(6, 6), Vector2(0, 0), Vector2(6, -6), Vector2(-6, 6)]:
		draw_circle(pip * px, 2.3 * px, INK)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# --- Y2 · Yatırım: sikke yağmuru + altın dolgu ---------------------------------------

func _draw_invest(a: Dictionary, t: float, px: float) -> void:
	var id := String(a["id"])
	var color: Color = a["color"]
	var c := _center(id)
	var tier := clampi(int((a["fx"] as Dictionary).get("tier", 1)), 0, 2)
	var box := _bounds(id)
	var fade := _fade_end(a)
	# Altın dolgu ilin altından üstüne yükselir (kenarı yumuşak).
	var m := _layer(a, id).mat
	m.set_shader_parameter("mode", 2)
	m.set_shader_parameter("tint", GOLD_FILL)
	m.set_shader_parameter("base_alpha", (0.55 + 0.15 * tier) * fade)
	m.set_shader_parameter("level_y", lerpf(box.end.y, box.position.y - 4.0, _ease_out(_phase(t, 0.45, 1.5))))
	m.set_shader_parameter("soft", maxf(box.size.y * 0.12, 6.0 * px))
	# Sikkeler: kademe 0 seyrek, 2 kalabalık bir yağmur.
	var count: int = [7, 14, 34][tier]
	var spread := maxf(box.size.x * 0.42, (20.0 + 22.0 * tier) * px)
	var seed := int(a["seed"])
	for i in count:
		var delay := float(i) / float(count) * (0.8 + 0.4 * tier)
		var f := _phase(t, delay, 0.62)
		if f <= 0.0 or f >= 1.0:
			continue
		var jitter := float((seed >> (i % 16)) % 100) / 100.0
		var x := c.x + (fmod(float(i) * 0.618 + jitter * 0.3, 1.0) - 0.5) * 2.0 * spread
		var target := Vector2(x, c.y + (jitter - 0.5) * box.size.y * 0.35)
		var start := Vector2(x, box.position.y - 70.0 * px)
		var pos := start.lerp(target, f * f)
		_coin(pos, px, 1.0 - smoothstep(0.8, 1.0, f), 0.85 + 0.25 * jitter)
	# En büyük yatırım: altın parıltı patlaması.
	if tier >= 2:
		var burst := _phase(t, 1.2, 0.9)
		if burst > 0.0 and burst < 1.0:
			for k in 12:
				var ang := TAU * k / 12.0 + burst * 0.6
				var r0 := (20.0 + 30.0 * burst) * px
				draw_line(c + Vector2.from_angle(ang) * r0, c + Vector2.from_angle(ang) * (r0 + 16.0 * px),
					Color(GOLD, 1.0 - burst), 3.5 * px, true)
	var drop := _ease_back(_phase(t, 0.0, 0.45))
	var pos := c + Vector2(0, -70.0 * px * (1.0 - drop))
	_badge(pos, px, color, clampf(t / 0.2, 0.0, 1.0) * fade, 1.0 + 0.15 * tier, "factory")

# --- T1 · Teşkilat 1: daire çakılır --------------------------------------------------

func _draw_org1(a: Dictionary, t: float, px: float, pos_override: Variant = null) -> void:
	var id := String(a["id"])
	var color: Color = a["color"]
	var c: Vector2 = _center(id) if pos_override == null else pos_override
	var fade := _fade_end(a)
	if pos_override == null:
		_tint(a, id, color, 0.35 * _ease_out(_phase(t, 0.45, 0.4)) * fade)
	var fall := _phase(t, 0.0, 0.62)
	# Düşüş + küçük sekme.
	var y := 0.0
	if fall < 0.7:
		y = -120.0 * px * (1.0 - pow(fall / 0.7, 2.0))
	else:
		y = -10.0 * px * sin((fall - 0.7) / 0.3 * PI)
	_shape(c + Vector2(0, y), 1, 12.0 * px, color, fade, px)
	var dust := _phase(t, 0.42, 0.6)
	if dust > 0.0 and dust < 1.0:
		var rx := (10.0 + 40.0 * dust) * px
		draw_set_transform(c + Vector2(0, 11.0 * px), 0.0, Vector2(1.0, 0.33))
		draw_arc(Vector2.ZERO, rx, 0.0, TAU, 32, Color(CREAM, 1.0 - dust), 3.0 * px * 2.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# --- T2 · Teşkilat 2: daire üçgene döner, bayrak açılır ------------------------------

func _draw_org2(a: Dictionary, t: float, px: float) -> void:
	var id := String(a["id"])
	var color: Color = a["color"]
	var c := _center(id)
	var fade := _fade_end(a)
	_tint(a, id, color, 0.3 * fade * (1.0 - _phase(t, 1.2, 0.5) * 0.4))
	var out := _phase(t, 0.2, 0.35)
	if out < 1.0:
		_shape(c, 1, 12.0 * px * (1.0 - out), color, fade, px, out * PI)
	var grow := _phase(t, 0.55, 0.45)
	if grow > 0.0:
		_shape(c, 2, 13.0 * px * _ease_back(grow), color, fade, px, (1.0 - grow) * -PI)
	var flag := _phase(t, 1.0, 0.3)
	if flag > 0.0:
		var foot := c + Vector2(0, -15.0 * px)
		var top := foot + Vector2(0, -22.0 * px * flag)
		draw_line(foot, top, Color(INK, fade), 2.5 * px, true)
		draw_colored_polygon(PackedVector2Array([top, top + Vector2(15, 5) * px * flag, top + Vector2(0, 10) * px * flag]), Color(color, fade))

# --- T3-A · Destansı teşkilat: altın taç ---------------------------------------------

func _draw_org3(a: Dictionary, t: float, px: float) -> void:
	var id := String(a["id"])
	var color: Color = a["color"]
	var c := _center(id)
	var fade := _fade_end(a, 0.5)
	# İl önce altına, sonra parti rengine bürünür.
	var glow := _phase(t, 0.7, 1.6)
	var fill := GOLD_FILL.lerp(color.lightened(0.35), smoothstep(0.4, 1.0, glow))
	_tint(a, id, fill, (0.25 + 0.4 * sin(glow * PI)) * _phase(t, 0.3, 0.4) * fade)
	# Dönen altın ışınlar.
	var rays := _phase(t, 0.5, 1.6)
	if rays > 0.0 and rays < 1.0:
		var alpha := sin(rays * PI)
		for k in 12:
			var ang := TAU * k / 12.0 + rays * 0.9
			var r0 := (22.0 + 8.0 * rays) * px
			draw_line(c + Vector2.from_angle(ang) * r0, c + Vector2.from_angle(ang) * (r0 + 24.0 * px),
				Color(GOLD, alpha), 4.0 * px, true)
	# Kenarda dolaşan altın ışık: açısı süpürülen kenarlar parlar.
	var sweep := _phase(t, 0.7, 1.8)
	if sweep > 0.0 and sweep < 1.0:
		var head := -PI * 0.5 + sweep * TAU
		for edge in _map._edges.get(id, []):
			var mid: Vector2 = ((edge[0] as Vector2) + (edge[1] as Vector2)) * 0.5
			var diff := wrapf(head - (mid - c).angle(), -PI, PI)
			if diff < 0.0 or diff > 1.4:
				continue
			var k := 1.0 - diff / 1.4
			draw_line(edge[0], edge[1], Color(GOLD, k * (1.0 - smoothstep(0.85, 1.0, sweep))), (2.0 + 5.0 * k) * px, true)
	var grow := _phase(t, 0.35, 0.6)
	if grow > 0.0:
		_shape(c, 3, 14.0 * px * _ease_back(grow), color, fade, px, (1.0 - grow) * -PI * 0.5)

# --- TB · Teşkilat bonusu: üç il -------------------------------------------------------

func _draw_bonus(a: Dictionary, t: float, px: float) -> void:
	var provinces: Array = (a["fx"] as Dictionary).get("provinces", [a["id"]])
	var color: Color = a["color"]
	var fade := _fade_end(a)
	var size := GameMap.map_size()
	var start := Vector2(size.x * 0.5, size.y + 40.0 * px)
	for i in provinces.size():
		var id := String(provinces[i])
		if not GameMap.ids.has(id):
			continue
		var target := GameMap.center_of(id)
		var f := _ease_out(_phase(t, i * 0.22, 0.75))
		if f <= 0.0:
			continue
		_tint(a, id, color, 0.32 * _phase(t, i * 0.22 + 0.6, 0.3) * fade)
		var mid := (start + target) * 0.5 + Vector2(0, -90.0 * px)
		var pos := start.lerp(mid, f).lerp(mid.lerp(target, f), f)  # ikinci derece eğri
		_shape(pos, 1, 11.0 * px * (0.5 + 0.5 * f), color, fade, px)

# --- A1 · Afet yardımı: paraşütlü koliler ---------------------------------------------

func _draw_aid(a: Dictionary, t: float, px: float) -> void:
	var provinces: Array = (a["fx"] as Dictionary).get("provinces", [a["id"]])
	var color: Color = a["color"]
	var fade := _fade_end(a)
	var calm := _phase(t, 1.4, 0.6)
	var drops: Array = []
	for id in provinces:
		if GameMap.ids.has(String(id)):
			_tint(a, String(id), color, 0.3 * calm * fade)
	# En çok üç koli: tek ilde merkezin çevresine, çok ilde her ile bir.
	if provinces.size() == 1:
		var c := _center(String(provinces[0]))
		for off in [Vector2(-26, 0), Vector2(18, -10), Vector2(4, 22)]:
			drops.append(c + off * px)
	else:
		for i in mini(3, provinces.size()):
			drops.append(GameMap.center_of(String(provinces[i])))
	for i in drops.size():
		var f := _ease_out(_phase(t, i * 0.22, 1.3))
		if f <= 0.0:
			continue
		var target: Vector2 = drops[i]
		var sway := sin(f * PI * 2.0) * 6.0 * px * (1.0 - f)
		var pos := target + Vector2(sway - 10.0 * px * (1.0 - f), -150.0 * px * (1.0 - f))
		var chute := 1.0 - smoothstep(0.85, 1.0, f)
		if chute > 0.0:
			var top := pos + Vector2(0, -24.0 * px)
			var dome := PackedVector2Array()
			for k in 11:
				var ang := PI + PI * k / 10.0
				dome.append(top + Vector2(cos(ang) * 15.0, sin(ang) * 10.0) * px)
			draw_colored_polygon(dome, Color(color, chute * fade))
			dome.append(dome[0])
			draw_polyline(dome, Color(INK, chute * fade), 1.5 * px, true)
			draw_line(top + Vector2(-14, 0) * px, pos + Vector2(-5, -6) * px, Color(INK, chute * fade), 1.0 * px)
			draw_line(top + Vector2(14, 0) * px, pos + Vector2(5, -6) * px, Color(INK, chute * fade), 1.0 * px)
		_badge_crate(pos, px, fade)

func _badge_crate(pos: Vector2, px: float, alpha: float) -> void:
	var s := px
	draw_rect(Rect2(pos + Vector2(-8, -7) * s + Vector2(0, 2) * s, Vector2(16, 14) * s), Color(0, 0, 0, 0.25 * alpha))
	draw_rect(Rect2(pos + Vector2(-8, -7) * s, Vector2(16, 14) * s), Color("C79A5A", alpha))
	draw_rect(Rect2(pos + Vector2(-8, -7) * s, Vector2(16, 14) * s), Color(INK, alpha), false, 1.5 * s)
	draw_line(pos + Vector2(-8, -7) * s, pos + Vector2(8, 7) * s, Color(INK, alpha), 1.2 * s)
	draw_line(pos + Vector2(8, -7) * s, pos + Vector2(-8, 7) * s, Color(INK, alpha), 1.2 * s)
