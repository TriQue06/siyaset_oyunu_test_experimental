extends SceneTree
## BAŞKANLIK PROTOKOLÜ ARAYÜZÜ (0.0.377): hamlelerdeki BAŞKANLIK düğmesi,
## protokol ekranı (kabine, partiler, gelen teklifler), teklif hazırlama,
## ortak olunan protokol görünümü. Ekran görüntüleri user:// altına "pres_ui_*.png".
##   PREVIEW_SIZE=1280x720 godot --path . --script res://tools/presidency_ui_preview.gd

const PARTIES := [
	{"name": "Yeni Yol", "leader": "Sen", "color": "F20C1F", "icon": 0, "core": ["isveren", "milliyetci"]},
	{"name": "Halkçı", "leader": "Bot Ayşe", "color": "1C48C9", "icon": 5, "core": ["isci", "milliyetci"]},
	{"name": "Millet", "leader": "Bot Mehmet", "color": "F2920C", "icon": 12, "core": ["dindar", "milliyetci"]},
	{"name": "Özgürlük", "leader": "Bot Deniz", "color": "8C21C2", "icon": 20, "core": ["isveren", "ilerici"]},
	{"name": "Yeşiller", "leader": "Bot Can", "color": "29A33D", "icon": 6, "core": ["isci", "ozerkci"]},
	{"name": "Anadolu", "leader": "Bot Elif", "color": "13DBED", "icon": 30, "core": ["dindar", "ozerkci"]},
]

var _failures := 0

func _check(ok: bool, text: String) -> void:
	if not ok:
		_failures += 1
		print("  [HATA] ", text)

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var path := "%s/%s.png" % [OS.get_user_data_dir(), name]
	root.get_texture().get_image().save_png(path)
	print("screenshot: ", path)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	await process_frame
	if OS.get_environment("PREVIEW_LANG") != "":
		root.get_node("GameSettings").language = OS.get_environment("PREVIEW_LANG")
		TranslationServer.set_locale(OS.get_environment("PREVIEW_LANG"))
	var forced := OS.get_environment("PREVIEW_SIZE")
	if forced != "":
		var parts := forced.split("x")
		for i in 3:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(int(parts[0]), int(parts[1])))
			await process_frame
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	root.get_node("BotManager").set_process(false)
	mm.room_code = ""
	mm.election_threshold = 7.0
	mm.players = {}
	mm.world_settings["presidential"] = 1
	pm.parties = {}
	var me: int = root.multiplayer.get_unique_id()
	var ids := [me, 2, 3, 4, 5, 6]
	for i in PARTIES.size():
		var p: Dictionary = PARTIES[i]
		mm.players[ids[i]] = {"name": p["leader"], "bot": i > 0}
		pm.parties[ids[i]] = {
			"name": p["name"], "icon_index": p["icon"], "icon_color": Color.WHITE,
			"bg_color": Color(p["color"]), "core": (p["core"] as Array).duplicate(), "groups": VoterGroups.start_affinities(p["core"]), "ready": true,
		}
	cm.init_game()
	cm.turn_order = ids.duplicate()
	cm.current_turn_index = 1
	# Bize iki teklif; biz Millet'e teklif verdik, Anadolu ortağımız.
	cm._apply_protocol_action(2, "offer", me, ["ministry_labor", "ministry_health"])
	cm._apply_protocol_action(4, "offer", me, ["ministry_foreign"])
	cm._apply_protocol_action(me, "offer", 6, ["ministry_agriculture", "ministry_interior"])
	cm._apply_protocol_action(6, "accept", me)
	cm._apply_protocol_action(me, "offer", 3, ["ministry_education"])
	cm._apply_protocol_action(5, "accept", 2) # teklif yok: olmamalı
	_check(cm.protocol_owner_of(6) == me, "Anadolu ortak olmalı")

	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(30)
	_check(scene._pres_button != null and scene._pres_button.visible, "BAŞKANLIK düğmesi görünmüyor")
	_shot("pres_ui_board")
	scene._on_pres_button_pressed()
	await _frames(20)
	_check(scene._pres_panel != null and scene._pres_panel.visible, "protokol ekranı açılmadı")
	_shot("pres_ui_protocol")
	# Teklif hazırla: Yeşiller + iki bakanlık.
	scene._pres_panel._on_party_pressed(5)
	scene._pres_panel._on_post_pressed("ministry_finance")
	scene._pres_panel._on_post_pressed("ministry_justice")
	await _frames(10)
	_shot("pres_ui_draft")
	scene._pres_panel._on_send_pressed()
	await _frames(6)
	_check(cm.protocol_offers(me).has(5), "teklif gönderilmedi")
	# Başka protokole katıl: önce ortağımız çekilmeli.
	cm._apply_protocol_action(6, "leave")
	cm._apply_protocol_action(me, "cancel", 3)
	cm._apply_protocol_action(me, "cancel", 5)
	cm.protocol_action("accept", 2)
	await _frames(10)
	_check(cm.protocol_owner_of(me) == 2, "teklif kabul edilmedi")
	scene._refresh_pres_button()
	await _frames(10)
	_shot("pres_ui_member")
	print("=== PREVIEW DONE (%d hata) ===" % _failures)
	quit(1 if _failures > 0 else 0)
