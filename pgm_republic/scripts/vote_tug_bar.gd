class_name VoteTugBar
extends VBoxContainer
## MECLİS OYLAMA GÖSTERGESİ (0.0.257): meclis diyagramının altında, oylama
## sürerken. EVET soldan (yeşil), HAYIR sağdan (kırmızı) dolar; ortada
## henüz oy vermeyenler (gri) ve çekimserler (sarı, ortada). Anayasa
## oylamasında 2/3 eşiği altın çizgiyle. Altta tek satır durum: kim önde.
## Boyutlar diyagramın genişliğiyle orantılı (oylama büyütmesinde büyür).

## Olağan boyda (sağ sütun) yayın genişliği: puntolar buna göre ölçeklenir.
const BAR_REF_WIDTH := 202.0
## Çubuk bu diyagramın yayıyla aynı genişlikte, ortalı.
var diagram: Control
## Konsept A .vbar: yuvarlak iz; soldan yeşil EVET, ortada gri çekimser,
## sağdan kırmızı HAYIR; ortada lacivert çizgi. Altta simge + sayı satırı.
const COLOR_YES := Color("21B36B")
const COLOR_NO := Color("FF5D5D")

var _bar: Control
var _status: HBoxContainer
var _counts: Dictionary = {}
var _yes := 0
var _no := 0
var _abstain := 0
var _total := 0
var _threshold := -1
var _font_size := 12

func _init() -> void:
	add_theme_constant_override("separation", 5)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar = Control.new()
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.custom_minimum_size = Vector2(0, 14)
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	_status = HBoxContainer.new()
	_status.alignment = BoxContainer.ALIGNMENT_CENTER
	_status.add_theme_constant_override("separation", 18)
	_status.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_status)
	for key in [["yes", "check", COLOR_YES], ["abstain", "dash", UiTheme.TEXT_MUTED], ["no", "x", COLOR_NO], ["pending", "clock", UiTheme.INK], ["need", "target", UiTheme.GOLD.darkened(0.25)]]:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 4)
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var icon := UiIcons.rect(String(key[1]), 13.0, key[2], 2.8)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		item.add_child(icon)
		var label := Label.new()
		label.add_theme_font_override("font", UiTheme.mono(true))
		label.add_theme_color_override("font_color", UiTheme.INK)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(label)
		_status.add_child(item)
		_counts[key[0]] = item
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER

func _set_count(key: String, value: int, shown: bool = true) -> void:
	var item := _counts[key] as HBoxContainer
	item.visible = shown
	var label := item.get_child(1) as Label
	label.text = str(value)
	label.add_theme_font_size_override("font_size", _font_size)
	var icon := item.get_child(0) as Control
	icon.custom_minimum_size = Vector2(_font_size + 1, _font_size + 1)

## Oylamanın anlık durumu (GovernmentManager'dan).
func refresh() -> void:
	var totals := GovernmentManager.vote_seat_totals()
	_yes = totals.x
	_no = totals.y
	_abstain = GovernmentManager.abstain_seats()
	_total = maxi(1, GovernmentManager.total_seats())
	_threshold = GovernmentManager.constitution_threshold_seats() if GovernmentManager.proposal_kind == GovernmentManager.KIND_CONSTITUTION else -1
	var lead := _yes - _no
	var text := ""
	if _threshold > 0:
		if _yes >= _threshold:
			text = L.t("2/3 sağlandı · kabul")
		else:
			text = L.t("kabul için %d oy daha (2/3 = %d)") % [_threshold - _yes, _threshold]
	elif lead > 0:
		text = L.t("EVET önde · +%d") % lead
	elif lead < 0:
		text = L.t("HAYIR önde · +%d") % -lead
	else:
		text = L.t("berabere · %d – %d") % [_yes, _no]
	_set_count("yes", _yes)
	_set_count("abstain", _abstain)
	_set_count("no", _no)
	_set_count("pending", maxi(0, _total - _yes - _no - _abstain))
	_set_count("need", maxi(0, _threshold - _yes), _threshold > 0)
	_bar.queue_redraw()

func _process(_delta: float) -> void:
	if visible:
		_fit()

func _fit() -> void:
	var width: float = diagram.arc_width() if diagram != null and diagram.has_method("arc_width") else size.x
	if width <= 0.0:
		return
	# 0.0.391: yazı ve çubuk boyu (şeridin YÜKSEKLİĞİ) diyagramın genişliğinden
	# gelir, yay genişliğinden değil. Büyük oylama görünümünde yay yüksekliğe
	# bağlı: şerit büyüyünce diyagram kısalıyor, yay daralıyor, şerit küçülüyor,
	# diyagram yine uzuyordu; meclis her karede 3 piksel titriyordu (anayasa).
	# Yan sütunda yay zaten genişliğe bağlı (aynı değer); büyük görünümde boylar tavanda.
	var basis: float = maxf(width, diagram.size.x) if diagram != null else width
	var ratio := basis / BAR_REF_WIDTH
	var bar_h := clampf(roundf(10.0 * ratio), 8.0, 16.0)
	var font := clampi(roundi(10.0 * ratio), 10, 15)
	if not is_equal_approx(custom_minimum_size.x, width) or bar_h != _bar.custom_minimum_size.y or font != _font_size:
		custom_minimum_size.x = width
		_bar.custom_minimum_size.y = bar_h
		_font_size = font
		refresh()

func _draw_bar() -> void:
	var r := Rect2(Vector2.ZERO, _bar.size)
	if r.size.x <= 2.0:
		return
	var box := StyleBoxFlat.new()
	box.set_corner_radius_all(int(r.size.y * 0.5))
	box.anti_aliasing = true
	box.bg_color = UiTheme.SLOT
	_bar.draw_style_box(box, r)
	var w := r.size.x
	var yes_w := w * float(_yes) / float(_total)
	var no_w := w * float(_no) / float(_total)
	var ab_w := w * float(_abstain) / float(_total)
	# Dolgular yuvarlak izin içinde kalsın: her parça kendi yuvarlak kutusu.
	if yes_w > 0.5:
		box.bg_color = COLOR_YES
		box.corner_radius_top_right = 0 if yes_w < w - 1.0 else box.corner_radius_top_left
		box.corner_radius_bottom_right = box.corner_radius_top_right
		_bar.draw_style_box(box, Rect2(r.position, Vector2(maxf(yes_w, r.size.y), r.size.y)))
	if no_w > 0.5:
		box = StyleBoxFlat.new()
		box.set_corner_radius_all(int(r.size.y * 0.5))
		box.anti_aliasing = true
		box.bg_color = COLOR_NO
		box.corner_radius_top_left = 0
		box.corner_radius_bottom_left = 0
		var nw := maxf(no_w, r.size.y)
		_bar.draw_style_box(box, Rect2(Vector2(r.end.x - nw, r.position.y), Vector2(nw, r.size.y)))
	if ab_w > 0.0:
		# Çekimserler boşluğun ortasında.
		var gap_start := r.position.x + yes_w
		var gap := w - yes_w - no_w
		_bar.draw_rect(Rect2(Vector2(gap_start + (gap - ab_w) * 0.5, r.position.y), Vector2(ab_w, r.size.y)), UiTheme.ABSTAIN)
	# Orta çizgi (yasada EVET ile HAYIR'ın karşılaştığı yer) ya da anayasa 2/3 eşiği.
	var mark_x := r.position.x + (w * float(_threshold) / float(_total) if _threshold > 0 else w * 0.5)
	_bar.draw_rect(Rect2(mark_x - 1.5, r.position.y - 3.0, 3.0, r.size.y + 6.0), UiTheme.INK)
