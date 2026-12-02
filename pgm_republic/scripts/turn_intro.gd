class_name TurnIntro
extends Control
## TUR BAŞI SUNUMU (yalnız kendi sıramda): afet sürüyorsa YARDIM sahnesi.
## 0.0.356-357: kart çek / atla ekranı ve şans kartı açılışı kalktı (sıra
## paketi kendiliğinden ele girer). Yardımdan vazgeçmek ayrı düğmedir (BU TUR
## YARDIM YAPMA). Gazete oynarken sunum bekler (bkz. hold). Karar durumu
## CardManager.turn_flow'dan okunur: yeniden bağlanınca hak yenilenmez.

signal finished

## Tam ekran sunumların arka planı hafif kararır.
const DIM_ALPHA := 0.45

enum Mode { NONE, AID }

var mode: int = Mode.NONE
var _dim: ColorRect
var _layer: Control
var _aid_panel: AidPanel
var _aid_box: Control
var _shown_aid_for := -1
## Olay gazetesi oynarken sunum bekler (üst üste iki pencere açılmasın).
var hold: Callable = func() -> bool: return false
var _waiting := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 125
	_dim = ColorRect.new()
	_dim.color = Color(0.03, 0.02, 0.08, DIM_ALPHA)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_dim.gui_input.connect(_on_dim_input)
	_dim.hide()
	add_child(_dim)
	_layer = Control.new()
	_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layer)
	hide()

func is_busy() -> bool:
	return mode != Mode.NONE

func _process(_delta: float) -> void:
	# Gazete (seçim sonucu, hükümet) oynarken bekleyen sunum gizlenir; gazeteler
	# bitince açılır (üst üste binmez).
	if mode == Mode.AID:
		visible = not hold.call()
	if _waiting and not hold.call():
		_waiting = false
		refresh()

## Durum değişti: hangi sahnenin görünmesi gerektiğine bakılır.
func refresh() -> void:
	if mode == Mode.NONE and hold.call():
		_waiting = true
		return
	var me := multiplayer.get_unique_id()
	if CardManager.aid_pending(me) and not CardManager.is_turn_blocked():
		var id := int(CardManager.active_disaster().get("id", 0))
		if mode != Mode.AID or _shown_aid_for != id:
			_show_aid(id)
		return
	if mode == Mode.AID:
		_close()

func _close() -> void:
	mode = Mode.NONE
	_shown_aid_for = -1
	_clear_layer()
	_dim.hide()
	hide()
	finished.emit()

func _clear_layer() -> void:
	for child in _layer.get_children():
		child.queue_free()
	if _aid_panel != null and is_instance_valid(_aid_panel):
		_aid_panel.queue_free()
	_aid_panel = null
	_aid_box = null

func _on_dim_input(_event: InputEvent) -> void:
	pass

func _centered(control: Control) -> Control:
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(control)
	return center

# --- KART AÇILIŞI ------------------------------------------------------------------

func _show_aid(disaster_id: int) -> void:
	_clear_layer()
	mode = Mode.AID
	_shown_aid_for = disaster_id
	show()
	_dim.show()
	var me := multiplayer.get_unique_id()
	var active := CardManager.active_disaster()
	var kind := String(active.get("kind", ""))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(box)
	_aid_box = box
	var head := PanelContainer.new()
	var head_style := UiSkin.board(UiTheme.PANEL, Disaster.color(kind).darkened(0.1))
	head_style.set_content_margin_all(12)
	head.add_theme_stylebox_override("panel", head_style)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(head)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(row)
	var art := TextureRect.new()
	art.texture = Disaster.art(kind)
	art.custom_minimum_size = Vector2(110, 70)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.clip_contents = true
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(art)
	var texts := VBoxContainer.new()
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	texts.add_child(UiTheme.mono_label(L.t("AFET: %s") % Disaster.title(kind).to_upper(), 22, UiTheme.TEXT, true))
	var names: Array = []
	for province_id in active.get("provinces", []):
		names.append(ElectionNightSim.province_name(String(province_id)))
	texts.add_child(PopupKit.note(", ".join(PackedStringArray(names)), UiTheme.TEXT, 300))
	_aid_panel = AidPanel.new()
	_aid_panel.z_index = 0
	box.add_child(_aid_panel)
	_aid_panel.open(me)
	_aid_panel.set_cancel_text(L.t("ŞİMDİLİK ATLA"))
	_aid_panel.confirmed.connect(func(party_m: float, state_m: float):
		if CardManager.can_aid(me, party_m, state_m):
			CardManager.aid(party_m, state_m)
			_close())
	_aid_panel.cancelled.connect(func():
		CardManager.skip_aid()
		_close())
	box.reset_size()
	var size := box.get_combined_minimum_size()
	var final_pos := (get_viewport_rect().size - size) * 0.5
	box.position = final_pos + Vector2(0, 40)
	box.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(box, "position", final_pos, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(box, "modulate:a", 1.0, 0.25)
	AudioManager.play("paper_slap")

## KART ÇEK simgesi (Material "playing_cards", beyaz; düğmede yazı rengine boyanır).
const CARDS_SVG := '<svg xmlns="http://www.w3.org/2000/svg" height="96" viewBox="0 -960 960 960" width="96" fill="#ffffff"><path d="m608-368 46-166-142-98-46 166 142 98ZM160-207l-33-16q-31-13-42-44.5t3-62.5l72-156v279Zm160 87q-33 0-56.5-24T240-201v-239l107 294q3 7 5 13.5t7 12.5h-39Zm206-5q-31 11-62-3t-42-45L245-662q-11-31 3-61.5t45-41.5l301-110q31-11 61.5 3t41.5 45l178 489q11 31-3 61.5T827-235L526-125Zm-28-75 302-110-179-490-301 110 178 490Zm62-300Z"/></svg>'
static var _cards_icon: Texture2D

static func cards_icon() -> Texture2D:
	if _cards_icon == null:
		var image := Image.new()
		# 0.0.253: 256 px + mipmap (her çözünürlükte keskin).
		image.load_svg_from_string(CARDS_SVG, 256.0 / 96.0)
		image.generate_mipmaps()
		_cards_icon = ImageTexture.create_from_image(image)
	return _cards_icon
