extends SceneTree
## İL ÜSTÜNE GELME MALİYETİ (0.0.385): farenin il değiştirmesiyle açılan il
## kartının (sol panel) kurulma ve sonraki karelerdeki maliyeti.
##   godot --path . --script res://tools/hover_bench.gd

func _initialize() -> void:
	await process_frame
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	root.get_node("BotManager").set_process(false)
	cm.log_to_console = false
	seed(4242)
	mm.start_offline("Barış")
	for i in 4:
		mm.add_bot()
	mm.start_game()
	pm.set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "ilerici"], true)
	cm.set_process(false)
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 200:
		await process_frame
	var ids: Array = root.get_node("GameMap").province_ids()
	var call_sum := 0.0
	var frames_sum := 0.0
	var worst := 0.0
	var n := 12
	for k in n:
		var id := String(ids[k % ids.size()])
		var t0 := Time.get_ticks_usec()
		scene._show_province_info(id)
		var t1 := Time.get_ticks_usec()
		var fr: Array = []
		for i in 5:
			var tf := Time.get_ticks_usec()
			await process_frame
			fr.append(snappedf((Time.get_ticks_usec() - tf) / 1000.0, 0.1))
		var extra := 0.0
		for x in fr:
			extra += maxf(0.0, x - 0.9)
		call_sum += (t1 - t0) / 1000.0
		frames_sum += extra
		worst = maxf(worst, (t1 - t0) / 1000.0 + fr.max())
		print("il %-12s çağrı %5.1f ms  kareler %s" % [id, (t1 - t0) / 1000.0, fr])
	print("ORTALAMA il kartı: çağrı %.1f ms + sonraki karelerde %.1f ms (en kötü kare %.1f)" % [call_sum / n, frames_sum / n, worst])
	quit()
