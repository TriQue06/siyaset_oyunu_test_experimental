extends SceneTree
## HAREKET AKICILIĞI ÖLÇÜMÜ (0.0.355): harita animasyonu oynarken menü açılınca
## kare süreleri. Her adım için en uzun kare ve 7 ms'yi (144 Hz) aşan kare sayısı.
##   godot --path . --script res://tools/fx_perf_probe.gd

var _frames_ms: Array = []
var _last := 0

func _initialize() -> void:
	await process_frame
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1600, 900))
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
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
	gm.result_hold_seconds = 0.2
	var now := 0.0
	while now < 4000.0 and not (gm.has_government() and cm.round_number >= 4):
		now += 0.2
		cm.tick(0.2)
		gm.tick(0.2)
		bm.step(now)
		if gm.phase == gm.Phase.VOTING and gm.eligible_voter_ids().has(mm.owner_id) and not gm.has_voted(mm.owner_id):
			gm._apply_vote(mm.owner_id, gm.VOTE_YES)
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 120:
		await process_frame
	if scene.get("_event_fx") != null:
		scene._event_fx.hide()
	var me: int = mm.owner_id
	cm.current_turn_index = cm.turn_order.find(me)
	var ids: Array = root.get_node("GameMap").province_ids()
	var mid: String = ids[ids.size() / 2]
	await _measure("bos", 60, func(): pass)
	await _measure("il menusu (fx yok)", 60, func(): scene._open_province_actions(mid))
	scene._province_actions.close()
	await _measure("meclis (fx yok)", 60, func(): scene._parliament_flow.open_flow())
	scene._parliament_flow.close_flow()
	await _measure("renk (fx yok)", 60, func(): scene._set_map_color("inanc"))
	for k in 2:
		await _measure("il menusu %d" % k, 30, func(): scene._open_province_actions(ids[k + 3]))
		scene._province_actions.close()
		await _measure("meclis %d" % k, 30, func(): scene._parliament_flow.open_flow())
		scene._parliament_flow.close_flow()
		await _measure("pazar %d" % k, 30, func(): scene._open_shop())
		if is_instance_valid(scene._shop):
			scene._shop.close()
		await process_frame
	await _measure("fx miting", 90, func(): scene._pulse_logged_province({"kind": "miting", "province": mid, "peer_id": me}))
	await _measure("fx yatirim 2", 90, func(): scene._pulse_logged_province({"kind": "invest", "province": mid, "peer_id": me, "fx": {"tier": 2}}))
	await _measure("fx + il menusu", 90, func():
		scene._pulse_logged_province({"kind": "miting", "province": mid, "peer_id": me})
		scene._open_province_actions(mid))
	scene._province_actions.close()
	await _measure("fx + meclis", 90, func():
		scene._pulse_logged_province({"kind": "organization", "province": mid, "peer_id": me, "fx": {"level": 3}})
		scene._parliament_flow.open_flow())
	scene._parliament_flow.close_flow()
	await _measure("fx + pazar", 90, func():
		scene._pulse_logged_province({"kind": "invest", "province": mid, "peer_id": me, "fx": {"tier": 1}})
		scene._open_shop())
	await _measure("fx + renk degisimi", 90, func():
		scene._pulse_logged_province({"kind": "miting", "province": mid, "peer_id": me})
		scene._set_map_color("emek"))
	await _measure("fx + log odak", 120, func():
		scene._focus_log_entry({"kind": "organization", "province": mid, "peer_id": me, "fx": {"level": 2}}))
	quit()

func _measure(label: String, frames: int, action: Callable) -> void:
	var times: Array = []
	var start := Time.get_ticks_usec()
	action.call()
	var action_ms := (Time.get_ticks_usec() - start) / 1000.0
	var last := start
	for i in frames:
		await process_frame
		var t := Time.get_ticks_usec()
		times.append((t - last) / 1000.0)
		last = t
	var first := float(times[0])
	times.sort()
	var slow := times.filter(func(x): return x > 7.0).size()
	print("PERF %-20s eylem=%6.1f ms  ilk kare=%6.1f  en uzun=%6.1f  medyan=%5.2f  >7ms=%d/%d" % [label,
		action_ms, first, times[-1], times[times.size() / 2], slow, frames])
