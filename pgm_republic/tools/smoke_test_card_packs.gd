extends SceneTree

var failures := 0

func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok:
		failures += 1

func _initialize() -> void:
	await process_frame
	var mm = root.get_node("MultiplayerManager")
	var cm = root.get_node("CardManager")
	var pm = root.get_node("PartyManager")
	var gm = root.get_node("GovernmentManager")
	var cards = root.get_node("CardPresets")
	root.get_node("BotManager").set_process(false)
	mm.start_offline("Test")
	for i in 3:
		mm.add_bot()
	mm.start_game()
	pm.set_party_and_ready("Test", 0, Color.WHITE, Color.RED, ["genc", "emekli"], true)
	var me: int = mm.owner_id
	var rival: int = mm.bot_ids()[0]
	var province: String = cm._province_ids[0]
	check(cm.party_ids().size() == 4, "four parties")
	check(not cm._draw_pool(me).has("para_cezasi") and not cm._draw_pool(me).has("parti_ici_karisiklik"), "packs exclude negative chance cards")
	check(not cm.shop_cards(me).has("populizm") and cm.shop_price("karalama") == 15.0, "fixed single-card prices")
	for pack_id in cards.PACK_ORDER:
		var pack: Dictionary = cards.PACKS[pack_id]
		for weights in pack["slots"] + [pack["bonus"]]:
			var total_weight := 0
			for weight in weights:
				total_weight += int(weight)
			check(total_weight == 100, pack_id + " rarity probabilities sum to 100")
		for i in 40:
			cm.inventories[me] = []
			var draws: Array = []
			cm._open_pack(me, pack_id, draws, PackedStringArray())
			var slots: Array = cards.PACKS[pack_id]["slots"]
			var valid := draws.size() >= slots.size() and draws.size() <= slots.size() + 1
			for draw_index in draws.size():
				var tier: int = cards.rarity(draws[draw_index]["card"])
				var weights: Array = slots[draw_index] if draw_index < slots.size() else cards.PACKS[pack_id]["bonus"]
				valid = valid and tier >= 0 and weights[tier] > 0
			if not valid:
				check(false, pack_id + " slot configuration")
				break
	check(true, "pack slot rolls exercised")
	check(cards.PACKS["guclu_paket"]["bonus"] == [25, 40, 25, 10], "strong pack bonus odds")
	check(cards.PACKS["mistik_paket"]["slots"] == [[25, 40, 25, 10], [25, 40, 25, 10]], "mystic guaranteed card odds")
	for card_type in cards.PACK_ORDER + [cards.LOCAL_ORGANIZING, cards.ORGANIZATION_BONUS, cards.EPIC_ORGANIZATION, cards.PARTY_BARRIER]:
		check(cards.has_full_art(card_type), card_type + " uses its supplied art")
	cm.current_turn_index = cm.turn_order.find(me)
	cm._start_turn_flow(me)
	cm.turn_flow["drawn"] = true
	cm.funds[me] = 100.0
	cm.inventories[me] = []
	cm._apply_buy(me, "mistik_paket")
	check(is_equal_approx(cm.funds_of(me), 55.0) and cm.my_inventory() == ["mistik_paket"], "bought pack goes to the hand unopened")
	cm._apply_open_pack(me, 0)
	var opened: Array = cm.my_inventory()
	check(not opened.has("mistik_paket") and opened.size() >= 1 and opened.size() <= 3, "opening a pack replaces it with its cards")
	cm.inventories[me] = ["anket", "mistik_paket"]
	cm._apply_open_pack(me, 1)
	check(cm.my_inventory()[0] == "anket" and cm.my_inventory().size() >= 2, "pack cards are appended after existing cards")
	cm.inventories[me] = ["anket", "anket", "anket", "anket", "anket", "mistik_paket"]
	check(cm.open_pack_block_reason(me, 5) != "", "opening needs room for every card")
	check(not cm.can_play_card(me, "mistik_paket"), "packs are opened, not played")
	cm.inventories[me] = ["anket", "anket", "anket", "anket", "anket", "anket", "anket"]
	check(not cm.can_buy_card(me, "mistik_paket"), "a full hand cannot take a pack")
	check(not cm.can_play_card(me, cards.EPIC_ORGANIZATION, -1, province), "epic organization requires level 2")
	cm._apply_card_effect(me, cards.ORGANIZATION_BONUS)
	check(cm.org_count(me) == 3, "organization bonus places three distinct branches")
	var owned: String = cm.organizations.keys()[0]
	cm._set_organization_level(me, owned, 2)
	cm._apply_card_effect(me, cards.EPIC_ORGANIZATION, -1, owned)
	check(cm.organization_level(owned, me) == 3 and not cm.can_build_organization(me, owned), "card upgrades to level 3")
	var shares: Dictionary = cm.expected_province_shares(owned)
	check(float(shares[me]) >= 25.0, "level 3 guarantees 25 percent in a 4-party election")
	var mitings_before: int = int(cm._stats_party(me).get("mitings", 0))
	cm._apply_card_effect(me, cards.LOCAL_ORGANIZING)
	check(int(cm._stats_party(me).get("mitings", 0)) == mitings_before + 1, "local organizing holds a rally immediately when played")
	gm.result_hold_seconds = 0.0
	cm._hold_election(cm.round_number, false)
	var seat_victim := -1
	for id in cm.party_ids():
		if id != me and int(cm.last_seats.get(id, 0)) > 0:
			seat_victim = int(id)
			break
	check(seat_victim != -1, "rival won seats")
	if seat_victim != -1:
		var before: int = cm.last_seats[seat_victim]
		var total := 0
		for seats in cm.last_seats.values():
			total += int(seats)
		cm._apply_card_effect(me, cards.REBELLION_CARD_TYPE, seat_victim)
		var after := 0
		for seats in cm.last_seats.values():
			after += int(seats)
		check(int(cm.last_seats[seat_victim]) < before and after == total, "rebellion redistributes seats without destroying them")
	check(cm.can_play_card(me, cards.PARTY_BARRIER, rival), "electoral ban targets rival")
	cm._apply_card_effect(me, cards.PARTY_BARRIER, rival)
	check(not cm.expected_province_shares(province).has(rival), "ban is reflected in projections")
	cm._apply_state(cm._pack_state(true).duplicate(true))
	check(cm.election_barriers.has(rival), "ban persists through state serialization")
	for id in cm.turn_order:
		var hand: Array = []
		hand.resize(cm.MAX_HAND_SIZE)
		hand.fill("anket")
		cm.inventories[id] = hand
	cm._income_deferred = false
	var rival_funds: float = cm.funds_of(rival)
	var own_funds: float = cm.funds_of(me)
	cm._hold_election(cm.round_number, false)
	check(is_equal_approx(cm.funds_of(rival), rival_funds)
		and is_equal_approx(cm.funds_of(me), own_funds + GameRules.ELECTION_FUNDS_BONUS), "barred party receives no election grant")
	check(cm.last_seats.get(rival, -1) == 0 and cm.last_vote_shares.get(rival, -1.0) == 0.0 and not cm.election_barriers.has(rival), "ban excludes exactly one election")
	quit(1 if failures else 0)
