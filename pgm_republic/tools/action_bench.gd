extends SceneTree
## HAMLE MALİYETİ (0.0.385, tekrarlanabilir): aynı durumda aynı hamleyi
## tekrar tekrar uygular; hamlenin kendisi (uygula = oyun mantığı + sinyaller)
## ve ardından gelen kare(ler)in arayüz işi (yerleşim, yazı, çizim) ayrı ölçülür.
##   godot --path . --script res://tools/action_bench.gd

class Stamp extends Node:
	var t := 0
	func _process(_d: float) -> void:
		t = Time.get_ticks_usec()

var _stamp := Stamp.new()

func _initialize() -> void:
	await process_frame
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	seed(4242)
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	var gm = root.get_node("GovernmentManager")
	var bm = root.get_node("BotManager")
	bm.set_process(false)
	mm.start_offline("Barış")
	for i in 4:
		mm.add_bot()
	mm.start_game()
	pm.set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "ilerici"], true)
	cm.set_rng_seed(4242)
	cm.set_process(false)
	gm.set_process(false)
	cm.log_to_console = false
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	_stamp.process_priority = 1000000
	root.add_child(_stamp)
	for i in 90:
		await process_frame
	if scene.get("_event_fx") != null:
		scene._event_fx.skip_all()
	for i in 30:
		await process_frame
	var ids: Array = root.get_node("GameMap").province_ids()
	var actions := {
		"miting": func(p: int, k: int): cm._apply_miting_move(p, String(ids[k % ids.size()]), 0.0, [], cm.DEFAULT_MITING_TIER, -1),
		"teşkilat": func(p: int, k: int): cm._apply_organization(p, String(ids[k % ids.size()])),
		"yatırım": func(p: int, k: int): cm._apply_invest_move(p, String(ids[k % ids.size()]), 0.0, cm.DEFAULT_TIER),
		"sıra geç": func(p: int, _k: int): cm._apply_pass(p, true),
	}
	var tb := Time.get_ticks_usec()
	for i in 60:
		await process_frame
	_base = (Time.get_ticks_usec() - tb) / 1000.0 / 60.0
	print("boş kare %.2f ms" % _base)
	if OS.get_environment("PROF") != "" and EngineDebugger.is_active():
		EngineDebugger.profiler_enable("scripts", true)
		Engine.max_fps = 1
		print("PROFIL BAŞLADI")
	var only := OS.get_environment("ONLY")
	for name in actions:
		if only != "" and name != only:
			continue
		var apply_sum := 0.0
		var ui_sum := 0.0
		var worst := 0.0
		var n := 10
		for k in n:
			var p: int = cm.current_turn_peer_id()
			cm.funds[p] = 999999.0
			for i in 3:
				await process_frame
			var t0 := Time.get_ticks_usec()
			actions[name].call(p, k * 3 + 1)
			var t1 := Time.get_ticks_usec()
			await process_frame  # ertelenen işler bu karenin sonunda
			# bu kare: ertelenenler + düğümler (stamp) + çizim; sonraki karenin başına kadar
			await process_frame
			var t2 := Time.get_ticks_usec()
			var ui := (t2 - t1) / 1000.0 - 2.0 * _base
			apply_sum += (t1 - t0) / 1000.0
			ui_sum += ui
			worst = maxf(worst, (t1 - t0) / 1000.0 + ui)
			if name == "sıra geç":
				_lines.append("   sıra geç #%d tur %d: uygula %.1f arayüz %.1f" % [k, cm.round_number, (t1 - t0) / 1000.0, ui])
		_lines.append("%-10s uygula %6.2f ms   arayüz %6.2f ms   en kötü toplam %6.2f ms" % [name, apply_sum / n, ui_sum / n, worst])
	for l in _lines:
		print(l)
	quit()

var _lines: Array = []

var _base := 0.0
