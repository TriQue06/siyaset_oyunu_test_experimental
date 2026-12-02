extends SceneTree
## HARİTA GÖRÜNÜMÜ (0.0.352): orta oyun hâlinde harita ve görünüm paneli.
##   PREVIEW_SIZE=1600x900 godot --path . --script res://tools/map_view_preview.gd

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/map_%s.png" % [OS.get_user_data_dir(), name])
	print("screenshot: ", name)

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
	var bm = root.get_node("BotManager")
	bm.set_process(false)
	mm.start_offline("Barış")
	for i in 3:
		mm.add_bot()
	mm.start_game()
	pm.set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "ilerici"], true)
	cm.set_rng_seed(4242)
	bm._rng.seed = 4242
	gm.result_hold_seconds = 0.2
	var now := 0.0
	while now < 4000.0 and not (gm.has_government() and cm.round_number >= 6):
		now += 0.2
		cm.tick(0.2)
		gm.tick(0.2)
		bm.step(now)
		if gm.phase == gm.Phase.VOTING and gm.eligible_voter_ids().has(mm.owner_id) and not gm.has_voted(mm.owner_id):
			gm._apply_vote(mm.owner_id, gm.VOTE_YES)
	# Benim teşkilatlarım: her seviyeden birkaç il.
	for i in 12:
		var pid: String = cm._province_ids[i * 3 % cm._province_ids.size()]
		var orgs: Dictionary = cm.organizations.get(pid, {})
		orgs[mm.owner_id] = 1 + i % 3
		cm.organizations[pid] = orgs
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(40)
	if scene.get("_event_fx") != null:
		scene._event_fx.hide()
	await create_timer(1.0).timeout
	_shot("default")
	var steps: String = OS.get_environment("MAP_STEPS")
	for step in steps.split(",", false):
		var kv := step.split("=")
		scene.call("_preview_map_step", kv[0], kv[1] if kv.size() > 1 else "")
		if kv[0] == "fx":
			for k in 4:
				await create_timer(0.55).timeout
				_shot(step.replace("=", "_").replace(":", "") + "_%d" % k)
			await create_timer(1.6).timeout
			continue
		await create_timer(0.5).timeout
		_shot(step.replace("=", "_"))
	quit()
