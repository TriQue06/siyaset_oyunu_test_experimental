extends Node
## ARAYÜZ HAREKETİ (0.0.386): oyunun her yerinde aynı his veren küçük
## animasyonlar. Otomatik yüklenir (UiMotion).
##
## - Bütün düğmeler (BaseButton) kendiliğinden: fare üstüne gelince birkaç
##   piksel büyür, basınca içe çöker, bırakınca yaylanarak geri gelir.
##   İstemeyen düğme set_meta("no_motion", true) ile çıkar. Başka bir kodun
##   ölçeğini oynattığı düğmeye dokunulmaz.
## - pop_in(): panel / pencere açılışı (yaylı büyüme + belirme).
## - fade_in(): sekme içeriği değişince yumuşak belirme.
## - count_label(): sayılar bir anda değil, akarak değişir (kasa, onay).
##
## Sınama betiklerinde (özel SceneTree) hareket kapalıdır: yazılar ve ölçekler
## anında son değerini alır, testler beklemeden okuyabilir.

const HOVER_GROW_PX := 3.0      # üstüne gelince her kenardan büyüme (tasarım pikseli)
const MAX_HOVER_SCALE := 1.06
const PRESS_SCALE := 0.94
const HOVER_TIME := 0.12
const PRESS_TIME := 0.06
const RELEASE_TIME := 0.32

var enabled := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = get_tree().get_script() == null or OS.get_environment("PGM_MOTION") != ""
	get_tree().node_added.connect(_on_node_added)

func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		_hook_button.call_deferred(node)

# --- Düğmeler ------------------------------------------------------------------

func _hook_button(button: BaseButton) -> void:
	if not is_instance_valid(button) or button.has_meta("motion_hooked") or button.has_meta("no_motion"):
		return
	button.set_meta("motion_hooked", true)
	if button.mouse_default_cursor_shape == Control.CURSOR_ARROW:
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.mouse_entered.connect(_on_button_state.bind(button))
	button.mouse_exited.connect(_on_button_state.bind(button))
	button.button_down.connect(_on_button_down.bind(button))
	button.button_up.connect(_on_button_up.bind(button))

func _owns_scale(button: Control) -> bool:
	# Ölçeği başka bir kod oynatıyorsa (nabız, giriş animasyonu) karışmayız.
	var mine: Vector2 = button.get_meta("motion_scale", Vector2.ONE)
	return button.scale.is_equal_approx(mine)

func _hover_scale(button: Control) -> float:
	var longest := maxf(1.0, maxf(button.size.x, button.size.y))
	return clampf(1.0 + HOVER_GROW_PX * 2.0 / longest, 1.0, MAX_HOVER_SCALE)

func _rest_scale(button: BaseButton) -> float:
	if button.disabled or not button.is_visible_in_tree():
		return 1.0
	return _hover_scale(button) if button.is_hovered() else 1.0

func _on_button_state(button: BaseButton) -> void:
	if not enabled or not is_instance_valid(button) or not _owns_scale(button):
		return
	_scale_to(button, _rest_scale(button), HOVER_TIME, Tween.TRANS_QUAD)

func _on_button_down(button: BaseButton) -> void:
	if not enabled or not is_instance_valid(button) or not _owns_scale(button) or button.disabled:
		return
	_scale_to(button, PRESS_SCALE if button.size.x < 260.0 else 0.98, PRESS_TIME, Tween.TRANS_QUAD)

func _on_button_up(button: BaseButton) -> void:
	if not enabled or not is_instance_valid(button) or not _owns_scale(button):
		return
	_scale_to(button, _rest_scale(button), RELEASE_TIME, Tween.TRANS_BACK)

func _scale_to(button: Control, target: float, time: float, trans: Tween.TransitionType) -> void:
	var old: Tween = _meta(button, "motion_tween")
	if old != null and old.is_valid():
		old.kill()
	var from := button.scale.x
	if is_equal_approx(from, target):
		return
	var tween := button.create_tween()
	tween.set_trans(trans).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(s: float):
		if not is_instance_valid(button):
			return
		button.pivot_offset = button.size * 0.5
		button.scale = Vector2(s, s)
		button.set_meta("motion_scale", button.scale), from, target, time)
	button.set_meta("motion_tween", tween)

# --- Paneller --------------------------------------------------------------------

## Panel / pencere açılışı: hafif küçükten yaylanarak büyür ve belirir.
func pop_in(control: Control, from_scale: float = 0.92, time: float = 0.26) -> void:
	if control == null or not is_instance_valid(control):
		return
	_kill(control, "motion_pop")
	if not enabled:
		return
	var alpha := control.modulate.a if not control.has_meta("motion_alpha") else float(control.get_meta("motion_alpha"))
	control.set_meta("motion_alpha", alpha)
	control.modulate.a = 0.0
	var tween := control.create_tween().set_parallel(true)
	tween.tween_method(func(k: float):
		if not is_instance_valid(control):
			return
		control.pivot_offset = control.size * 0.5
		var s := lerpf(from_scale, 1.0, k)
		control.scale = Vector2(s, s), 0.0, 1.0, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "modulate:a", alpha, time * 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(func():
		if is_instance_valid(control):
			control.scale = Vector2.ONE
			control.remove_meta("motion_alpha"))
	control.set_meta("motion_pop", tween)

## Yumuşak belirme (sekme içeriği, yan panel). dy: aşağıdan kayarak gelir.
func fade_in(control: Control, time: float = 0.18, dy: float = 0.0) -> void:
	if control == null or not is_instance_valid(control):
		return
	_kill(control, "motion_fade")
	if not enabled:
		return
	var alpha := control.modulate.a if not control.has_meta("motion_alpha") else float(control.get_meta("motion_alpha"))
	control.set_meta("motion_alpha", alpha)
	control.modulate.a = 0.0
	var tween := control.create_tween().set_parallel(true)
	tween.tween_property(control, "modulate:a", alpha, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if dy != 0.0:
		var base_y := control.position.y
		control.position.y = base_y + dy
		tween.tween_property(control, "position:y", base_y, time * 1.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.chain().tween_callback(func():
		if is_instance_valid(control):
			control.remove_meta("motion_alpha"))
	control.set_meta("motion_fade", tween)

func _kill(control: Control, key: String) -> void:
	var old: Tween = _meta(control, key)
	if old != null and old.is_valid():
		old.kill()
		if control.has_meta("motion_alpha"):
			control.modulate.a = float(control.get_meta("motion_alpha"))
			control.remove_meta("motion_alpha")
		control.scale = Vector2.ONE

# --- Sayılar ---------------------------------------------------------------------

## Etiketteki sayı yeni değerine akarak gelir; değişince etiket hafifçe
## zıplar. format: değer -> yazı (ör. GameRules.amount).
func count_label(label: Label, value: float, format: Callable, time: float = 0.55) -> void:
	if label == null or not is_instance_valid(label):
		return
	var has_old := label.has_meta("count_value")
	var old := float(label.get_meta("count_value", value))
	var final_text := String(format.call(value))
	var running: Tween = _meta(label, "count_tween")
	# Aynı hedefle tekrar çağrıldı (yenileme): süren akışı bozma.
	if has_old and is_equal_approx(old, value):
		if (running == null or not running.is_valid()) and label.text != final_text:
			label.text = final_text
		return
	label.set_meta("count_value", value)
	if running != null and running.is_valid():
		running.kill()
	if not enabled or not has_old or is_equal_approx(old, value) or not label.is_visible_in_tree():
		label.text = final_text
		return
	var shown := float(label.get_meta("count_shown", old))
	var tween := label.create_tween()
	tween.tween_method(func(v: float):
		if is_instance_valid(label):
			label.set_meta("count_shown", v)
			label.text = String(format.call(v)), shown, value, time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func():
		if is_instance_valid(label):
			label.text = final_text
			label.set_meta("count_shown", value))
	label.set_meta("count_tween", tween)
	bump(label, 1.08 if value > old else 0.94)

## Kısa zıplama (değer değişti, dikkat çek).
func bump(control: Control, peak: float = 1.08, time: float = 0.3) -> void:
	if not enabled or control == null or not is_instance_valid(control):
		return
	var old: Tween = _meta(control, "motion_bump")
	if old != null and old.is_valid():
		old.kill()
	var tween := control.create_tween()
	tween.tween_method(func(k: float):
		if not is_instance_valid(control):
			return
		control.pivot_offset = control.size * 0.5
		# 0 -> tepe -> 1, yaylı iniş.
		var s := lerpf(peak, 1.0, k) if k > 0.0 else 1.0
		control.scale = Vector2(s, s), 0.0, 1.0, time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	control.set_meta("motion_bump", tween)

func _meta(obj: Object, key: String) -> Variant:
	return obj.get_meta(key) if obj.has_meta(key) else null
