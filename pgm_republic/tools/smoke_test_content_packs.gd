extends SceneTree
## MOD VE İÇERİK PAKETİ TESTİ (0.0.354): zip/klasör mod taraması, mod_info.json,
## lobide etkinleştirme (sürüm, eksik oyuncu), ikon kategorileri, ayar paketi.
##   godot --headless --path . --script res://tools/smoke_test_content_packs.gd

const TEST_DIR := "user://test_mods"

var _failed := 0

func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		_failed += 1
	print("  [%s]  %s%s" % ["OK" if ok else "HATA", label, ("  -> " + detail) if detail != "" else ""])

func _initialize() -> void:
	await process_frame
	var mm = root.get_node("MultiplayerManager")
	var presets = root.get_node("PartyPresets")
	var CP = load("res://scripts/content_packs.gd")
	var PP = load("res://scripts/politician_presets.gd")
	var LP = load("res://scripts/lobby_preset.gd")
	print("=== ICERIK PAKETLERI ===")

	# Varsayılan: lobide etkin mod yok, ağ imzası yalnız sürüm.
	CP.mods_dir = TEST_DIR
	_remove_dir(TEST_DIR)
	CP.scan()
	check("mod yok", CP.installed().is_empty() and CP.active_mods().is_empty())
	check("ag imzasi = oyun surumu", mm.network_signature() == mm.game_version(), mm.network_signature())
	var base_icons: int = presets.icon_count()
	check("logo kimligi kalici", presets.icon_id(0).begins_with("base:") and presets.icon_index_of(presets.icon_id(4)) == 4)
	check("tek kategori: PGM Republic", presets.icon_categories.size() == 1 and presets.icon_categories[0]["title"] == "PGM Republic")

	# Portre alanı: biçim temizlenir, bozuk kimlik boş kalır.
	var data: Dictionary = PP.make("Ayla", "Gökyelken", "gazeteci", "f", "Demo:Ayla Foto")
	check("portre kimligi temizlenir", data["portrait"] == "demo:aylafoto", data["portrait"])
	check("bozuk portre bos kalir", PP.make("A", "B", "gazeteci", "m", "bozuk")["portrait"] == "")
	check("bas harfler", PP.initials(data) == "AG")
	check("cozulemeyen portrenin dokusu yok", CP.portrait_texture("base:yok") == null and not CP.has_portrait("base:yok"))

	# mod_info.json doğrulaması.
	check("gecerli bilgi", CP.parse_info('{"id": "Türk_Mod", "name": "Türkçe İsim", "version": "1.0"}').get("key", "") == "trk_mod@1.0"
		and CP.parse_info('{"id": "a", "name": "Türkçe İsim", "version": "1.0"}')["name"] == "Türkçe İsim")
	check("surum x.x olmali", CP.parse_info('{"id": "a", "version": "1"}').is_empty() and CP.parse_info('{"id": "a", "version": "1.0.2"}').is_empty()
		and CP.parse_info('{"id": "a", "version": "v1.0"}').is_empty() and not CP.parse_info('{"id": "a", "version": "2.13"}').is_empty())

	# Örnek modlar: aynı modun iki sürümü (zip) + bir klasör modu + bozuk zip.
	DirAccess.make_dir_recursive_absolute(TEST_DIR)
	var svg := FileAccess.get_file_as_string("res://assets/icons/icon_01.svg")
	_make_zip(TEST_DIR.path_join("demo_1.0.zip"), {"id": "demo", "name": "Deneme Modu", "version": "1.0"}, ["kalkan.svg", "yildiz.svg"], svg)
	_make_zip(TEST_DIR.path_join("demo_2.0.zip"), {"id": "demo", "name": "Deneme Modu", "version": "2.0"}, ["kalkan.svg"], svg)
	_make_zip(TEST_DIR.path_join("bozuk.zip"), {"id": "bozuk", "version": "1"}, ["x.svg"], svg)
	DirAccess.make_dir_recursive_absolute(TEST_DIR.path_join("klasor_mod/ikonlar"))
	var info := FileAccess.open(TEST_DIR.path_join("klasor_mod/mod_info.json"), FileAccess.WRITE)
	info.store_string(JSON.stringify({"id": "klasor", "name": "Klasör", "version": "0.1"}))
	info.close()
	var icon := FileAccess.open(TEST_DIR.path_join("klasor_mod/ikonlar/a.svg"), FileAccess.WRITE)
	icon.store_string(svg)
	icon.close()
	CP.scan()
	check("iki surum yan yana + klasor modu, bozuk atlandi", CP.installed_keys() == ["demo@1.0", "demo@2.0", "klasor@0.1"], str(CP.installed_keys()))
	check("zip ikonlari okundu", (CP.find("demo@1.0")["icons"] as Array).size() == 2)
	check("mod adi Turkce", CP.find("demo@1.0")["name"] == "Deneme Modu")

	# Çevrim dışı lobi: oda sahibi modu etkinleştirir.
	mm.start_offline("Barış")
	check("oyuncunun yuklu modlari kayitli", (mm.players[mm.owner_id]["mods"] as Array).has("demo@1.0"))
	mm.set_mod_active("demo@1.0", true)
	check("mod etkin", mm.active_mods == ["demo@1.0"], str(mm.active_mods))
	check("ikon kategorisi eklendi", presets.icon_categories.size() == 2 and presets.icon_categories[1]["title"] == "Deneme Modu"
		and int(presets.icon_categories[1]["start"]) == base_icons and int(presets.icon_categories[1]["count"]) == 2)
	check("mod ikonu cizilir", presets.get_icon_texture(base_icons, 64) != null)
	check("mod ikon kimligi", presets.icon_id(base_icons) == "demo:kalkan", presets.icon_id(base_icons))
	check("kategori bulunur", presets.category_of(base_icons + 1) == 1 and presets.category_of(0) == 0)
	check("rastgele ikon yalniz yerlesik", range(40).all(func(_i): return presets.random_icon_index() < base_icons))
	mm.set_mod_active("demo@2.0", true)
	check("ayni modun tek surumu etkin", mm.active_mods == ["demo@2.0"], str(mm.active_mods))
	mm.set_mod_active("klasor@0.1", true)
	check("iki mod etkin, anahtar sirasi", mm.active_mods == ["demo@2.0", "klasor@0.1"] and presets.icon_categories.size() == 3)

	# Odada modu olmayan oyuncu: etkinleştirilemez, katılınca etkin olan kapanır.
	mm.players[77] = {"name": "Ali", "mods": ["demo@2.0"]}
	check("eksik oyuncu listelenir", mm.mod_missing_players("klasor@0.1") == ["Ali"])
	mm._prune_active_mods()
	check("eksik mod kapandi", mm.active_mods == ["demo@2.0"], str(mm.active_mods))
	mm.set_mod_active("klasor@0.1", true)
	check("eksik oyuncu varken etkinlesmez", mm.active_mods == ["demo@2.0"])
	mm.set_mod_active("demo@2.0", false)
	check("kapatilinca ikonlar eski haline doner", mm.active_mods.is_empty() and presets.icon_count() == base_icons)
	mm.players.erase(77)
	mm.set_mod_active("demo@1.0", true)
	mm._reset_state()
	check("lobi sifirlaninca mod kapanir", mm.active_mods.is_empty() and presets.icon_count() == base_icons)
	_remove_dir(TEST_DIR)
	CP.mods_dir = "user://mods"
	CP.scan()

	# Ayar paketi: yakala -> JSON -> değiştir -> uygula -> eski ayarlar geri gelir.
	print("=== AYAR PAKETI ===")
	mm.start_offline("Barış")
	var pack: Dictionary = LP.capture("Test")
	pack["lobby"]["threshold"] = 7.0
	pack["lobby"]["vote_seconds"] = 45
	pack["lobby"]["away_mode"] = mm.AWAY_PASSIVE
	pack["lobby"]["map_seed"] = "12345"
	pack["lobby"]["world"]["turn_seconds"] = 90
	pack["lobby"]["world"]["province_seats"] = 400
	var parsed: Dictionary = LP.from_json(LP.to_json(pack))
	check("paket JSON gidis-donusu", not parsed.is_empty() and parsed["title"] == "Test")
	check("paket uygulanir", LP.apply(parsed))
	check("baraj", is_equal_approx(mm.election_threshold, 7.0), str(mm.election_threshold))
	check("oylama suresi", mm.vote_timeout == 45)
	check("dusen oyuncu ayari", mm.away_mode == mm.AWAY_PASSIVE)
	check("harita tohumu", mm.map_seed == "12345")
	check("dunya ayarlari (JSON sayilari)", int(mm.world_settings["turn_seconds"]) == 90 and int(mm.world_settings["province_seats"]) == 400,
		str(mm.world_settings))
	check("eksik mod isteyen paket uygulanmaz", not LP.apply({"format": 1, "requires": ["yok"], "lobby": {"threshold": 3.0}})
		and is_equal_approx(mm.election_threshold, 7.0))
	check("gelecek surum paketi reddedilir", LP.from_json('{"format": 99}').is_empty())
	var owner: int = mm.owner_id
	mm.owner_id = -5
	check("oda sahibi olmayan paket uygulayamaz", not LP.apply(parsed))
	mm.owner_id = owner
	print("=== ICERIK PAKETLERI: %s ===" % ("PASS" if _failed == 0 else "%d HATA" % _failed))
	quit(1 if _failed > 0 else 0)

func _make_zip(path: String, info: Dictionary, icons: Array, svg: String) -> void:
	var zip := ZIPPacker.new()
	zip.open(path)
	zip.start_file("mod_info.json")
	zip.write_file(JSON.stringify(info).to_utf8_buffer())
	zip.close_file()
	for name in icons:
		zip.start_file(String(name))
		zip.write_file(svg.to_utf8_buffer())
		zip.close_file()
	zip.close()

func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for sub in dir.get_directories():
		_remove_dir(path.path_join(sub))
	for file in dir.get_files():
		dir.remove(file)
	DirAccess.remove_absolute(path)
