extends SceneTree
var fails := 0
func check(ok: bool, text: String) -> void:
	if not ok:
		fails += 1
	print(("PASS " if ok else "FAIL ") + text)

func _initialize() -> void:
	await process_frame
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	root.get_node("BotManager").set_process(false)
	cm.fixed_map_seed = 1950
	for count in [2, 5, 8]:
		mm.players = {}
		pm.parties = {}
		pm.politicians = {}
		mm.room_code = ""
		mm.is_host = true
		mm._apply_world_settings({"province_seats": 300, "national_seats": 100})
		for i in count:
			var pid: int = mm.BOT_ID_BASE - i
			mm.players[pid] = {"name": "Bot %d" % i, "bot": true}
			pm.add_bot_party(pid)
		cm.init_game()
		cm._hold_election(1, false)
		var final_before: Dictionary = cm.last_seats.duplicate(true)
		var screen = load("res://scenes/ElectionResults.tscn").instantiate()
		root.add_child(screen)
		await process_frame
		await process_frame
		screen.set_process(false)
		screen._t = 7.0
		screen._refresh()
		screen._animate(1.0)
		screen._refresh_map()
		check(screen._race.rows.size() == count, "%d parties displayed as columns" % count)
		check(screen._tally.rows.size() == count, "%d parties in the parliament tally" % count)
		check(screen._parliament._total_seats == 400, "national list included from first frame")
		check(screen._cities.size() == 3, "three largest province cards")
		var stable: Array = screen._largest.duplicate()
		for i in 3:
			check(screen._cities[i].title == root.get_node("GameMap").name_of(stable[i]), "largest province card %d shows its province" % (i + 1))
		var list: Array = stable.duplicate()
		list.sort_custom(func(a, b): return cm.province_seat_count(a) > cm.province_seat_count(b))
		check(list == stable, "largest provinces sorted by seats")
		# Harita oyundaki vekil katmanı: her ilde il kadar vekil pulu.
		var pawns_ok := true
		for id in screen._sim.province_ids:
			var pawns: Array = screen._seat_markers._seats.get(id, [])
			if pawns.size() != int(screen._sim.province_seats[id]):
				pawns_ok = false
		check(pawns_ok and screen._seat_markers.visible, "seat map shows one pawn per seat in every province")
		check(cm.last_seats == final_before, "visual count never changes host result")
		screen.queue_free()
		await process_frame
	print("ELECTION TABLE: ", "PASS" if fails == 0 else "FAIL")
	quit(0 if fails == 0 else 1)
