extends SceneTree
## Başkanlık arayüzü (0.0.371): parti listesindeki adaylık çipleri ve başkan
## mührü, hamlelerdeki BAŞKANLIK düğmesi, adaylık paneli, hükümet panelindeki
## mühür. Ekran görüntüleri user:// altına "pres_ui_*.png".
##   godot --script res://tools/presidency_ui_preview.gd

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
	var gm = root.get_node("GovernmentManager")
	var gp = root.get_node("GovernmentPresets")
	root.get_node("BotManager").set_process(false)
	mm.room_code = ""
	mm.election_threshold = 7.0
	mm.players = {}
	mm.world_settings["presidential"] = 1
	pm.parties = {}
	for i in PARTIES.size():
		var p: Dictionary = PARTIES[i]
		mm.players[i + 1] = {"name": p["leader"], "bot": i > 0}
		pm.parties[i + 1] = {
			"name": p["name"], "icon_index": p["icon"], "icon_color": Color.WHITE,
			"bg_color": Color(p["color"]), "core": (p["core"] as Array).duplicate(), "groups": VoterGroups.start_affinities(p["core"]), "ready": true,
		}
	cm.init_game()
	cm.turn_order = [1, 2, 3, 4, 5, 6]
	cm.current_turn_index = 0
	cm.endorsements = {3: 1, 4: 2, 5: -1}
	cm._hold_election(1, false)
	if not cm.finalists.is_empty():
		cm._count_presidential()
	_check(cm.president != -1, "başkan seçilmedi")
	var assign := {}
	for post in gp.POSTS:
		assign[post["id"]] = cm.president
	gm.result_hold_seconds = 0.0
	gm._apply_government_proposal(cm.president, assign)
	# Sonraki seçim turuna geç: adaylık kararı açık.
	var ballot: int = cm.round_number
	while not GameRules.is_election_round(ballot):
		ballot += 1
	cm.round_number = ballot
	cm.current_turn_index = 1  # sıra başkasında: karar yine verilebilmeli
	cm.endorsements = {3: 1, 4: 2, 5: -1}

	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(30)
	_check(scene._pres_button != null and scene._pres_button.visible, "BAŞKANLIK düğmesi görünmüyor")
	_check(cm.candidate_block_reason(1) == "", "seçim turunda sıra dışı karar verilemiyor: " + cm.candidate_block_reason(1))
	_shot("pres_ui_board")
	scene._on_pres_button_pressed()
	await _frames(20)
	_check(scene._pres_panel != null and scene._pres_panel.visible, "panel açılmadı")
	_shot("pres_ui_panel")
	# Destek ver: panel yenilenir, parti listesinde çip değişir.
	cm.select_candidate(2)
	await _frames(4)
	_check(cm.endorsement(1) == 2, "destek seçimi uygulanmadı")
	await _frames(20)
	_shot("pres_ui_endorse")
	scene._close_pres_panel()
	# Seçim turu dışında: kilitli.
	cm.round_number = ballot + 1
	cm._push_state({"type": "presidential_choice"})
	await _frames(10)
	_check(cm.candidate_block_reason(1) != "", "seçim turu dışında karar verilebiliyor")
	scene._on_pres_button_pressed()
	await _frames(20)
	_shot("pres_ui_locked")
	print("=== PREVIEW DONE (%d hata) ===" % _failures)
	quit(1 if _failures > 0 else 0)
