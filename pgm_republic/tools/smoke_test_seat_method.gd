extends SceneTree
## Lobide seçilen sayım yöntemi (0.0.361) yeni oyunda korunur ve seçime yansır.
##   godot --headless --path . --script res://tools/smoke_test_seat_method.gd

func _initialize() -> void:
	await process_frame
	await process_frame
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	var fails := 0
	mm.start_offline("Test", false)
	mm.set_seat_method("wta")
	var cores := {1: ["isveren", "dindar"], 2: ["isci", "milliyetci"], 3: ["genc", "ilerici"]}
	mm.players = {}
	pm.parties = {}
	for peer_id in cores.keys():
		mm.players[peer_id] = {"name": "L%d" % peer_id}
		pm.parties[peer_id] = {"name": "P%d" % peer_id, "icon_index": 0, "icon_color": Color.WHITE,
			"bg_color": Color.GRAY, "groups": VoterGroups.start_affinities(cores[peer_id]), "ready": true}
	cm.init_game()
	var ok1: bool = mm.seat_method == "wta" and ElectionModel.seat_method == "wta"
	print("  %s yeni oyunda lobi yöntemi korunur -> %s / %s" % ["[OK] " if ok1 else "[HATA]", mm.seat_method, ElectionModel.seat_method])
	if not ok1: fails += 1
	var r: Dictionary = ElectionModel.allocate({1: 40.0, 2: 35.0, 3: 25.0}, [1, 2, 3], 10)
	var ok2: bool = int(r.get(1, 0)) == 10
	print("  %s il sayımı kazanan hepsini alır -> %s" % ["[OK] " if ok2 else "[HATA]", str(r)])
	if not ok2: fails += 1
	quit(1 if fails > 0 else 0)
