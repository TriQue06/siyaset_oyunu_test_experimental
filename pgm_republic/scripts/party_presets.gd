extends Node
## Autoload. Parti kurulum ekranındaki ikon ve renk katalogları.
##
## İkonlar Google Material Symbols SVG'leri (24dp viewBox). Godot'un sabit
## çözünürlüklü import'una güvenmek yerine SvgRaster ile ÇALIŞMA ZAMANINDA,
## her kullanım yerinin gerçekten ihtiyaç duyduğu piksel boyutunda rasterize
## ediyoruz (küçük ızgara ikonu ile ekranı kaplayan kocaman önizleme farklı
## çözünürlük ister) — böylece hiçbir yerde piksel/blok görünmez.

const ICONS_DIR := "res://assets/icons"
const ICON_NATIVE_SIZE := 24.0  # kaynak SVG'lerin viewBox boyutu (24dp)

# Parti (arka plan) renkleri. İkon rengi her zaman beyazdır.
const COLORS: Array[Color] = [
	Color("F2D31F"), # sarı
	Color("F0A824"), # sarı-turuncu
	Color("F2741F"), # turuncu
	Color("F2132A"), # kırmızı
	Color("A63260"), # bordo
	Color("F23F87"), # fuşya
	Color("E340D3"), # eflatun
	Color("B435DE"), # mor
	Color("7C43D1"), # indigo
	Color("2B4BAB"), # lacivert
	Color("209FE3"), # mavi
	Color("27D2DB"), # turkuaz
	Color("A3C94B"), # limon sarısı
	Color("40C754"), # yeşil
	Color("34A37C"), # su yeşili
	Color("C7724E"), # kahverengi
	Color("A9B0B8"), # açık gri
	Color("474E54"), # koyu gri
]

## İkon dosyaları DÜZ .svg: her görüntüleyici/editör açabilsin diye. Godot
## bunları dokuya çevirmesin diye her birinin .import dosyası importer="keep"
## ("olduğu gibi dışa aktar") — oyun onları çalışma anında SvgRaster ile
## ihtiyaç duyulan boyutta kendisi rasterize ediyor.
const ICON_EXTENSION := "svg"

var icon_paths: Array[String] = []
## İkon seçicinin kategorileri (0.0.354): önce yerleşik "PGM Republic", sonra
## lobide etkin her mod. [{"id", "title", "start", "count"}]
var icon_categories: Array = []
## Yerleşik ikon sayısı (botlar ve rastgele seçim yalnız bunlardan seçer).
var base_icon_count := 0
# "<index>_<pixel_size>" -> ImageTexture (aynı boyut tekrar istenirse yeniden
# rasterize etmeyelim diye önbellek).
var _texture_cache: Dictionary = {}

func _ready() -> void:
	_scan_icons()

func _scan_icons() -> void:
	icon_paths.clear()
	_texture_cache.clear()
	var dir := DirAccess.open(ICONS_DIR)
	if dir != null:
		dir.list_dir_begin()
		var file_name := dir.get_next()
		while file_name != "":
			# Sadece icon_NN.svg: klasördeki başka SVG'ler (ör. para.svg) parti
			# logosu olarak listelenmesin.
			if not dir.current_is_dir() and file_name.begins_with("icon_") \
					and file_name.get_extension().to_lower() == ICON_EXTENSION:
				icon_paths.append(ICONS_DIR.path_join(file_name))
			file_name = dir.get_next()
		dir.list_dir_end()
		icon_paths.sort()

	if icon_paths.is_empty():
		# Bazı export ayarlarında dizin taraması (DirAccess) paketlenmiş
		# kaynaklarda güvenilmez olabiliyor; dosya adları icon_01..icon_NN
		# şeklinde sıralı olduğu için, tarama boş dönerse dosyaların
		# gerçekten var olup olmadığını deneyerek (FileAccess.file_exists)
		# bir yedek liste oluşturuyoruz.
		var i := 1
		while true:
			var candidate := ICONS_DIR.path_join("icon_%02d.%s" % [i, ICON_EXTENSION])
			if not FileAccess.file_exists(candidate):
				break
			icon_paths.append(candidate)
			i += 1
		if not icon_paths.is_empty():
			push_warning("İkon dizini taranamadı, %d ikon yedek listeyle bulundu." % icon_paths.size())
		else:
			push_warning("İkon klasörü bulunamadı: %s" % ICONS_DIR)
	base_icon_count = icon_paths.size()
	icon_categories = [{"id": ContentPacks.BASE, "title": "PGM Republic", "start": 0, "count": base_icon_count}]
	# Etkin modların ikonları yerleşiklerin ARKASINA, mod anahtarı sırasıyla:
	# yerleşik indeksler değişmez; lobideki herkeste aynı modlar etkin olduğu
	# için mod indeksleri de herkeste aynıdır (bkz. ContentPacks).
	for mod in ContentPacks.active_mods():
		var start := icon_paths.size()
		for icon in mod["icons"]:
			icon_paths.append("%s%s/%s" % [ContentPacks.ICON_SCHEME, mod["key"], icon["entry"]])
		if icon_paths.size() > start:
			icon_categories.append({"id": String(mod["key"]), "title": String(mod["name"]),
				"start": start, "count": icon_paths.size() - start})

## Lobide etkin modlar değişti: ikon listesi yeniden kurulur.
func rebuild_icons() -> void:
	_scan_icons()

## İkonun bulunduğu kategorinin sırası (bulunamazsa 0).
func category_of(index: int) -> int:
	for i in icon_categories.size():
		var cat: Dictionary = icon_categories[i]
		if index >= int(cat["start"]) and index < int(cat["start"]) + int(cat["count"]):
			return i
	return 0

func icon_count() -> int:
	return icon_paths.size()

## target_pixel_size: bu ikonun EKRANDA gösterileceği piksel boyutu (kare).
## Küçük bir ızgara ikonu için ~64-96, kocaman bir önizleme için ~400-600
## gibi kullanım yerine göre farklı değerler verilmeli — her biri kendi
## çözünürlüğünde rasterize edilir, tek bir dokuyu büyütüp bulanıklaştırmayız.
## BAĞIMSIZ SİYASETÇİ simgesi (gri zeminde kullanıcı): parti ikonu değil,
## özel indeks. Bağımsızlar bloğu da aynı simgeyi kullanır.
const USER_ICON_INDEX := -10
const USER_ICON_PATH := "res://assets/ui/independent_user.svg"
const INDEPENDENT_COLOR := Color("6E6A80")

## display: logonun ekranda göründüğü boy (tasarım birimi). Verilmezse
## target_pixel_size'ın 3/4'ü varsayılır. 0.0.386: yerleşik SVG logolar
## ekranın gerçek piksel boyunda (1:1) ve mipmap'li çizilir (SvgRaster.crisp);
## düzende boyları target_pixel_size kalır.
func get_icon_texture(index: int, target_pixel_size: int = 128, display: float = -1.0) -> Texture2D:
	if display <= 0.0:
		display = target_pixel_size * 0.75
	if index == USER_ICON_INDEX:
		return SvgRaster.crisp_file(USER_ICON_PATH, target_pixel_size, display)
	if index < 0 or index >= icon_paths.size():
		return null
	if icon_paths[index].get_extension().to_lower() == ICON_EXTENSION and not icon_paths[index].begins_with(ContentPacks.ICON_SCHEME):
		return SvgRaster.crisp_file(icon_paths[index], target_pixel_size, display)
	var key := "%d_%d" % [index, target_pixel_size]
	if _texture_cache.has(key):
		return _texture_cache[key]
	var tex: Texture2D = null
	if icon_paths[index].begins_with(ContentPacks.ICON_SCHEME):
		tex = _load_mod_icon(icon_paths[index], target_pixel_size)
	else:
		tex = _load_bitmap_icon(icon_paths[index])
	if tex != null:
		_texture_cache[key] = tex
	return tex

## Mod ikonu (zipten SVG): kendi viewBox'ına göre istenen boyutta çizilir.
func _load_mod_icon(path: String, target_pixel_size: int) -> Texture2D:
	var text := ContentPacks.icon_svg(path)
	if text == "":
		return null
	# İki kat büyük çizilir, boş kenarları kırpılır ve yerleşik ikonlar gibi
	# karenin tamamını kaplayacak şekilde ortalanır: modların kendi iç boşlukları farklı.
	var image := Image.new()
	if image.load_svg_from_string(text, float(target_pixel_size * 2) / ContentPacks.svg_view_size(text)) != OK or image.is_empty():
		return null
	var used := image.get_used_rect()
	if used.size.x <= 0 or used.size.y <= 0:
		return null
	image = image.get_region(used)
	var fit := float(target_pixel_size) * MOD_ICON_FILL / float(maxi(used.size.x, used.size.y))
	image.resize(maxi(1, int(round(used.size.x * fit))), maxi(1, int(round(used.size.y * fit))), Image.INTERPOLATE_LANCZOS)
	var canvas := Image.create_empty(target_pixel_size, target_pixel_size, false, Image.FORMAT_RGBA8)
	canvas.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()),
		(Vector2i(target_pixel_size, target_pixel_size) - image.get_size()) / 2)
	canvas.generate_mipmaps()
	return ImageTexture.create_from_image(canvas)

## Mod ikonunun kareyi kaplama oranı (yerleşik Material ikonlarına yakın).
const MOD_ICON_FILL := 1.0

## Mod logosu (PNG): dosyadan okunur, boyutu kullanım yerinde sığdırılır.
func _load_bitmap_icon(path: String) -> Texture2D:
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

## Kalıcı logo kimliği ("base:icon_05", "<mod>:<dosya>"): ayar paketleri ve
## kayıtlar indeks yerine bunu saklayabilir (mod sırası değişse de bozulmaz).
func icon_id(index: int) -> String:
	if index < 0 or index >= icon_paths.size():
		return ""
	var path := icon_paths[index]
	if path.begins_with(ICONS_DIR):
		return "%s:%s" % [ContentPacks.BASE, path.get_file().get_basename()]
	return ContentPacks.icon_id_for_path(path)

func icon_index_of(id: String) -> int:
	for i in icon_paths.size():
		if icon_id(i) == id:
			return i
	return -1

func random_icon_index() -> int:
	return randi_range(0, maxi(0, base_icon_count - 1))

## Geçersiz (ör. eski sürümde kaydedilmiş, artık olmayan) ikon indeksini ilk ikona çeker.
func clamp_icon_index(index: int) -> int:
	return index if index >= 0 and index < icon_paths.size() else 0

func random_color() -> Color:
	return COLORS[randi_range(0, COLORS.size() - 1)]
