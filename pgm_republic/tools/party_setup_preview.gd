extends SceneTree
## Parti kurma sihirbazı önizlemesi + testi: dört adım, aday kartı, renk kilidi,
## hazır akışı, oda sahibinin bot
## düzenlemesi. Ekran görüntüleri user:// içine party_setup_<adım>.png.
##   godot --resolution 1600x900 --path . --script res://tools/party_setup_preview.gd

var fails := 0

func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		fails += 1
	print("  %s %s%s" % ["[OK] " if ok else "[HATA]", label, ("  -> " + detail) if detail != "" else ""])

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/party_setup_%s.png" % [OS.get_user_data_dir(), name])

func _initialize() -> void:
	await process_frame
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var gmap = root.get_node("GameMap")
	gmap.generate_new(4242)
	var colors: Array = load("res://scripts/party_presets.gd").COLORS
	var me: int = root.multiplayer.get_unique_id()
	mm.room_code = ""
	mm.owner_id = me
	mm.players = {me: {"name": "Barış"}, 77: {"name": "Ayşe"}}
	pm.parties = {77: {"name": "Yeşiller", "icon_index": 2, "icon_color": Color.WHITE, "bg_color": colors[0], "core": ["isci", "dindar"], "groups": VoterGroups.start_affinities(["isci", "dindar"]), "ready": true}}
	pm.politicians = {}
	pm.my_politician = {}
	for i in 3:
		var id: int = mm.BOT_ID_BASE - i
		mm.players[id] = {"name": "Bot %d" % i, "bot": true}
		pm.add_bot_party(id)
		check("bot %d oyuncunun rengini almadi" % i, not Color(pm.parties[id]["bg_color"]).is_equal_approx(colors[0]))

	var scene: Node = (load("res://scenes/PartySetup.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(6)
	check("sihirbaz ilk adimda", scene._step == 0)
	check("odada 5 oyuncu", scene._players_list.get_child_count() == 5, str(scene._players_list.get_child_count()))
	check("eksikken hazir olunamaz", not scene._missing_steps().is_empty())

	check("iki adim var, siyasetci adimi yok", scene.STEP_COUNT == 2 and not scene.STEP_TITLES.has("Siyasetçi") and not scene.STEP_TITLES.has("Meslek"))
	check("siyasetci alanlari yok", scene.get("_first_edit") == null and scene.get("_gender") == null)
	check("adim aciklamasi yok", scene.get("_step_hint") == null)
	var PP = load("res://scripts/politician_presets.gd")
	check("aday kartinda takma ad", _has_text(scene._card_box, "Barış"), _texts(scene._card_box))
	check("ekranda takma ad, bot adi Bot N", PP.display_name(me) == "Barış" and PP.display_name(mm.BOT_ID_BASE) == "Bot 0")

	scene._name_edit.text = "Deneme"
	scene._on_party_name_changed("Deneme")
	await _frames(3)
	check("benim rengim Ayse'ninkinden farkli", not Color(pm.parties[me]["bg_color"]).is_equal_approx(colors[0]))
	pm.set_my_party("Deneme", 1, Color.WHITE, colors[0], scene._core)
	check("baskasinin rengi reddedildi", not Color(pm.parties[me]["bg_color"]).is_equal_approx(colors[0]))
	var bot: int = mm.BOT_ID_BASE
	var bot_color: Color = pm.parties[bot]["bg_color"]
	scene._on_color_selected(colors.find(bot_color))
	await _frames(2)
	check("botun rengini aldim", Color(pm.parties[me]["bg_color"]).is_equal_approx(bot_color))
	check("bot baska renge gecti", not Color(pm.parties[bot]["bg_color"]).is_equal_approx(bot_color))
	scene._on_icon_selected(6)
	await _frames(3)
	check("logo secildi", int(pm.parties[me]["icon_index"]) == 6)
	_shot("3_kimlik")

	check("secmen adimi gorulmeden hazir olunamaz", not scene._step_done(1))
	scene._show_step(1)
	# Rastgele çekirdekte "genc" varsa basmak onu çıkarırdı: tek gruptan başla.
	scene._core = ["isci"]
	scene._on_core_pressed("genc")
	await _frames(3)
	check("cekirdek gecerli ve partide", VoterGroups.is_valid_core(pm.parties[me]["core"]) and pm.parties[me]["core"].has("genc"))
	check("her adim tamam", scene._missing_steps().is_empty(), str(scene._missing_steps()))
	_shot("4_secmen")

	# Oda sahibi bot düzenler.
	var my_before: Dictionary = pm.parties[me].duplicate()
	var edited_bot: int = mm.BOT_ID_BASE - 1
	scene._start_editing(edited_bot)
	await _frames(3)
	check("bot duzenlemede ilk adim", scene._step == 0 and scene._editing_bot())
	scene._name_edit.text = "Robotlar"
	scene._on_party_name_changed("Robotlar")
	scene._on_icon_selected(3)
	await _frames(3)
	var bot_party: Dictionary = pm.parties[edited_bot]
	check("oda sahibi botun adini ve logosunu degistirdi", bot_party["name"] == "Robotlar" and int(bot_party["icon_index"]) == 3, str(bot_party))
	check("kendi partim degismedi", pm.parties[me]["name"] == my_before["name"] and int(pm.parties[me]["icon_index"]) == int(my_before["icon_index"]))
	_shot("bot")
	scene._start_editing(-1)
	await _frames(3)
	check("kendime donunce taslak geri geldi", scene._party_name == "Deneme"
		and scene._name_edit.text == "Deneme" and scene._step == 1)

	# Hazır: siyasetçi + parti birlikte; kilitliyken içerik kapalı.
	scene._on_next_pressed()
	await _frames(3)
	check("hazir oldum", pm.is_ready(me) and scene._is_locked and scene._blocker.visible)
	_shot("hazir")
	scene._on_next_pressed()
	await _frames(2)
	check("hazirligi iptal ettim", not pm.is_ready(me) and not scene._is_locked)

	# Sahne yeniden açılınca (geri dönüş / yeniden bağlanma) taslak yerinde.
	scene.queue_free()
	await _frames(2)
	var again: Node = (load("res://scenes/PartySetup.tscn") as PackedScene).instantiate()
	root.add_child(again)
	await _frames(4)
	check("yeniden acilinca secimler yerinde", again._party_name == "Deneme")
	mm.owner_id = 77
	check("oda sahibi olmayan bot partisini degistiremez", (func():
		pm.set_bot_party(edited_bot, "Hacker", 0, colors[1]); return pm.parties[edited_bot]["name"] == "Robotlar").call())
	print("=== PARTY SETUP PREVIEW: %s ===" % ("PASS" if fails == 0 else "%d HATA" % fails))
	quit()

func _has_text(node: Node, text: String) -> bool:
	if node is Label and (node as Label).text.contains(text):
		return true
	for child in node.get_children():
		if _has_text(child, text):
			return true
	return false

func _texts(node: Node) -> String:
	var out := ""
	if node is Label:
		out += (node as Label).text + "|"
	for child in node.get_children():
		out += _texts(child)
	return out
