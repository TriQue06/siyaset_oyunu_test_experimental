extends SceneTree
## SEÇİM ÖNCESİ GÜNDEM + GÖREVİ İADE ET (0.0.359): kontrol ve ekran görüntüsü.
##   PREVIEW_SIZE=1600x900 godot --path . --script res://tools/briefing_preview.gd

var fails := 0
func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		fails += 1
	print("  [%s] %s%s" % ["OK" if ok else "HATA", label, ("  -> " + detail) if detail != "" else ""])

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
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	var gm = root.get_node("GovernmentManager")
	root.get_node("BotManager").set_process(false)
	mm.start_offline("Barış")
	for i in 4:
		mm.add_bot()
	mm.start_game()
	pm.set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "ilerici"], true)
	await process_frame
	var ids: Array = cm.turn_order
	# Dönem olayları: iki kaset, bir iç karışıklık, bir isyan, bir seçim yasağı.
	cm.event_log.clear()
	cm.log_event("Eski seçim.", -1, "", "election")
	cm.event_log[-1]["round"] = -5
	cm.log_event("%s hakkında bir kaset ortaya çıktı." % pm.data_of(ids[1]).get("name"), int(ids[1]), "", "kaset")
	cm.log_event("%s hakkında ikinci bir kaset yayıldı." % pm.data_of(ids[2]).get("name"), int(ids[2]), "", "kaset")
	cm.log_event("%s'da iç karışıklık çıktı." % pm.data_of(ids[3]).get("name"), int(ids[3]), "", "parti_ici_karisiklik")
	cm.log_event("%s iç karışıklık nedeniyle destek kaybetti." % pm.data_of(ids[0]).get("name"), int(ids[0]), "", "isyan")
	cm.barred_last_election = {cm.party_of(int(ids[4])): true}
	var EB = load("res://scripts/election_briefing.gd")
	var items: Dictionary = EB.collect()
	check("dort tur olay toplandi", items.size() == 4 and (items["kaset"] as Array).size() == 2, str(items.keys()))
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 40:
		await process_frame
	if scene.get("_event_fx") != null:
		scene._event_fx.hide()
	var briefing = EB.new()
	scene.add_child(briefing)
	briefing.present(items)
	await create_timer(1.6).timeout
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/briefing.png" % OS.get_user_data_dir())
	briefing._finish()
	# GÖREVİ İADE ET
	gm.result_hold_seconds = 0.0
	cm._hold_election(cm.round_number, false)
	var first: int = gm.mandate_peer_id()
	gm.attempts_used = 1
	check("gorevli var", first != -1 and gm.phase == gm.Phase.FORMING)
	check("baskasi iade edemez", not gm.can_return_mandate(int(ids[0]) if int(ids[0]) != first else int(ids[1])))
	gm._apply_return_mandate(first)
	check("gorev siradakine gecti, haklar sifirlandi", gm.mandate_peer_id() != first and gm.attempts_used == 0 and gm.phase == gm.Phase.FORMING,
		"%d -> %d" % [first, gm.mandate_peer_id()])
	print("=== BRIEFING: %s ===" % ("PASS" if fails == 0 else "%d HATA" % fails))
	quit(1 if fails else 0)
