class_name ContentPacks
extends RefCounted
## MODLAR (0.0.354): şimdilik yalnız PARTİ İKONU paketleri.
## Oyuncu modu mods klasörüne (%APPDATA%/PGMRepublic/mods) zip olarak atar
## (açılmış klasör de olur). Her modda mod_info.json:
##   {"id": "turkiye_siyasi_partileri", "name": "Türkiye Siyasi Partileri", "version": "1.0"}
##   id: küçük harf, rakam, "_" ve "-"; name: serbest (Türkçe karakter olur);
##   version: "x.x" (ör. 1.0, 2.13).
## Zipteki bütün .svg dosyaları modun parti ikonlarıdır (ad sırasıyla). Aynı
## modun farklı sürümleri yan yana durabilir: anahtar "<id>@<sürüm>".
## Modlar lobi ayarıdır: oda sahibi lobide etkinleştirir, ancak odadaki BÜTÜN
## oyuncularda o modun AYNI sürümü yüklüyse (bkz. MultiplayerManager.active_mods).
## Etkin modların ikonları parti ikonu seçicide kendi kategorisinde çıkar.
## İçerik kimlikleri "<paket>:<ad>" biçimindedir; yerleşik içerik paketi "base".

static var mods_dir := "user://mods"
const INFO := "mod_info.json"
const BASE := "base"
const PORTRAITS_DIR := "res://assets/portraits"
const IMAGE_EXTENSIONS := ["png", "jpg", "jpeg", "webp"]
## Mod ikonlarının sanal yolu: "mod://<anahtar>/<dosya>".
const ICON_SCHEME := "mod://"

## Yüklü modlar: [{id, name, version, key, source, zip, icons: [{name, entry}]}]
static var _mods: Array = []
static var _scanned := false
static var _svg_cache: Dictionary = {}
static var _texture_cache: Dictionary = {}

## Mod klasörünü (yeniden) tarar. Geçersiz modlar atlanır.
static func scan() -> void:
	_mods.clear()
	_svg_cache.clear()
	_texture_cache.clear()
	_scanned = true
	DirAccess.make_dir_recursive_absolute(mods_dir)
	var dir := DirAccess.open(mods_dir)
	if dir == null:
		return
	var seen := {}
	var found: Array = []
	for file in dir.get_files():
		if file.get_extension().to_lower() == "zip":
			found.append(_read_zip(mods_dir.path_join(file)))
	for folder in dir.get_directories():
		found.append(_read_folder(mods_dir.path_join(folder)))
	for mod in found:
		if mod.is_empty() or seen.has(mod["key"]):
			continue
		seen[mod["key"]] = true
		_mods.append(mod)
	_mods.sort_custom(func(a, b): return String(a["key"]) < String(b["key"]))

## mod_info.json içeriğinden kimlik bilgisi; geçersizse {}.
static func parse_info(text: String) -> Dictionary:
	var info = JSON.parse_string(text) if text != "" else null
	if not info is Dictionary:
		return {}
	var id := clean_id(String(info.get("id", "")))
	var version := String(info.get("version", "")).strip_edges()
	var name := String(info.get("name", "")).strip_edges()
	if id == "" or id == BASE or not valid_version(version):
		return {}
	return {"id": id, "name": name if name != "" else id, "version": version, "key": "%s@%s" % [id, version]}

## Sürüm "x.x": iki sayı ve arada nokta.
static func valid_version(version: String) -> bool:
	var parts := version.split(".")
	return parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int() \
		and not parts[0].begins_with("-") and not parts[1].begins_with("-")

static func _read_zip(path: String) -> Dictionary:
	var zip := ZIPReader.new()
	if zip.open(path) != OK:
		return {}
	var files := zip.get_files()
	# mod_info.json kökte ya da tek bir üst klasörün içinde olabilir: en kısa yol.
	var info_entry := ""
	for entry in files:
		if entry.get_file().to_lower() == INFO and (info_entry == "" or entry.length() < info_entry.length()):
			info_entry = entry
	if info_entry == "":
		zip.close()
		return {}
	var mod := parse_info(zip.read_file(info_entry).get_string_from_utf8())
	if mod.is_empty():
		zip.close()
		return {}
	var icons: Array = []
	for entry in files:
		if entry.get_extension().to_lower() == "svg" and not entry.begins_with("__MACOSX") and not entry.get_file().begins_with("."):
			icons.append({"name": clean_id(entry.get_file().get_basename()), "entry": entry})
	zip.close()
	mod["source"] = path
	mod["zip"] = true
	mod["icons"] = _sorted_icons(icons)
	return mod

static func _read_folder(path: String) -> Dictionary:
	var mod := parse_info(FileAccess.get_file_as_string(path.path_join(INFO)))
	if mod.is_empty():
		return {}
	var icons: Array = []
	_collect_svgs(path, "", icons)
	mod["source"] = path
	mod["zip"] = false
	mod["icons"] = _sorted_icons(icons)
	return mod

static func _collect_svgs(root: String, sub: String, out: Array) -> void:
	var dir := DirAccess.open(root.path_join(sub))
	if dir == null:
		return
	for file in dir.get_files():
		if file.get_extension().to_lower() == "svg":
			out.append({"name": clean_id(file.get_basename()), "entry": sub.path_join(file) if sub != "" else file})
	for folder in dir.get_directories():
		_collect_svgs(root, sub.path_join(folder) if sub != "" else folder, out)

static func _sorted_icons(icons: Array) -> Array:
	icons.sort_custom(func(a, b): return String(a["entry"]).naturalnocasecmp_to(String(b["entry"])) < 0)
	# Aynı adlı iki dosya olursa ikincisi atlanır (kimlik çakışmasın).
	var seen := {}
	var out: Array = []
	for icon in icons:
		if icon["name"] == "" or seen.has(icon["name"]):
			continue
		seen[icon["name"]] = true
		out.append(icon)
	return out

## Kimlik parçası: küçük harf, rakam, "_" ve "-" (dosya adı ve ağ için güvenli).
static func clean_id(text: String) -> String:
	var out := ""
	for ch in text.strip_edges().to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-":
			out += ch
	return out.left(48)

## Bu cihazda yüklü bütün modlar (anahtar sırasıyla).
static func installed() -> Array:
	if not _scanned:
		scan()
	return _mods

static func installed_keys() -> Array:
	var out: Array = []
	for mod in installed():
		out.append(String(mod["key"]))
	return out

static func find(key: String) -> Dictionary:
	for mod in installed():
		if mod["key"] == key:
			return mod
	return {}

## Lobide etkin (ve bu cihazda yüklü) modlar, anahtar sırasıyla: ikon
## indeksleri her cihazda aynı çıksın.
static func active_mods() -> Array:
	# Autoload adıyla değil düğümle: araç betikleri bu sınıfı autoload'lardan önce derleyebilir.
	var tree := Engine.get_main_loop() as SceneTree
	var mm: Node = tree.root.get_node_or_null("MultiplayerManager") if tree != null else null
	if mm == null:
		return []
	var keys: Array = (mm.get("active_mods") as Array).duplicate()
	keys.sort()
	var out: Array = []
	for key in keys:
		var mod := find(String(key))
		if not mod.is_empty():
			out.append(mod)
	return out

## Eski ağ imzası alanı: modlar artık lobi ayarı, imzaya girmez.
static func signature() -> String:
	return ""

## Etkin modların ikon yolları (sanal), mod sırasıyla.
static func extra_icon_paths() -> Array:
	var out: Array = []
	for mod in active_mods():
		for icon in mod["icons"]:
			out.append("%s%s/%s" % [ICON_SCHEME, mod["key"], icon["entry"]])
	return out

## Sanal ikon yolunun kalıcı kimliği ("<mod id>:<dosya>"); bulunamazsa "".
static func icon_id_for_path(path: String) -> String:
	if not path.begins_with(ICON_SCHEME):
		return ""
	var rest := path.trim_prefix(ICON_SCHEME)
	var key := rest.get_slice("/", 0)
	var mod := find(key)
	if mod.is_empty():
		return ""
	return "%s:%s" % [mod["id"], clean_id(rest.substr(key.length() + 1).get_file().get_basename())]

## Sanal ikon yolunun SVG metni (önbellekli); okunamazsa "".
static func icon_svg(path: String) -> String:
	if _svg_cache.has(path):
		return _svg_cache[path]
	var text := ""
	if path.begins_with(ICON_SCHEME):
		var rest := path.trim_prefix(ICON_SCHEME)
		var key := rest.get_slice("/", 0)
		var entry := rest.substr(key.length() + 1)
		var mod := find(key)
		if not mod.is_empty():
			if bool(mod["zip"]):
				var zip := ZIPReader.new()
				if zip.open(String(mod["source"])) == OK:
					text = zip.read_file(entry).get_string_from_utf8()
					zip.close()
			else:
				text = FileAccess.get_file_as_string(String(mod["source"]).path_join(entry))
	_svg_cache[path] = text
	return text

## SVG'nin viewBox genişliği (ölçek hesabı için); bulunamazsa fallback.
static func svg_view_size(text: String, fallback: float = 24.0) -> float:
	var regex := RegEx.create_from_string('viewBox\\s*=\\s*"([^"]*)"')
	var found := regex.search(text)
	if found != null:
		var parts := found.get_string(1).replace(",", " ").split(" ", false)
		if parts.size() == 4 and float(parts[2]) > 0.0:
			return float(parts[2])
	return fallback

## Mod klasörünün işletim sistemindeki yolu (klasörü aç düğmesi için).
static func mods_dir_global() -> String:
	DirAccess.make_dir_recursive_absolute(mods_dir)
	return ProjectSettings.globalize_path(mods_dir)

# --- Portreler (yalnız yerleşik; modlar şimdilik portre taşımaz) --------------

## Portre kimliğinin dosya yolu; çözülemezse "".
static func portrait_path(portrait_id: String) -> String:
	var parts := portrait_id.split(":", false, 1)
	if parts.size() != 2 or parts[0] != BASE:
		return ""
	for ext in IMAGE_EXTENSIONS:
		var path := PORTRAITS_DIR.path_join("%s.%s" % [clean_id(parts[1]), ext])
		if ResourceLoader.exists(path) or FileAccess.file_exists(path):
			return path
	return ""

static func has_portrait(portrait_id: String) -> bool:
	return portrait_id != "" and portrait_path(portrait_id) != ""

## Seçilebilir bütün portre kimlikleri (yerleşik).
static func portrait_ids() -> Array:
	var out: Array = []
	var dir := DirAccess.open(PORTRAITS_DIR)
	if dir != null:
		for file in dir.get_files():
			var file_name := file.trim_suffix(".import").trim_suffix(".remap")
			if IMAGE_EXTENSIONS.has(file_name.get_extension().to_lower()):
				var id := "%s:%s" % [BASE, clean_id(file_name.get_basename())]
				if not out.has(id):
					out.append(id)
	return out

## Portre dokusu (önbellekli); yoksa null — çağıran baş harfli rozete düşer.
static func portrait_texture(portrait_id: String) -> Texture2D:
	if portrait_id == "":
		return null
	if _texture_cache.has(portrait_id):
		return _texture_cache[portrait_id]
	var path := portrait_path(portrait_id)
	var texture: Texture2D = null
	if path.begins_with("res://") and ResourceLoader.exists(path):
		texture = load(path) as Texture2D
	elif path != "":
		var image := Image.load_from_file(path)
		if image != null and not image.is_empty():
			texture = ImageTexture.create_from_image(image)
	_texture_cache[portrait_id] = texture
	return texture
