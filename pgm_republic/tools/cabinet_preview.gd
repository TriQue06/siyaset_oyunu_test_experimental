extends SceneTree
## KABİNE: BAKAN DOSYALARI ekran görüntüleri (akış 0.0.379): hazırlık (ortak
## gönderir, başbakan çıkarır), başbakanın kararı, sonuç; muhalefetin bekleme
## ekranı; başkanlıkta hükümet paneli (başkan + yardımcılar).
##   PREVIEW_SIZE=1280x720 godot --path . --script res://tools/cabinet_preview.gd
## CABINET_VIEW=head (varsayılan) / member / opposition / president.

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_user_data_dir(), name])
	print("screenshot: " + name)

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
	var view := OS.get_environment("CABINET_VIEW")
	if view == "":
		view = "head"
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
	var main := me
	var second := a
	var third := b
	if view == "member":
		main = a
		second = me
	elif view == "opposition":
		main = a
		second = b
		third = -1
	cm.last_seats = {}
	for pid in cm.turn_order:
		cm.last_seats[int(pid)] = 100
	cm.last_seats[main] = 200
	cm.last_seats[second] = 90
	var gov := {"pm": main, "ministry_interior": main, "ministry_foreign": second,
		"ministry_finance": main, "ministry_justice": second, "ministry_education": second, "ministry_health": main,
		"ministry_defense": second, "ministry_agriculture": main, "ministry_labor": main}
	gov[root.get_node("GovernmentPresets").deputy_key(second)] = second
	if third != -1:
		gov[root.get_node("GovernmentPresets").deputy_key(third)] = third
		gov["ministry_labor"] = third
	gm.government = gov
	gm.main_gov_peer_id = main
	if view == "president":
		cm.president = main
	gm._set_phase(gm.Phase.GOVERNING)
	cm.start_approval()
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 40:
		await process_frame
	if scene.get("_event_fx") != null:
		scene._event_fx.hide()
	if view == "president":
		scene._on_side_tab(0)
		await create_timer(0.6).timeout
		_shot("gov_panel_president")
		var vbox: VBoxContainer = scene.government_vbox
		var parent := vbox.get_parent()
		while parent != null and not parent is ScrollContainer:
			parent = parent.get_parent()
		if parent is ScrollContainer:
			(parent as ScrollContainer).scroll_vertical = 100000
		print("vbox ", vbox.get_global_rect(), " visible ", vbox.is_visible_in_tree())
		for row in vbox.get_children():
			if row is HBoxContainer:
				for c in row.get_children():
					print("  ", c.get_class(), " ", c.get_global_rect())
				break
		await create_timer(0.4).timeout
		_shot("gov_panel_president_scrolled")
		quit(0)
		return
	cm.economy["treasury"] = 300.0
	# Önceki toplantının tutanağı (muhalefet bunu görür).
	cm.last_cabinet = {"round": cm.round_number - 1, "files": [
		{"ministry": "ministry_health", "file": 0, "party": main, "step": "sent", "decision": "approve"},
		{"ministry": "ministry_education", "file": 3, "party": second, "step": "sent", "decision": "approve"},
		{"ministry": "ministry_finance", "file": 1, "party": main, "step": "sent", "decision": "reject"}]}
	cm.cabinet_deck = {}
	# Ortak(lar) elle karar versin diye bot değil say.
	for pid in [main, second, third]:
		if pid != -1 and pid != me:
			mm.players[pid]["bot"] = false
	cm._open_cabinet()
	await create_timer(0.8).timeout
	var files: Array = cm.cabinet_files()
	match view:
		"head":
			_shot("cabinet_draft_head")
			for i in files.size():
				if int(files[i]["party"]) == me:
					cm._apply_cabinet_decision(me, i, "send" if i == 0 else "drop")
				else:
					cm._apply_cabinet_decision(int(files[i]["party"]), i, "send")
			await create_timer(0.6).timeout
			_shot("cabinet_decide_head")
			var first := true
			for i in files.size():
				if cm.can_judge_cabinet_file(me, i):
					cm.judge_cabinet_file(i, first)
					first = false
		"member":
			_shot("cabinet_draft_member")
			for i in files.size():
				if int(files[i]["party"]) == me:
					cm.draft_cabinet_file(i, true)
				elif int(files[i]["party"]) != me:
					cm._apply_cabinet_decision(int(files[i]["party"]), i, "send" if int(files[i]["party"]) != main or i == 0 else "drop")
			await create_timer(0.6).timeout
			_shot("cabinet_decide_member")
			for i in files.size():
				if cm.can_judge_cabinet_file(main, i):
					cm._apply_cabinet_decision(main, i, "approve" if i % 2 == 0 else "reject")
		"opposition":
			_shot("cabinet_wait_opposition")
			for i in files.size():
				cm._apply_cabinet_decision(int(files[i]["party"]), i, "send")
			for i in files.size():
				if cm.can_judge_cabinet_file(main, i):
					cm._apply_cabinet_decision(main, i, "approve")
	await create_timer(1.0).timeout
	_shot("cabinet_reveal_" + view)
	print("=== CABINET PREVIEW: %s ===" % OS.get_user_data_dir())
	quit(0)
