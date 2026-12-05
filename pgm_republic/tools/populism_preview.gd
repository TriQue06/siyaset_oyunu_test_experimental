extends SceneTree
## POPÜLİZM VURGUSU ve HÜKÜMET ETİKETLERİ önizlemesi (0.0.380): sol paneldeki
## parti kartı parti renginde yanar; BB / HÜK (İngilizcede PM / GOV) etiketleri,
## başkanlıkta büyük başkan mührü.
##   PREVIEW_SIZE=1280x720 godot --path . --script res://tools/populism_preview.gd
## POP_VIEW=parliament (varsayılan) / president.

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
	var view := OS.get_environment("POP_VIEW")
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	var gm = root.get_node("GovernmentManager")
	root.get_node("BotManager").set_process(false)
	mm.start_offline("Barış")
	for i in 3:
		mm.add_bot()
	mm.start_game()
	pm.set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "ilerici"], true)
	await process_frame
	var me: int = 1
	var bots: Array = cm.turn_order.filter(func(x): return int(x) != me)
	var a := int(bots[0])
	var b := int(bots[1])
	cm.last_seats = {}
	for pid in cm.turn_order:
		cm.last_seats[int(pid)] = 100
	cm.last_seats[me] = 200
	var gov := {"pm": me, "ministry_interior": me, "ministry_foreign": a, "ministry_finance": me, "ministry_justice": a,
		"ministry_education": b, "ministry_health": me, "ministry_defense": a, "ministry_agriculture": me, "ministry_labor": b}
	gm.government = root.get_node("GovernmentPresets").with_deputies(gov)
	gm.main_gov_peer_id = me
	if view == "president":
		cm.president = me
	gm._set_phase(gm.Phase.GOVERNING)
	cm.start_approval()
	cm.populism[me] = me
	cm.populism[b] = b
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 40:
		await process_frame
	if scene.get("_event_fx") != null:
		scene._event_fx.hide()
	scene._rebuild_player_panel()
	await create_timer(0.5).timeout
	root.get_texture().get_image().save_png("%s/populism_%s.png" % [OS.get_user_data_dir(), view if view != "" else "parliament"])
	await create_timer(0.27).timeout
	root.get_texture().get_image().save_png("%s/populism_%s_b.png" % [OS.get_user_data_dir(), view if view != "" else "parliament"])
	print("=== POPULISM PREVIEW ===")
	quit(0)
