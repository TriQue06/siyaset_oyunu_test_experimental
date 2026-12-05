extends SceneTree
## BAŞKANLIK PROTOKOLLERİ (0.0.377): teklif / kabul / ret / çekilme, makam
## kilidi, sayım (protokol ortağının tabanı tamamen adaya, büyük parti
## çarpanı), ikinci tur ve protokol kabinesinin kendiliğinden göreve başlaması.

var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)
		print("  [HATA] ", label)

func _initialize() -> void:
	await process_frame
	var cards = root.get_node("CardManager")
	var gov = root.get_node("GovernmentManager")
	var parties = root.get_node("PartyManager")
	var settings = root.get_node("MultiplayerManager")
	var presets = root.get_node("GovernmentPresets")
	settings.world_settings["presidential"] = 1
	cards.turn_order = [1, 2, 3, 4]
	for pid in cards.turn_order:
		parties.parties[pid] = {"name": str(pid), "groups": VoterGroups.neutral_affinities()}
		settings.players[pid] = {"name": str(pid)}
	cards.last_seats = {1: 5, 2: 4, 3: 1, 4: 0}
	cards.last_vote_shares = {1: 36.0, 2: 30.0, 3: 20.0, 4: 14.0}
	# Sıra gerekmez, seçim turu gerekmez.
	var plain := 1
	while GameRules.is_election_round(plain):
		plain += 1
	cards.round_number = plain
	cards.current_turn_index = 0
	check(cards.candidates().size() == 4, "Herkes kendi adayı")
	# Teklif: 1 -> 3 (iki bakanlık).
	check(cards._apply_protocol_action(1, "offer", 3, ["ministry_health", "ministry_justice"]), "Teklif gönderilemedi")
	check(not cards.protocol_free_posts(1).has("ministry_health"), "Teklif edilen makam elde kalmamalı")
	check(not cards._apply_protocol_action(1, "offer", 3, ["ministry_finance"]), "Aynı partiye ikinci teklif olmamalı")
	check(cards._apply_protocol_action(2, "offer", 3, ["ministry_finance"]), "Başka sahip de teklif verebilmeli")
	check(cards.protocol_offers_to(3).size() == 2, "3'e iki teklif gelmeli")
	# Ret: makam sahibine döner.
	check(cards._apply_protocol_action(3, "decline", 2), "Ret olmadı")
	check(cards.protocol_free_posts(2).has("ministry_finance"), "Reddedilen makam sahibine dönmeli")
	# Kabul.
	check(cards._apply_protocol_action(3, "accept", 1), "Kabul olmadı")
	check(cards.protocol_owner_of(3) == 1 and not cards.candidates().has(3), "Ortak artık aday değil")
	check(cards.endorsement(3) == 1, "Ortak sahibini destekler")
	# Sahip ortağın makamını geri alamaz; kendi makamından verebilir.
	check(not cards._apply_protocol_action(1, "offer", 3, ["ministry_health"]), "Ortaktaki makam yeniden verilemez")
	check(cards._apply_protocol_action(1, "offer", 3, ["ministry_labor"]), "Elindeki makam ortağa verilebilmeli")
	var cab: Dictionary = cards.protocol_cabinet(1)
	check(int(cab["ministry_labor"]) == 3 and int(cab[presets.deputy_key(3)]) == 3 and int(cab["pm"]) == 1, "Protokol kabinesi")
	# Ortağı olan sahip başka protokole giremez.
	check(cards._apply_protocol_action(2, "offer", 1, []), "1'e teklif verilebilmeli")
	check(cards.protocol_accept_block_reason(1, 2) != "", "Ortağı olan sahip katılamamalı")
	check(not cards._apply_protocol_action(1, "accept", 2), "Ortağı olan sahip katılamamalı (uygulama)")
	# Ortağın ortağı teklif veremez.
	check(not cards._apply_protocol_action(3, "offer", 4, []), "Ortak teklif veremez")
	# Sayım: 1+3 bloğu (56) > 2 (30) > 4 (14); büyük parti çarpanı.
	cards._count_presidential()
	var night: Dictionary = cards.presidential_night
	check(is_equal_approx(float(night["transfer"][3][1]), 1.0), "Ortağın tabanı tamamen adaya")
	var w := func(s: float) -> float: return s * pow(s, cards.PRES_BOOST_EXP)
	var expected: float = (w.call(36.0) + w.call(20.0)) / (w.call(36.0) + w.call(20.0) + w.call(30.0) + w.call(14.0)) * 100.0
	check(is_equal_approx(float(cards.presidential_result[1]), expected), "Sayım: %s / %s" % [cards.presidential_result.get(1), expected])
	check(cards.president == 1, "Blok ilk turda kazanmalı")
	# Kabine kendiliğinden göreve başlar.
	gov.result_hold_seconds = 0.0
	gov.start_formation()
	check(gov.phase == gov.Phase.GOVERNING and gov.main_gov_peer_id == 1, "Kabine kendiliğinden kurulmalı")
	check(int(gov.government.get("ministry_health", -1)) == 3, "Ortağın makamı kabinede")
	check(gov.round_points_of(3) == 2 + 3, "Ortak: yardımcılık + 3 bakanlık")
	# Görevde ortak çekilir: makamları başkana döner.
	check(cards._apply_protocol_action(3, "leave"), "Çekilme olmadı")
	check(int(gov.government.get("ministry_health", -1)) == 1 and not gov.government_party_ids().has(3), "Çekilen ortak kabineden çıkmalı")
	# Görevdeyken yeni ortak katılır.
	check(cards._apply_protocol_action(1, "offer", 4, ["ministry_defense"]), "Görevdeyken teklif")
	check(cards._apply_protocol_action(4, "accept", 1), "Görevdeyken katılım")
	check(int(gov.government.get("ministry_defense", -1)) == 4, "Yeni ortak kabineye girmeli")
	check(not cards.can_censure(2), "Gensoru yok")
	# İkinci tur: tarafsız (elenmiş, ortak değil) yarı oyla en yakına.
	cards.president = -1
	cards._apply_protocol_action(4, "leave")
	cards.finalists = [1, 2]
	cards._count_presidential()
	check(cards.president != -1 and cards.finalists.is_empty(), "İkinci tur sonuçlanmalı")
	check(float(cards.presidential_night["transfer"][4].get(1, 0.0)) < 1.0, "Tarafsız oyu bölünür")
	# Kayıt / ağ: anahtarlar tamsayı.
	var packed: Dictionary = JSON.parse_string(JSON.stringify({"p": cards.protocols}))
	var restored: Dictionary = cards._normalize_protocols(packed["p"])
	check(restored.has(1) and (restored[1]["members"] as Dictionary).size() == (cards.protocols[1]["members"] as Dictionary).size(), "Protokol geri yükleme")
	print("Presidential checks: ", failures, " failures")
	quit(failures)
