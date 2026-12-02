class_name ProvincePanel
extends PanelContainer
## İL İNCELEME PANELİ: sağ sütunun "Seçili" sekmesinde il kartı (bkz.
## InspectCard.fill_province). 0.0.357: eski pencere modu kaldırıldı.
## Durum değiştikçe GameScreen refresh() çağırır.

signal closed

const PANEL_WIDTH := 330.0
## Sol panelde açılınca panelin genişliğine uyar.
static var panel_width := PANEL_WIDTH
const DIM := UiTheme.TEXT_MUTED
const INTEL_COLOR := Color("8CC4FF")
## Son olaylar bölümünde en fazla bu kadar kayıt.
const MAX_EVENTS := 5

var province_id: String = ""
## Sol panelin parçası olarak (çerçevesiz) çizilir.
var embedded_mode := true  # 0.0.357: pencere modu kalktı, hep panel
var _body: VBoxContainer
var _scroll: ScrollContainer
var _max_height := 600.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 95
	refresh()

## Panel en fazla bu kadar uzar; içerik daha uzunsa kaydırılır.
func clamp_to_height(max_height: float) -> void:
	_max_height = max_height
	await get_tree().process_frame
	_fit()

func _fit() -> void:
	if _body == null:
		return
	# Başlık + kaydırılan içerik + kenar boşlukları.
	var wanted: float = get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y \
		+ _body.get_combined_minimum_size().y
	size = Vector2(panel_width, minf(wanted, maxf(140.0, _max_height)))

func show_province(id: String) -> void:
	var same := id == province_id and _body != null and is_instance_valid(_body)
	province_id = id
	if same:
		refresh()
	else:
		_rebuild()
	show()

## Durum değişince (başkaları hamle yaptıkça) çağrılır. Aynı il açıkken panel
## baştan kurulmaz: sadece kaydırılan içerik yenilenir, kaydırma kutusu yerinde
## kaldığı için oyuncunun kaydırdığı yer korunur (en üste zıplamaz).
func refresh() -> void:
	if province_id == "" or not is_inside_tree():
		return
	if _body == null or not is_instance_valid(_body) or _built_for != province_id:
		_rebuild()
		return
	var keep := _scroll.scroll_vertical
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	PopupKit.embedded = true
	_build_sections()
	PopupKit.embedded = false
	_scroll.scroll_vertical = keep
	if is_visible_in_tree():
		_fit.call_deferred()
		_restore_scroll.call_deferred(keep)

## Bu panelin içeriğinin kurulduğu il (başka ile geçince baştan kurulur).
var _built_for: String = ""

## Paneli baştan kurar (yeni il): başlık, kaydırma kutusu ve bölümler.
func _rebuild() -> void:
	if province_id == "" or not is_inside_tree():
		return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_built_for = province_id
	# 0.0.272: sağ panelde OYUN KARTI (bkz. InspectCard); şerit de kayar.
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_scroll = SmoothScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	# Sağda kaydırma çubuğuna yer: içerik çubuğun altında kalmasın.
	var gutter := MarginContainer.new()
	gutter.add_theme_constant_override("margin_right", int(UiTheme.d(14)))
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(gutter)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", int(UiTheme.d(8)))
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_child(_body)
	_build_sections()
	if is_visible_in_tree():
		_fit.call_deferred()

func _build_sections() -> void:
	InspectCard.fill_province(_body, province_id, func():
		hide()
		closed.emit())

## İçerik yeniden ölçülünce kaydırma sınırı geçici olarak küçülebilir:
## konum bir kez daha yazılır.
func _restore_scroll(value: int) -> void:
	if value > 0 and _scroll != null and is_instance_valid(_scroll):
		_scroll.scroll_vertical = value
