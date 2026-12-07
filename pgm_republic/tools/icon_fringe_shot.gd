extends SceneTree
## Parti logosu kenar denetimi: yerleşik ve mod logoları birkaç boyda pul olarak çizilir.
##   godot --path . --script res://tools/icon_fringe_shot.gd -- <çıktı.png>

func _initialize() -> void:
	await process_frame
	var out: String = OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "user://icon_fringe.png"
	root.size = Vector2i(1280, 720)
	var mm = root.get_node("MultiplayerManager")
	var keys := ContentPacks.installed_keys()
	mm.active_mods = keys
	root.get_node("PartyPresets").rebuild_icons()
	var bg := ColorRect.new()
	bg.color = Color("FBF3E4")
	bg.size = Vector2(1280, 720)
	root.add_child(bg)
	var colors := [Color("F20C1F"), Color("1B2A6B"), Color("F5C400"), Color("2E9E4F"), Color("7A1530"), Color("16A8B8")]
	var pp = root.get_node("PartyPresets")
	var base: int = pp.base_icon_count
	var idx: Array = []
	for i in 10:
		idx.append(i)
	for i in mini(20, pp.icon_count() - base):
		idx.append(base + i)
	var y := 8.0
	for side in [34.0, 56.0, 96.0]:
		var x := 8.0
		for n in idx.size():
			var party := {"icon_index": idx[n], "bg_color": colors[n % colors.size()], "icon_color": Color.WHITE}
			var b: Control = load("res://scripts/party_badge.gd").build(party, Vector2(side, side), 128 if side > 60.0 else 64)
			b.position = Vector2(x, y)
			b.size = Vector2(side, side)
			bg.add_child(b)
			x += side + 6.0
			if x + side > 1270.0:
				x = 8.0
				y += side + 6.0
		y += side + 14.0
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out)
	print("kaydedildi ", out, " modlar ", keys, " ikon ", pp.icon_count(), " temel ", base)
	quit()
