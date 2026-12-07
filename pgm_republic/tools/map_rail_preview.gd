extends SceneTree
## HARİTA GÖRÜNÜM SÜTUNU (0.0.394): oyun ortasında harita, solundaki dikey
## görünüm düğmeleri (Parti ve Emek renklendirmesi).
##   PREVIEW_SIZE=1920x1080 godot --path . --script res://tools/map_rail_preview.gd -- <klasör>

func _frames(n: int) -> void:
	for i in n:
		await process_frame

var _scene: Node

func _shot(name: String) -> void:
	# Afet / olay gazetesi düğmeleri örtmesin.
	if _scene != null and _scene.get("_event_fx") != null:
		for i in 4:
			_scene._event_fx.skip()
	await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_user_data_dir(), name])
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
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	_scene = scene
	await _frames(30)
	# Kabine toplantısı ekranı oylamayı örtmesin.
	if scene.get("_cabinet_view") != null:
		scene._cabinet_view.hide()
	if DisplayServer.get_name() == "headless":
		quit()
		return
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else OS.get_user_data_dir()
	await _clean()
	root.get_texture().get_image().save_png("%s/map_rail_parti.png" % out)
	scene._set_map_color("emek")
	await _clean()
	root.get_texture().get_image().save_png("%s/map_rail_emek.png" % out)
	print("screenshot: map_rail")
	quit()

## Kabine toplantısı ve olay gazeteleri haritayı örtmesin.
func _clean() -> void:
	for i in 20:
		if _scene.get("_cabinet_view") != null:
			_scene._cabinet_view.hide()
		if _scene.get("_event_fx") != null:
			_scene._event_fx.skip()
		await process_frame
