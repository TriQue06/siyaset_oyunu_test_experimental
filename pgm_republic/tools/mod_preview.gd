extends SceneTree
## MOD ÖNİZLEMESİ (0.0.354): lobide Modlar bölümü ve parti ikonu seçicide mod kategorisi.
##   PREVIEW_SIZE=1600x900 godot --path . --script res://tools/mod_preview.gd

func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/mod_%s.png" % [OS.get_user_data_dir(), name])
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
	root.get_node("BotManager").set_process(false)
	mm.start_offline("Barış")
	mm.add_bot()
	var lobby: Node = (load("res://scenes/RoomLobby.tscn") as PackedScene).instantiate()
	root.add_child(lobby)
	await create_timer(0.5).timeout
	lobby._on_section_pressed("mods")
	await create_timer(0.3).timeout
	_shot("lobby_off")
	print("yuklu: ", ContentPacks.installed_keys())
	if not ContentPacks.installed_keys().is_empty():
		mm.set_mod_active(String(ContentPacks.installed_keys()[0]), true)
	await create_timer(0.3).timeout
	_shot("lobby_on")
	lobby.queue_free()
	var gmap = root.get_node("GameMap")
	gmap.generate_new(4242)
	var setup: Node = (load("res://scenes/PartySetup.tscn") as PackedScene).instantiate()
	root.add_child(setup)
	await create_timer(0.5).timeout
	setup._show_step(1)
	await create_timer(0.3).timeout
	_shot("setup_base")
	if root.get_node("PartyPresets").icon_categories.size() > 1:
		setup._on_icon_category_selected(1)
		setup._on_icon_selected(int(root.get_node("PartyPresets").icon_categories[1]["start"]) + 9)
	await create_timer(0.4).timeout
	_shot("setup_mod")
	quit()
