extends SceneTree
## KABİNE: BAKAN DOSYALARI ekran görüntüleri (0.0.373): açık masa, imza / ret
## mühürleri, veto, sonuç; muhalefet görünümü.
##   PREVIEW_SIZE=1600x900 godot --path . --script res://tools/cabinet_preview.gd
## CABINET_VIEW=opposition: oyuncu muhalefette.

func _initialize() -> void:
	await process_frame
	var forced := OS.get_environment("PREVIEW_SIZE")
	if forced != "":
		var parts := forced.split("x")
		for i in 3:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(int(parts[0]), int(parts[1])))
			await process_frame
	var opposition := OS.get_environment("CABINET_VIEW") == "opposition"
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
	var partner := int(bots[0])
	var main := partner if opposition else me
	var second := int(bots[1]) if opposition else partner
	cm.last_seats = {}
	for pid in cm.turn_order:
		cm.last_seats[int(pid)] = 120
	cm.last_seats[main] = 230
	cm.last_seats[second] = 90
	gm.government = {"pm": main, "deputy_pm": second, "ministry_interior": main, "ministry_foreign": second,
		"ministry_finance": main, "ministry_justice": second, "ministry_education": second, "ministry_health": main,
		"ministry_defense": second, "ministry_agriculture": main, "ministry_labor": second}
	gm.main_gov_peer_id = main
	gm._set_phase(gm.Phase.GOVERNING)
	cm.start_approval()
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 40:
		await process_frame
	if scene.get("_event_fx") != null:
		scene._event_fx.hide()
	cm.last_cabinet = {}
	cm.cabinet_deck = {}
	cm.economy["treasury"] = 240.0
	cm._open_cabinet()
	await create_timer(0.8).timeout
	var dir := OS.get_user_data_dir()
	if not opposition:
		root.get_texture().get_image().save_png("%s/cabinet_open.png" % dir)
		cm.decide_cabinet_file(0, true)
		await create_timer(0.6).timeout
		root.get_texture().get_image().save_png("%s/cabinet_signed.png" % dir)
		cm.decide_cabinet_file(1, false)
		await create_timer(0.6).timeout
		root.get_texture().get_image().save_png("%s/cabinet_veto_choice.png" % dir)
		if cm.cabinet_stage() == "open":
			if cm.can_veto_cabinet_file(me, 2):
				cm.veto_cabinet_file(2)
			else:
				cm.finish_cabinet()
	else:
		root.get_texture().get_image().save_png("%s/cabinet_watch.png" % dir)
		if cm.cabinet_stage() == "open":
			cm.tick(cm.CABINET_TIMEOUT + 0.1)
	await create_timer(1.0).timeout
	root.get_texture().get_image().save_png("%s/cabinet_reveal%s.png" % [dir, "_opp" if opposition else ""])
	print("=== CABINET PREVIEW: %s ===" % dir)
	quit(0)
