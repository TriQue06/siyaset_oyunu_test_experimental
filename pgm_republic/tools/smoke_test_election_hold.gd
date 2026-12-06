extends SceneTree
## SEÇİM GECESİ BEKLEMESİ (0.0.389): seçim gecesi yayını sürerken tur durur.
## Başkanlık sisteminde kabine anında kurulduğu için eskiden sıra süresi yayın
## boyunca yanıyor, botlar yayın sürerken yasa / önerge sunup meclis oylaması
## açıyordu. Botlu oyun sanal saatle oynatılır (başkanlık ve meclis sistemi).
##   godot --headless --path . --script res://tools/smoke_test_election_hold.gd

var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		print("  [HATA] ", label)
	else:
		print("  [OK]  ", label)

func _initialize() -> void:
	await process_frame
	for presidential in [1, 0]:
		await _run(presidential)
	print("=== %s ===" % ("TUM TESTLER GECTI" if failures == 0 else "%d TEST BASARISIZ" % failures))
	quit(1 if failures > 0 else 0)

func _run(presidential: int) -> void:
	print("=== %s ===" % ("başkanlık sistemi" if presidential == 1 else "meclis sistemi"))
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	var gm = root.get_node("GovernmentManager")
	var bm = root.get_node("BotManager")
	bm.set_process(false)
	cm.set_process(false)
	gm.set_process(false)
	cm.log_to_console = false
	mm.start_offline("Barış")
	for i in 4:
		mm.add_bot()
	mm.world_settings["presidential"] = presidential
	mm.start_game()
	pm.set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "ilerici"], true)
	cm.set_rng_seed(4242)
	bm._rng.seed = 4242
	cm.election_hold_enabled = true
	mm.players[mm.owner_id]["away"] = true
	mm.away_mode = mm.AWAY_BOT
	var now := 0.0
	var step := 0.25
	var start_round: int = cm.last_election_round
	while now < 6000.0 and cm.last_election_round == start_round and not cm.game_finished:
		now += step
		cm.tick(step)
		gm.tick(step)
		bm.step(now)
	check(cm.last_election_round != start_round, "seçim yapıldı (tur %d)" % cm.round_number)
	check(cm.election_hold_active(), "seçim anında bekleme başladı (%.0f sn)" % cm.election_hold_left)
	check(cm.is_turn_blocked(), "bekleme sürerken tur durur")
	var time_at_election: float = cm.turn_seconds_left()
	var turn_index: int = cm.current_turn_index
	var turn_round: int = cm.round_number
	var vote_opened := false
	var moved := false
	var log_before: int = cm.full_log.size()
	while cm.election_hold_active() and now < 7000.0:
		now += step
		cm.tick(step)
		gm.tick(step)
		bm.step(now)
		if gm.phase == gm.Phase.VOTING and gm.proposal_kind != gm.KIND_GOVERNMENT:
			vote_opened = true
		if cm.current_turn_index != turn_index or cm.round_number != turn_round:
			moved = true
	check(not cm.election_hold_active(), "bekleme bitti")
	check(not moved, "yayın sürerken sıra ilerlemedi")
	check(not vote_opened, "yayın sürerken meclise yasa / önerge oylaması gelmedi")
	if presidential == 1:
		check(is_equal_approx(cm.turn_seconds_left(), time_at_election),
			"yayın boyunca sıra süresi yanmadı (%.1f -> %.1f)" % [time_at_election, cm.turn_seconds_left()])
	print("  (yayın sırasında günlüğe %d satır)" % (cm.full_log.size() - log_before))
	# Bekleme bitince oyun yine akar.
	var t0: float = cm.turn_seconds_left()
	for i in 8:
		now += step
		cm.tick(step)
		gm.tick(step)
		bm.step(now)
	check(cm.is_turn_blocked() or cm.turn_seconds_left() < t0 or cm.current_turn_index != turn_index,
		"bekleme bitince sıra süresi yine akar")
	mm.leave_room()
	cm.abandon_game()
	await process_frame
