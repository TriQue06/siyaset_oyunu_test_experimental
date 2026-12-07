extends SceneTree
## LOBİ KURALLAR ÖNİZLEMESİ: Seçimler bölümü açık, iki farklı harita tohumu.
##   PREVIEW_SIZE=1920x1080 godot --path . --script res://tools/lobby_rules_preview.gd -- <çıktı klasörü>

func _initialize() -> void:
	await process_frame
	var forced := OS.get_environment("PREVIEW_SIZE")
	if forced != "":
		var parts := forced.split("x")
		for i in 3:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(int(parts[0]), int(parts[1])))
			await process_frame
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else OS.get_user_data_dir()
	var mm = root.get_node("MultiplayerManager")
	mm.start_offline("Barış")
	for i in 3:
		mm.add_bot()
	var scene: Node = (load("res://scenes/RoomLobby.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	scene._on_section_pressed("elections")
	var start: Control = scene.start_button
	for seed_text in ["12345", "777"]:
		mm.set_map_seed(seed_text)
		for i in 90:
			await process_frame
		var vis := start.get_global_rect().end.y <= root.get_visible_rect().size.y + 0.5
		print("harita ", scene._map, " ", scene._map.scale if scene._map else null, " ", scene._map.position if scene._map else null, " clip vis ", scene._map_clip.visible, " native ", root.get_node("GameMap").map_size())
		print("tohum %s: başlat düğmesi görünür=%s  harita çerçevesi=%s" % [seed_text, vis, scene._map_clip.size])
		if DisplayServer.get_name() != "headless":
			root.get_texture().get_image().save_png("%s/lobby_rules_%s.png" % [out, seed_text])
	quit()
