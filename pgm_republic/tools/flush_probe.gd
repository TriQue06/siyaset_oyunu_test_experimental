extends SceneTree
## ERTELENEN İŞ ÖLÇÜMÜ (0.0.385): bot hamlesi karenin SONUNDA (son düğümün
## _process'inde) yapılır; hamlenin kuyruğa attığı ertelenen işler (arayüz
## yeniden kurma, yerleşim, _draw) hemen ardından boşaltılır ve süresi ayrı
## ölçülür.   SECONDS=30 godot --path . --script res://tools/flush_probe.gd

class Stamp extends Node:
	var work: Callable
	var t_work := 0
	var t_def := 0
	var bot_ms := 0.0
	var acted := false
	func _process(_d: float) -> void:
		var t0 := Time.get_ticks_usec()
		acted = work.call()
		t_work = Time.get_ticks_usec()
		bot_ms = (t_work - t0) / 1000.0
		_late.call_deferred()
	func _late() -> void:
		t_def = Time.get_ticks_usec()

var _stamp := Stamp.new()
var _evt := ""

func _initialize() -> void:
	await process_frame
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	var gm = root.get_node("GovernmentManager")
	var bm = root.get_node("BotManager")
	seed(4242)
	cm.log_to_console = false
	mm.start_offline("Barış")
	for i in 4:
		mm.add_bot()
	mm.start_game()
	pm.set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "ilerici"], true)
	cm.set_rng_seed(4242)
	bm._rng.seed = 4242
	mm.players[mm.owner_id]["away"] = true
	mm.away_mode = mm.AWAY_BOT
	bm.set_process(false)
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	cm.event_logged.connect(func(e): _evt += " | " + String(e.get("text", "")).left(50))
	_stamp.process_priority = 1000000
	_stamp.work = func() -> bool:
		var before := "%d:%d" % [cm.round_number, cm.current_turn_index]
		var ev := _evt
		bm.step(Time.get_ticks_msec() / 1000.0)
		return _evt != ev or before != "%d:%d" % [cm.round_number, cm.current_turn_index]
	root.add_child(_stamp)
	var seconds := float(OS.get_environment("SECONDS")) if OS.get_environment("SECONDS") != "" else 30.0
	var end := Time.get_ticks_usec() + int(seconds * 1e6)
	var log: Array = []
	var last := Time.get_ticks_usec()
	while Time.get_ticks_usec() < end and not cm.game_finished:
		await process_frame
		var now := Time.get_ticks_usec()
		# Önceki karenin hamlesi (stamp önceki karede çalıştı) + bu aralığın süresi.
		log.append({"ms": (now - last) / 1000.0, "acted": _stamp.acted, "bot": _stamp.bot_ms,
			"flush": (_stamp.t_def - _stamp.t_work) / 1000.0, "evt": _evt})
		_stamp.acted = false
		_evt = ""
		last = now
	var n := 0
	var bot_sum := 0.0
	var flush_sum := 0.0
	var after_sum := 0.0
	for i in log.size():
		var e: Dictionary = log[i]
		if not e["acted"]:
			continue
		n += 1
		bot_sum += e["bot"]
		flush_sum += e["flush"]
		var next: Array = []
		for j in range(i + 1, mini(i + 5, log.size())):
			next.append(snappedf(log[j]["ms"], 0.1))
		var extra := 0.0
		for x in next:
			extra += maxf(0.0, x - 1.5)
		after_sum += extra
		if e["bot"] > 12.0 or e["flush"] > 4.0 or extra > 4.0:
			print("hamle: bot %5.1f  ertelenen %5.1f  bu kare %5.1f  sonraki %s  %s" % [e["bot"], e["flush"], e["ms"], next, String(e["evt"]).left(60)])
	print("ORTALAMA (%d hamle): bot %.1f ms  ertelenen %.1f ms  sonraki karelerde fazla %.1f ms" % [n, bot_sum / maxf(1, n), flush_sum / maxf(1, n), after_sum / maxf(1, n)])
	quit()
