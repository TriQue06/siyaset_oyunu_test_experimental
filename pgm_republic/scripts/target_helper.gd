class_name TargetHelper
extends RefCounted
## HEDEF YARDIMCISI (0.0.334): oyuncunun hedeflediği seçmen grupları. Yalnız bu
## istemcide tutulur (oyun kuralını değiştirmez, ağa gitmez). Hedef gruplar
## grup yasası düğmelerinde ve miting gruplarında (0.0.353: haritada işaret yok) sıra
## yılanıyla (TurnSnake; beyaz ve grubun renginde) işaretlenir.

## Haritada ve mitingde "grup ağırlıklı il" eşiği (karşıt çift içinde yüzde).
const THRESHOLD := 50

static var groups: Array = []
## Her değişiklikte artar: ekranlar kendini tazelemek için karşılaştırır.
static var revision := 0

static func has(group: String) -> bool:
	return groups.has(group)

static func toggle(group: String) -> void:
	if groups.has(group):
		groups.erase(group)
	else:
		groups.append(group)
	revision += 1

## Hangi oyun için hedefler kuruldu (oyun ekranı her seçimden sonra yeniden açılır).
static var _game_key := ""

## Oyun ekranı açılışı: yeni oyunsa hedefler çekirdek gruplarla başlar, aynı
## oyunsa oyuncunun seçimi korunur.
static func start_game(key: String, core: Array) -> void:
	if key == _game_key:
		revision += 1
		return
	_game_key = key
	reset(core)

## Hedefler partinin çekirdek grupları (parti kurma ekranı).
static func reset(core: Array) -> void:
	groups = []
	for group in core:
		if VoterGroups.is_group(String(group)) and not groups.has(String(group)):
			groups.append(String(group))
	revision += 1

static func clear() -> void:
	groups = []
	revision += 1

## İlde hedef grup ağırlıklı mı (karşıt çiftinde %50'nin üstünde)?
static func strong_in(profile: Dictionary, group: String) -> bool:
	return has(group) and VoterGroups.percent(profile, group) > THRESHOLD

## Konsept A: hedef grubun düğmesinin sağ üst köşesinde altın hedef rozeti
## (eskiden çevresinde dönen kesik çizgili "yılan" vardı).
static func attach_snake(control: Control, group: String) -> Control:
	var mark := TargetMark.new()
	mark.name = "TargetSnake"
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.tint = VoterGroups.color(group) if group != "" else UiTheme.GOLD
	mark.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	mark.offset_left = -TargetMark.SIDE + 6.0
	mark.offset_right = 6.0
	mark.offset_top = -6.0
	mark.offset_bottom = TargetMark.SIDE - 6.0
	mark.z_index = 2
	control.add_child(mark)
	return mark

class TargetMark extends Control:
	const SIDE := 22.0
	var tint := Color.WHITE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color.WHITE, true, -1.0, true)
		draw_circle(c, r - 2.5, UiTheme.GOLD, true, -1.0, true)
		UiIcons.draw(self, "target", Rect2(c - Vector2(7, 7), Vector2(14, 14)), UiTheme.INK)

## Düğmede yılan olsun / olmasın.
static func set_snake(control: Control, on: bool, group: String) -> void:
	var old := control.get_node_or_null("TargetSnake")
	if on and old == null:
		attach_snake(control, group)
	elif not on and old != null:
		control.remove_child(old)
		old.queue_free()
