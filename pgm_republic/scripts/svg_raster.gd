class_name SvgRaster
extends RefCounted
## SVG dosyalarını ÇALIŞMA ZAMANINDA, istenen ölçekte rasterize eder.
##
## Godot'un normal import hattı bir SVG'yi SABİT bir çözünürlükte tek sefer
## rasterize edip PNG gibi saklar — o çözünürlüğün üstüne büyütülünce
## piksel/blok görünür (fontların aksine, ki onlar her boyut için yeniden
## çizilir). Bu yardımcı, kaynak SVG metnini Image.load_svg_from_string()
## ile İSTENEN ÖLÇEKTE anında rasterize ederek fontlarla aynı mantığı
## uygular: her zaman ihtiyaç duyulan çözünürlükte, matematiksel olarak
## keskin bir sonuç üretir.
##
## 0.0.386 KESKİN DOKU (crisp): tarayıcı gibi simgeyi EKRANIN GERÇEK PİKSEL
## boyunda (1:1) çizer. Doku düzende eski boyunu korur (size override), ama
## içindeki görüntü ekran ölçeğinde (canvas_items germesi) rasterleşir ve
## mipmap'lidir. Pencere boyu değişince (tam ekran vb.) bütün keskin dokular
## kendiliğinden yeni ölçekte yeniden çizilir.

## path: res:// yolu. scale: SVG'nin kendi birimine göre çarpan
## (örn. viewBox 24x24 olan bir ikon için scale=10 -> 240x240 piksel çıktı).
static func load_texture(path: String, scale: float) -> ImageTexture:
	var image := load_image(path, scale)
	if image == null:
		return null
	return ImageTexture.create_from_image(image)

static func load_image(path: String, scale: float) -> Image:
	var svg_text := read_text(path)
	if svg_text == "":
		return null
	var image := Image.new()
	var err := image.load_svg_from_string(svg_text, scale)
	if err != OK:
		push_warning("SVG rasterize edilemedi (%s), hata kodu: %d" % [path, err])
		return null
	return image

static var _text_cache: Dictionary = {}

static func read_text(path: String) -> String:
	if _text_cache.has(path):
		return _text_cache[path]
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("SVG bulunamadı: %s" % path)
		return ""
	var text := file.get_as_text()
	_text_cache[path] = text
	return text

# --- Keskin (ekran çözünürlüğünde) dokular ------------------------------------

## Tasarım biriminin (1280x720 düzen) ekrandaki piksel karşılığı.
static func screen_scale() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return 1.0
	var s := tree.root.get_final_transform().get_scale().x
	# Ekran görüntüsü / sınama betiklerinde pencere küçük olabilir: en az 1.
	return clampf(s, 1.0, 6.0)

static var _live: Dictionary = {}  # key -> {"tex", "svg", "view", "logical", "display"}
static var _live_scale := 0.0
static var _watching := false

## SVG metninden keskin doku. view: SVG'nin kendi genişliği (viewBox birimi),
## logical: dokunun düzendeki boyu (eski dokunun piksel boyu; get_size bunu
## döner), display: simgenin ekranda göründüğü boy (tasarım birimi). Doku
## display x ekran ölçeği pikselde çizilir.
static func crisp(key: String, svg_text: String, view: float, logical: float, display: float) -> ImageTexture:
	if _live.has(key):
		return _live[key]["tex"]
	var entry := {"svg": svg_text, "view": maxf(1.0, view), "logical": maxf(1.0, logical), "display": maxf(1.0, display)}
	var tex := ImageTexture.new()
	entry["tex"] = tex
	if not _render(entry, screen_scale()):
		return null
	_live[key] = entry
	_watch()
	return tex

## Kenarları kırpılıp px x px kareye ortalanmış keskin doku (mod logoları:
## her modun kendi iç boşluğu farklı). Ekran ölçeği değişince yeniden çizilir.
static func crisp_fit(key: String, svg_text: String, view: float, logical: float, display: float) -> ImageTexture:
	if _live.has(key):
		return _live[key]["tex"]
	var entry := {"svg": svg_text, "view": maxf(1.0, view), "logical": maxf(1.0, logical), "display": maxf(1.0, display), "fit": true}
	var tex := ImageTexture.new()
	entry["tex"] = tex
	if not _render(entry, screen_scale()):
		return null
	_live[key] = entry
	_watch()
	return tex

## 0.0.390: SVG çizimi tamamen saydam pikselleri SİYAH (0,0,0,0) bırakır;
## doğrusal süzme ve mipmap bu siyahı kenara karıştırıp logoların çevresinde
## koyu pikseller bırakıyordu. Saydam piksellere komşu rengin yayılması
## (fix_alpha_edges) bunu giderir; ardından mipmap üretilir.
static func finish(image: Image) -> void:
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	image.fix_alpha_edges()
	image.generate_mipmaps()

## SVG'yi dolu kısmı px karesini tam kaplayacak ölçekte DOĞRUDAN çizer
## (büyük çizip küçültmek kenarlarda koyu halka / dalgalanma bırakıyordu).
static func _render_fit(svg_text: String, view: float, px: int) -> Image:
	var scale := float(px) / maxf(1.0, view)
	var probe := Image.new()
	if probe.load_svg_from_string(svg_text, scale) != OK or probe.is_empty():
		return null
	var used := probe.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return null
	scale *= clampf(float(px) / float(maxi(used.size.x, used.size.y)), 0.05, 64.0)
	var image := Image.new()
	if image.load_svg_from_string(svg_text, scale) != OK or image.is_empty():
		return null
	used = image.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return null
	# Yuvarlama yüzünden bir piksel taşarsa ortadan kırpılır.
	var w := mini(used.size.x, px)
	var h := mini(used.size.y, px)
	used = Rect2i(used.position + (used.size - Vector2i(w, h)) / 2, Vector2i(w, h))
	var canvas := Image.create_empty(px, px, false, Image.FORMAT_RGBA8)
	if image.get_format() != Image.FORMAT_RGBA8:
		image.convert(Image.FORMAT_RGBA8)
	canvas.blit_rect(image, used, (Vector2i(px, px) - used.size) / 2)
	return canvas

## Dosyadaki SVG için keskin doku (bkz. crisp).
static func crisp_file(path: String, logical: float, display: float) -> ImageTexture:
	var text := read_text(path)
	if text == "":
		return null
	return crisp("file:%s@%.1f@%.1f" % [path, logical, display], text, view_size(text), logical, display)

static func _render(entry: Dictionary, scale: float) -> bool:
	var px := maxf(2.0, ceilf(float(entry["display"]) * scale))
	var image: Image = null
	if bool(entry.get("fit", false)):
		image = _render_fit(String(entry["svg"]), float(entry["view"]), int(px))
	else:
		image = Image.new()
		if image.load_svg_from_string(String(entry["svg"]), px / float(entry["view"])) != OK or image.is_empty():
			image = null
	if image == null:
		return false
	finish(image)
	var tex: ImageTexture = entry["tex"]
	tex.set_image(image)
	# Düzendeki boy değişmez (oran korunur).
	var aspect := float(image.get_height()) / maxf(1.0, float(image.get_width()))
	var logical := float(entry["logical"])
	tex.set_size_override(Vector2i(maxi(1, roundi(logical)), maxi(1, roundi(logical * aspect))))
	return true

static func _watch() -> void:
	if _watching:
		return
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	_watching = true
	_live_scale = screen_scale()
	tree.root.size_changed.connect(func(): _on_resize.call_deferred())

static func _on_resize() -> void:
	var s := screen_scale()
	if absf(s - _live_scale) < 0.04:
		return
	_live_scale = s
	for key in _live:
		_render(_live[key], s)

## SVG belgesinin çizim genişliği: load_svg_from_string ölçeği bu genişliğe
## uygulanır (<svg> etiketindeki width; yoksa viewBox genişliği; yoksa 24).
static func view_size(svg_text: String) -> float:
	var start := svg_text.find("<svg")
	var tag := svg_text.substr(start, svg_text.find(">", start) - start + 1) if start != -1 else svg_text
	var w := RegEx.create_from_string("\\swidth\\s*=\\s*['\"]([\\d.]+)")
	var m := w.search(tag)
	if m != null:
		return maxf(1.0, float(m.get_string(1)))
	var vb := RegEx.create_from_string("viewBox\\s*=\\s*['\"]\\s*([-\\d.]+)[\\s,]+([-\\d.]+)[\\s,]+([\\d.]+)[\\s,]+([\\d.]+)")
	m = vb.search(tag)
	if m != null:
		return maxf(1.0, float(m.get_string(3)))
	return 24.0
