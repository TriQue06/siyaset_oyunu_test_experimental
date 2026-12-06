extends SceneTree
## BOŞTA AKICILIK (0.0.385): kimse hamle yapmazken (sıra sende) kare
## sürelerini izler; saniyede bir yenilenen sayaç / hap gibi işlerin
## yarattığı periyodik takılmaları yakalar.
##   SECONDS=10 godot --path . --script res://tools/idle_probe.gd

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
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in int(OS.get_environment("WAIT")) if OS.get_environment("WAIT") != "" else 120:
		await process_frame
	RenderingServer.frame_pre_draw.connect(func(): _pre = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func(): _post = Time.get_ticks_usec())
	var t_start := Time.get_ticks_usec()
	node_added.connect(func(n: Node):
		if n is ScrollContainer and _stack_printed < 2:
			_stack_printed += 1
			print("   YIĞIN: ", get_stack().map(func(f): return "%s:%d %s" % [String(f["source"]).get_file(), f["line"], f["function"]]))
		if _added.size() < 400:
			_added.append("%s<%s>%s" % [n.name, n.get_class(), (" " + String(n.get_script().resource_path).get_file()) if n.get_script() != null else ""]))
	for mgr in [cm, root.get_node("GovernmentManager"), pm, mm]:
		for sig in mgr.get_signal_list():
			var sname: String = sig["name"]
			if sname in ["script_changed", "property_list_changed", "tree_entered", "tree_exiting", "tree_exited", "ready", "renamed", "child_entered_tree", "child_exiting_tree", "child_order_changed", "replacing_by", "editor_description_changed", "editor_state_changed"]:
				continue
			mgr.connect(sname, func(_a = null, _b = null, _c = null, _d = null): _sigs.append(sname))
	var seconds := float(OS.get_environment("SECONDS")) if OS.get_environment("SECONDS") != "" else 10.0
	var times: Array = []
	var end := Time.get_ticks_usec() + int(seconds * 1e6)
	var last := Time.get_ticks_usec()
	var slow := 0
	while Time.get_ticks_usec() < end:
		await process_frame
		var costs := {}
		if OS.get_environment("HIJACK") != "":
			for nd in _held:
				if is_instance_valid(nd):
					nd.set_process(true)
			_held.clear()
			var nodes: Array = []
			_collect(root, nodes)
			for nd in nodes:
				var t0 := Time.get_ticks_usec()
				nd._process(get_root().get_process_delta_time())
				var dt := (Time.get_ticks_usec() - t0) / 1000.0
				if nd.is_processing():
					nd.set_process(false)
					_held.append(nd)
				if dt > 1.0:
					costs[String(nd.name)] = snappedf(dt, 0.1)
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		times.append(ms)
		if ms <= 4.0:
			_sigs.clear()
			_added.clear()
		if ms > 4.0:
			slow += 1
			if slow <= 6:
				var active: Array = []
				_active(root, active)
				_out.append("   gazete oynuyor: %s  sıra girişi: %s  tweens: %d" % [scene._event_fx.is_playing() if scene._event_fx != null else false, scene._turn_intro.is_busy() if scene._turn_intro != null else false, get_processed_tweens().size()])
				_out.append("   süreler: %s  sinyaller: %s" % [costs, _sigs])
				_out.append("yavaş kare %.1f ms  t=%.2fs  [işlem %.1f  çizim %.1f  sonrası %.1f]  işleyenler: %s" % [ms, (now - t_start) / 1e6,
					(_pre - (now - int(ms * 1000))) / 1000.0, (_post - _pre) / 1000.0, (now - _post) / 1000.0, active])
	for line in _out:
		print(line)
	times.sort()
	var n := times.size()
	print("BOŞTA kare %d  medyan %.2f  p99 %.2f  en kötü %.2f  >4ms: %d" % [n, times[n / 2], times[int(n * 0.99)], times[n - 1], slow])
	quit()

var _held: Array = []
var _out: Array = []
var _sigs: Array = []
var _added: Array = []
var _stack_printed := 0

func _collect(n: Node, out: Array) -> void:
	if n.get_script() != null and n.is_processing() and n.has_method("_process"):
		out.append(n)
	for c in n.get_children():
		_collect(c, out)

var _pre := 0
var _post := 0

func _active(n: Node, out: Array) -> void:
	if n.get_script() != null and n.is_processing() and n.name not in ["CardManager", "GovernmentManager", "MultiplayerManager", "AudioManager"] and n is CanvasItem and (n as CanvasItem).is_visible_in_tree():
		out.append("%s(%s)" % [n.name, String(n.get_script().resource_path).get_file()])
	for c in n.get_children():
		_active(c, out)
