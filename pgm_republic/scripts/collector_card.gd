class_name CollectorCard
extends Control
## KONSEPT A KARTI: nadirlik renginde düz gövde (köşe 12), içinde yuvarlak
## köşeli görsel, altında beyaz yazılı ad şeridi; sağ üst köşeden taşan beyaz
## tür rozeti; altında 5 px düz gölge. (Eski: 0.0.322 konsept D açıklaması.)
## KOLEKSİYON KARTI (0.0.322, konsept D): görsel bütün kartı kaplar; çevresinde
## altın çerçeve, köşelerde kart türünün renginde taşlar, sağ üstte türün
## simge pulu, altta türün renginde kurdele üzerinde ad. Büyük boyda (ortaya
## gelen kart) kurdelenin altında etki metni de yazar. Eldeki kartlar ve tur
## başında açılan kart aynı bileşeni kullanır. Tamamen vektör + kart görseli.

const GOLD := Color("F2B632")
const GOLD_LIGHT := Color("FFE08A")
const GOLD_DARK := Color("B58312")
const GOLD_EDGE := Color("7A5608")

var card_type: String = ""
var description: String = ""

var _art_clip: Panel
var _art: TextureRect
var _shade: TextureRect
var _overlay: Control
var _title: Label
var _desc: Label

## size_px: kartın boyu; with_text: kurdelenin altına etki metni yazılır.
static func make(p_card_type: String, size_px: Vector2, with_text: bool = false) -> CollectorCard:
	var card := CollectorCard.new()
	card.card_type = p_card_type
	# Yalnız ilk paragraf (etki); "Seç, sonra ..." gibi kullanım satırları yazmaz.
	card.description = CardPresets.card_description(p_card_type).split(char(10))[0] if with_text else ""
	card.custom_minimum_size = size_px
	card.size = size_px
	return card

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Paketler çerçevesiz: şeffaf zeminli paket görseli olduğu gibi çizilir.
func _is_plain() -> bool:
	return CardPresets.PACKS.has(card_type)

func _ready() -> void:
	if _is_plain():
		# Konsept A .pack: görsel yok, düz vektör paket (_draw_pack).
		resized.connect(queue_redraw)
		return
	_art_clip = Panel.new()
	_art_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_clip.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	add_child(_art_clip)
	_art = TextureRect.new()
	_art.texture = CardPresets.get_card_texture(card_type)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if CardPresets.PACKS.has(card_type) else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_clip.add_child(_art)
	# Alttan koyulaşan geçiş: kurdele ve metin görselin üstünde okunur.
	_shade = TextureRect.new()
	var grad := Gradient.new()
	grad.set_color(0, Color(0.08, 0.05, 0.02, 0.0))
	grad.set_color(1, Color(0.08, 0.05, 0.02, 0.9))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0.45)
	tex.fill_to = Vector2(0, 0.85)
	tex.width = 4
	tex.height = 64
	_shade.texture = tex
	_shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_shade.stretch_mode = TextureRect.STRETCH_SCALE
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art_clip.add_child(_shade)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_title = Label.new()
	_title.text = CardPresets.card_short_title(card_type).replace("\n", " ")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.clip_text = true
	_title.add_theme_font_override("font", UiTheme.body_black())
	_title.add_theme_color_override("font_color", Color.WHITE)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)
	_desc = Label.new()
	_desc.text = description
	_desc.visible = description != ""
	_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.add_theme_color_override("font_color", Color.WHITE)
	_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_desc)
	resized.connect(_layout)
	_layout()

func kind_color() -> Color:
	return CardPresets.rarity_color(card_type, CardFace.color_of(card_type))

## Çerçeve kalınlığı, kurdele yüksekliği vb. kart genişliğine orantılı.
func _frame() -> float:
	return maxf(3.0, size.x * 0.051)

## Ad şeridi: görselin hemen altı (konsept .cn: 5 px üst/alt boşluk).
func _ribbon_rect() -> Rect2:
	var h := maxf(14.0, size.x * 0.2)
	var bottom := size.y * 0.66 if description != "" else size.y
	return Rect2(0, bottom - h, size.x, h)

func _layout() -> void:
	if _art_clip == null:
		return
	var f := _frame()
	var ribbon_top := _ribbon_rect().position.y
	_art_clip.position = Vector2(f, f)
	_art_clip.size = Vector2(size.x - f * 2.0, ribbon_top - f)
	_shade.visible = false
	var clip_style := StyleBoxFlat.new()
	clip_style.bg_color = UiTheme.INK
	clip_style.set_corner_radius_all(int(size.x * 0.08))
	_art_clip.add_theme_stylebox_override("panel", clip_style)
	_art.position = Vector2.ZERO
	_art.size = _art_clip.size
	_shade.position = Vector2.ZERO
	_shade.size = _art_clip.size
	_overlay.position = Vector2.ZERO
	_overlay.size = size
	var ribbon := _ribbon_rect()
	_title.position = ribbon.position + Vector2(f, 0)
	_title.size = Vector2(ribbon.size.x - f * 2.0, ribbon.size.y)
	_title.add_theme_font_size_override("font_size", _title_font_size(ribbon.size.x - f * 2.0, ribbon.size.y))
	_desc.position = Vector2(f + size.x * 0.05, ribbon.end.y + size.y * 0.025)
	_desc.size = Vector2(size.x - (f + size.x * 0.05) * 2.0, size.y - f - _desc.position.y)
	_desc.add_theme_font_size_override("font_size", maxi(9, int(size.x * 0.056)))
	queue_redraw()
	_overlay.queue_redraw()

## Ad kurdeleye tek satırda sığana kadar küçülür.
func _title_font_size(room: float, height: float) -> int:
	var font := UiTheme.mono(true)
	var fsize := int(height * 0.5)
	while fsize > 6 and font.get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > room:
		fsize -= 1
	return fsize

## Konsept A gövdesi: 5 px düz lacivert gölge + nadirlik renginde düz gövde.
func _draw() -> void:
	if _is_plain():
		_draw_pack()
		return
	var r := int(size.x * 0.122)
	var drop := StyleBoxFlat.new()
	drop.bg_color = Color(0.114, 0.169, 0.31, 0.2)
	drop.set_corner_radius_all(r)
	drop.anti_aliasing = true
	draw_style_box(drop, Rect2(Vector2(0, maxf(2.0, size.x * 0.051)), size))
	var body := StyleBoxFlat.new()
	body.bg_color = CardPresets.rarity_color(card_type, GOLD)
	body.set_corner_radius_all(r)
	body.anti_aliasing = true
	draw_style_box(body, Rect2(Vector2.ZERO, size))

## Görselin üstündekiler: sağ üst köşeden taşan beyaz tür rozeti.
func _draw_overlay() -> void:
	var color := kind_color()
	var pr := size.x * 0.133
	var pc := Vector2(size.x + size.x * 0.071 - pr, -size.x * 0.071 + pr)
	_overlay.draw_circle(pc, pr, color, true, -1.0, true)
	_overlay.draw_circle(pc, pr - maxf(1.5, size.x * 0.0255), Color.WHITE, true, -1.0, true)
	CardFace.draw_emblem(_overlay, card_type, pc, pr * 0.55, color)

## KONSEPT A PAKETİ: paketin renginde düz gövde, üstte ve altta dişli kıvrım,
## ortada koyu yuvarlak pano içinde beyaz kart simgesi; altında düz gölge.
func _draw_pack() -> void:
	var w := size.x
	var h := size.y
	if w <= 2.0 or h <= 2.0:
		return
	var color: Color = CardPresets.PACKS.get(card_type, {}).get("color", Color("B07A3E"))
	var crimp := maxf(4.0, h * 0.06)
	var teeth := 7
	var drop := maxf(2.0, w * 0.06)
	for pass_i in 2:
		var off := Vector2(0, drop) if pass_i == 0 else Vector2.ZERO
		var fill := Color(0.114, 0.169, 0.31, 0.2) if pass_i == 0 else color
		var pts := PackedVector2Array()
		# Üst dişler soldan sağa, alt dişler sağdan sola.
		for i in teeth * 2 + 1:
			var x := w * float(i) / float(teeth * 2)
			pts.append(off + Vector2(x, 0.0 if i % 2 == 1 else crimp))
		for i in teeth * 2 + 1:
			var x := w - w * float(i) / float(teeth * 2)
			pts.append(off + Vector2(x, h if i % 2 == 1 else h - crimp))
		draw_colored_polygon(pts, fill)
	# Kıvrım bantları (koyu şerit).
	var band := color.darkened(0.18)
	draw_rect(Rect2(0, crimp, w, maxf(2.0, h * 0.035)), band)
	draw_rect(Rect2(0, h - crimp - maxf(2.0, h * 0.035), w, maxf(2.0, h * 0.035)), band)
	# Orta pano ve kart simgesi.
	var inset := w * 0.16
	var panel := Rect2(inset, h * 0.26, w - inset * 2.0, h * 0.48)
	var box := StyleBoxFlat.new()
	box.bg_color = color.darkened(0.25)
	box.set_corner_radius_all(int(w * 0.1))
	box.anti_aliasing = true
	draw_style_box(box, panel)
	var side := minf(panel.size.x, panel.size.y) * 0.7
	UiIcons.draw(self, "cards", Rect2(panel.get_center() - Vector2(side, side) * 0.5, Vector2(side, side)), Color.WHITE, 2.4)
	# Alt pano altında iki ince çizgi (etiket).
	var line_w := w * 0.42
	draw_rect(Rect2((w - line_w) * 0.5, h * 0.8, line_w, maxf(1.5, h * 0.025)), Color(1, 1, 1, 0.55))
