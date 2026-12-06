extends SceneTree
## ARAYÜZ MALİYETİ (0.0.385): oyun ekranının yenileme işlevlerini tek tek
## çağırır ve tetikledikleri TOPLAM kare süresini (betik + yerleşim + yazı
## biçimleme + çizim) ölçer. Boş kare süresi düşülür.
##   godot --path . --script res://tools/ui_cost_probe.gd

var _scene: Node

func _frame_ms() -> float:
	var t0 := Time.get_ticks_usec()
	await process_frame
	return (Time.get_ticks_usec() - t0) / 1000.0

func _cost(label: String, f: Callable, n: int = 8) -> void:
	# Boş kare taban çizgisi.
	var base := 0.0
	for i in 4:
		base += await _frame_ms()
	base /= 4.0
	var total := 0.0
	for i in n:
		var t0 := Time.get_ticks_usec()
		f.call()
		await process_frame
		await process_frame
		total += (Time.get_ticks_usec() - t0) / 1000.0 - base * 2.0
	print("%-44s %7.2f ms" % [label, total / n])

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
	bm._rng.seed = 4242
	gm.result_hold_seconds = 0.2
	var now := 0.0
	while now < 4000.0 and not (gm.has_government() and cm.round_number >= 3):
		now += 0.2
		cm.tick(0.2)
		gm.tick(0.2)
		bm.step(now)
		if gm.phase == gm.Phase.VOTING and gm.eligible_voter_ids().has(mm.owner_id) and not gm.has_voted(mm.owner_id):
			gm._apply_vote(mm.owner_id, gm.VOTE_YES)
	cm.set_process(false)
	gm.set_process(false)
	_scene = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	for i in 60:
		await process_frame
	if _scene.get("_event_fx") != null:
		_scene._event_fx.skip_all()
	for i in 30:
		await process_frame
	var s := _scene
	print("düğüm sayısı ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	await _cost("boş (kontrol)", func(): pass)
	await _cost("_rebuild_player_panel_now", s._rebuild_player_panel_now)
	await _cost("_refresh_parliament_diagram_now", s._refresh_parliament_diagram_now)
	await _cost("_refresh_score_table_now", s._refresh_score_table_now)
	await _cost("_on_turn_changed", func(): s._on_turn_changed(cm.current_turn_peer_id()))
	await _cost("_on_opinion_changed", s._on_opinion_changed)
	await _cost("_on_seats_changed", s._on_seats_changed)
	await _cost("_on_parties_updated", s._on_parties_updated)
	await _cost("_refresh_results_panels", s._refresh_results_panels)
	await _cost("_refresh_action_buttons", s._refresh_action_buttons)
	await _cost("_rebuild_hand (zorla)", func():
		s._hand_built = false
		s._rebuild_hand())
	await _cost("push_state opinion", func(): cm._push_state({"type": "opinion"}))
	await _cost("GM _emit_all", gm._emit_all)
	await _cost("event_logged", func(): cm.event_logged.emit({"text": "Deneme olayı, biraz uzun bir yazı satırı burada.", "peer_id": mm.owner_id, "round": cm.round_number}))
	await _cost("bot hamlesi (tam)", func():
		var bot: int = cm.current_turn_peer_id()
		if not mm.is_ai_controlled(bot):
			cm._apply_pass(bot, true)
			return
		if bm.do_action(bot).is_empty():
			cm._apply_pass(bot, true), 12)
	quit()
