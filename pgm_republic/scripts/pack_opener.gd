class_name PackOpener
extends Control
## PAKET AÇMA (0.0.349): elden açılan paket ekranın ortasına gelir, en iyi
## kartın nadirlik renginde ışık huzmeleri içinde giderek sarsılır, parlayarak
## patlar; kartlar sırayla fırlayıp nadirlik halesiyle yelpaze gibi dizilir.
## Ardından kartlar TEK TEK ele uçar: her kart indiğinde card_landed yayılır
## (oyun ekranı o kartı eline ekler). Tıklamak beklemeyi kısaltır.

signal card_landed(card_type: String)
signal finished

const PACK_SIZE := Vector2(184, 268)
const CARD_SIZE := Vector2(150, 219)

var pack_id := ""
## CardManager olayındaki çekilişler: [{"card", "result"}]
var draws: Array = []
## Paketin geldiği yer (eldeki paket kartının ekran dikdörtgeni).
var from_rect := Rect2()
## Sıradaki kartın elde ineceği nokta (ekran koordinatı).
var hand_target: Callable = func() -> Vector2: return get_viewport_rect().size * Vector2(0.5, 0.92)

var _dim: ColorRect
var _rays: Control
var _flash: ColorRect
var _sparks: Control
var _ray_color := Color("F2B632")
var _ray_alpha := 0.0
var _ray_spin := 0.0
var _spark_list: Array = []
var _skip := false
var _hold_left := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 130
	gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			_skip = true)
	_dim = ColorRect.new()
	_dim.color = Color(0.03, 0.05, 0.08, 0.0)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)
	_rays = Control.new()
	_rays.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.draw.connect(_draw_rays)
	add_child(_rays)
	_sparks = Control.new()
	_sparks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sparks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sparks.draw.connect(_draw_sparks)
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 0.94, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# En iyi kartın nadirlik rengi ışığa verilir.
	var best := -1
	for d in draws:
		var card := String(d.get("card", ""))
		if card != "" and CardPresets.rarity(card) > best:
			best = CardPresets.rarity(card)
			_ray_color = CardPresets.rarity_color(card, _ray_color)
	_run.call_deferred()

func _process(delta: float) -> void:
	_ray_spin += delta * 0.35
	_rays.queue_redraw()
	if not _spark_list.is_empty():
		var alive: Array = []
		for s in _spark_list:
			s["v"] = (s["v"] as Vector2) + Vector2(0, 520.0) * delta
			s["p"] = (s["p"] as Vector2) + (s["v"] as Vector2) * delta
			s["life"] = float(s["life"]) - delta
			s["rot"] = float(s["rot"]) + float(s["spin"]) * delta
			if float(s["life"]) > 0.0:
				alive.append(s)
		_spark_list = alive
		_sparks.queue_redraw()

func _center() -> Vector2:
	return get_viewport_rect().size * Vector2(0.5, 0.46)

func _ui_scale() -> float:
	var view := get_viewport_rect().size
	return clampf(minf(view.x / 1280.0, view.y / 720.0), 0.6, 1.6)

func _wait(seconds: float) -> void:
	if _skip:
		seconds *= 0.25
	await get_tree().create_timer(seconds).timeout

func _run() -> void:
	var k := _ui_scale()
	var pack_size := PACK_SIZE * k
	var center := _center()
	create_tween().tween_property(_dim, "color:a", 0.62, 0.25)
	# 1) Paket elden ortaya gelir.
	var pack := CollectorCard.make(pack_id, pack_size)
	pack.pivot_offset = pack_size * 0.5
	add_child(pack)
	pack.size = pack_size
	if from_rect.size.x > 0.0:
		pack.global_position = from_rect.get_center() - pack_size * 0.5
		pack.scale = Vector2.ONE * clampf(from_rect.size.x / pack_size.x, 0.2, 1.0)
	else:
		pack.global_position = center - pack_size * 0.5 + Vector2(0, 260 * k)
		pack.scale = Vector2.ONE * 0.4
	pack.rotation_degrees = -8.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(pack, "global_position", center - pack_size * 0.5, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(pack, "scale", Vector2.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(pack, "rotation_degrees", 0.0, 0.42)
	tw.tween_property(self, "_ray_alpha", 0.35, 0.5)
	await tw.finished
	# 2) Gerilim: paket giderek hızlanan sarsıntıyla titrer, ışık güçlenir.
	var shakes := 12 if not _skip else 3
	for i in shakes:
		var t := float(i) / maxf(1.0, shakes - 1)
		var amp := lerpf(2.0, 10.0, t)
		var dur := lerpf(0.09, 0.035, t)
		var s := create_tween().set_parallel(true)
		s.tween_property(pack, "rotation_degrees", amp * (1.0 if i % 2 == 0 else -1.0), dur)
		s.tween_property(pack, "scale", Vector2.ONE * (1.0 + 0.06 * t), dur)
		s.tween_property(self, "_ray_alpha", lerpf(0.35, 0.8, t), dur)
		await s.finished
	# 3) Patlama: beyaz parlama, paket büyüyüp söner, kıvılcımlar saçılır.
	add_child(_sparks)
	add_child(_flash)
	_burst(center, k)
	var b := create_tween().set_parallel(true)
	b.tween_property(_flash, "color:a", 0.85, 0.07)
	b.tween_property(pack, "scale", Vector2.ONE * 1.5, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	b.tween_property(pack, "modulate:a", 0.0, 0.22)
	b.chain().tween_property(_flash, "color:a", 0.0, 0.35)
	await get_tree().create_timer(0.12).timeout
	# 4) Kartlar yelpaze gibi açılır, her biri nadirlik halesiyle.
	var shown: Array = []
	for d in draws:
		if String(d.get("card", "")) != "":
			shown.append(d)
	var n := shown.size()
	var card_size := CARD_SIZE * k
	var gap := 34.0 * k
	var total_w := n * card_size.x + maxf(0, n - 1) * gap
	var items: Array = []
	for i in n:
		var d: Dictionary = shown[i]
		var card_type := String(d["card"])
		var slot := Vector2(center.x - total_w * 0.5 + i * (card_size.x + gap), center.y - card_size.y * 0.5)
		var tilt := (float(i) - (n - 1) * 0.5) * 4.0
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.size = card_size
		holder.pivot_offset = card_size * 0.5
		holder.position = center - card_size * 0.5
		holder.scale = Vector2.ONE * 0.2
		holder.rotation_degrees = tilt * 3.0
		var color := CardPresets.rarity_color(card_type, Color("F2B632"))
		var halo := Control.new()
		halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		halo.size = card_size
		halo.draw.connect(func():
			for r in 4:
				var grow := (4 - r) * 7.0 * k
				var sb := StyleBoxFlat.new()
				sb.bg_color = Color(color, 0.12 + 0.05 * r)
				sb.set_corner_radius_all(int(14.0 * k + grow))
				halo.draw_style_box(sb, Rect2(-Vector2.ONE * grow, card_size + Vector2.ONE * grow * 2.0)))
		holder.add_child(halo)
		var face := CollectorCard.make(card_type, card_size)
		holder.add_child(face)
		var tier := CardPresets.rarity(card_type)
		if tier >= 0:
			var tag := Label.new()
			tag.text = L.t(String(CardPresets.RARITY_NAMES[tier])).to_upper()
			tag.add_theme_font_override("font", UiTheme.mono(true))
			tag.add_theme_font_size_override("font_size", int(16 * k))
			tag.add_theme_color_override("font_color", color.lightened(0.45))
			tag.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
			tag.add_theme_constant_override("outline_size", int(5 * k))
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tag.size = Vector2(card_size.x, 24 * k)
			tag.position = Vector2(0, card_size.y + 8 * k)
			holder.add_child(tag)
		add_child(holder)
		var pop := create_tween().set_parallel(true)
		pop.tween_property(holder, "position", slot, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pop.tween_property(holder, "scale", Vector2.ONE, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pop.tween_property(holder, "rotation_degrees", tilt, 0.34)
		items.append({"holder": holder, "draw": d})
		await _wait(0.24)
	pack.queue_free()
	# 5) Kısa bekleme (tıklayınca geçer).
	_hold_left = 1.6
	while _hold_left > 0.0 and not _skip:
		await get_tree().process_frame
		_hold_left -= get_process_delta_time()
	create_tween().tween_property(self, "_ray_alpha", 0.0, 0.4)
	# 6) Kartlar sırayla ele uçar; her iniş ekrana bildirilir.
	for item in items:
		var holder: Control = item["holder"]
		var d: Dictionary = item["draw"]
		var card_type := String(d["card"])
		if String(d.get("result", "")) == "hand":
			var dest: Vector2 = hand_target.call()
			var fly := create_tween().set_parallel(true)
			fly.tween_property(holder, "position", dest - card_size * 0.5, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			fly.tween_property(holder, "scale", Vector2.ONE * 0.45, 0.34)
			fly.tween_property(holder, "rotation_degrees", 0.0, 0.34)
			await fly.finished
			holder.queue_free()
			card_landed.emit(card_type)
			await _wait(0.12)
		else:
			# Anında kart (ör. bağış) ele girmez: yukarı süzülüp söner.
			var gone := create_tween().set_parallel(true)
			gone.tween_property(holder, "position:y", holder.position.y - 60.0 * k, 0.4)
			gone.tween_property(holder, "modulate:a", 0.0, 0.4)
			await gone.finished
			holder.queue_free()
	var out := create_tween()
	out.tween_property(_dim, "color:a", 0.0, 0.25)
	await out.finished
	finished.emit()
	queue_free()

func _burst(center: Vector2, k: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var palette := [_ray_color, _ray_color.lightened(0.4), Color("F2B632"), Color.WHITE]
	for i in 46:
		var angle := rng.randf_range(0.0, TAU)
		var speed := rng.randf_range(260.0, 620.0) * k
		_spark_list.append({
			"p": center, "v": Vector2(cos(angle), sin(angle)) * speed - Vector2(0, 180.0 * k),
			"life": rng.randf_range(0.6, 1.1), "rot": rng.randf_range(0.0, TAU),
			"spin": rng.randf_range(-8.0, 8.0), "size": rng.randf_range(5.0, 11.0) * k,
			"color": palette[i % palette.size()],
		})

func _draw_rays() -> void:
	if _ray_alpha <= 0.01:
		return
	var c := _center()
	var r := get_viewport_rect().size.length()
	var count := 14
	for i in count:
		var a := _ray_spin + TAU * float(i) / count
		var w := 0.09
		var pts := PackedVector2Array([c, c + Vector2(cos(a - w), sin(a - w)) * r, c + Vector2(cos(a + w), sin(a + w)) * r])
		_rays.draw_colored_polygon(pts, Color(_ray_color, _ray_alpha * 0.22))
	for ring in 5:
		_rays.draw_circle(c, (60.0 + ring * 38.0) * _ui_scale(), Color(_ray_color, _ray_alpha * 0.07))

func _draw_sparks() -> void:
	for s in _spark_list:
		var size := float(s["size"])
		var alpha := clampf(float(s["life"]) * 1.6, 0.0, 1.0)
		_sparks.draw_set_transform(s["p"], float(s["rot"]))
		_sparks.draw_rect(Rect2(-Vector2(size, size * 0.6) * 0.5, Vector2(size, size * 0.6)), Color(s["color"], alpha))
	_sparks.draw_set_transform(Vector2.ZERO)
