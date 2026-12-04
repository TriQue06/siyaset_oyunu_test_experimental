extends SceneTree

var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _initialize() -> void:
	await process_frame
	var cards = root.get_node("CardManager")
	var gov = root.get_node("GovernmentManager")
	var parties = root.get_node("PartyManager")
	var settings = root.get_node("MultiplayerManager")
	settings.world_settings["presidential"] = 1
	cards.turn_order = [1, 2, 3]
	for pid in cards.turn_order:
		parties.parties[pid] = {"name": str(pid), "groups": VoterGroups.neutral_affinities()}
		settings.players[pid] = {"name": str(pid)}
	cards.last_seats = {1: 5, 2: 4, 3: 0}
	cards.last_vote_shares = {1: 40.0, 2: 35.0, 3: 25.0}
	# 0.0.371: adaylık kararı sıradan bağımsız ama yalnız seçim turunda.
	var start_round: int = cards.round_number
	var plain := 1
	while GameRules.is_election_round(plain):
		plain += 1
	var ballot := 1
	while not GameRules.is_election_round(ballot):
		ballot += 1
	cards.round_number = plain
	cards._set_candidate(3, 1)
	check(not cards.endorsements.has(3), "Candidacy locked outside the election round")
	cards.round_number = ballot
	cards.current_turn_index = 0
	cards._set_candidate(3, 1)
	check(int(cards.endorsements.get(3, 3)) == 1, "Candidacy changes without the turn")
	cards._set_candidate(3, 3)
	check(cards.candidates().has(3), "Candidacy can be taken back")
	cards.round_number = start_round
	cards._count_presidential()
	check(cards.finalists == [1, 2], "Top two qualify")
	var night: Dictionary = cards.presidential_night
	check(night.get("kind", "") == "first" and night.get("finalists", []) == [1, 2] and int(night.get("winner", 0)) == -1, "Election night snapshot")
	var own: Dictionary = night.get("transfer", {}).get(1, {})
	check(is_equal_approx(float(own.get(1, 0.0)), 1.0), "Own candidate keeps the whole base")
	cards.current_turn_index = 2
	cards._set_candidate(3, 2)
	cards._finish_round()
	check(cards.president == 2 and cards.finalists.is_empty(), "Endorsement changes runoff winner")
	check(cards.presidential_night.get("kind", "") == "runoff" and int(cards.presidential_night.get("winner", -1)) == 2, "Runoff night snapshot")
	check(cards.election_night_mode == "runoff", "Runoff opens its own election night")
	check(is_equal_approx(cards.presidential_result[2], 53.75), "Direct and affinity votes")
	check(cards.elections_held == 0 and cards.last_seats[1] == 5, "Runoff does not redistribute parliament")
	check(gov.mandate_peer_id() == 2, "Winner forms cabinet")
	var offices := {}
	for post in root.get_node("GovernmentPresets").post_ids():
		offices[post] = 2
	offices["ministry_health"] = 3
	gov._apply_government_proposal(2, offices)
	check(gov.phase == gov.Phase.GOVERNING and gov.main_gov_peer_id == 2, "Immediate appointment")
	check(gov.government_party_ids().has(3), "Partner without seats can join")
	check(not cards.can_censure(1), "No censure")
	cards.endorsements = {3: -1}
	cards._count_presidential()
	check(is_equal_approx(cards.presidential_result[1], 46.25 / 87.5 * 100.0), "Nonparticipation excludes half of neutral votes")
	cards.endorsements = {1: -1, 2: -1, 3: -1}
	cards._count_presidential()
	check(cards.nominations_reopened and cards.candidates().size() == 3, "Reopen nominations without inventing a winner")
	cards._count_presidential()
	check(not cards.nominations_reopened and cards.finalists.size() == 2, "New ballot can reach runoff")
	cards.final_election_pending = true
	cards._finish_round()
	check(not cards.game_finished, "Final game waits for president's appointments")
	gov.tick(999)
	check(cards.game_finished, "Timeout appoints cabinet and finishes game")
	print("Presidential checks: ", failures, " failures")
	quit(failures)
