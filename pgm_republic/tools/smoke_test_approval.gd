extends SceneTree
## HÜKÜMET GÖREV ONAYI testleri (0.0.360, yerel mod): %50 başlangıç, yalnız tur
## sonunda güncellenmesi, olayların (afet, kriz yasası, yatırım isteği) oya ve
## oyun onaya yansıması, %50 altının hükümet ortaklarına kayıp yazması, kayıt.
##   godot --headless --path . --script res://tools/smoke_test_approval.gd

var mm
var pm
var cm
var gm
var cp
var fails := 0

func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		fails += 1
	print("  %s %s%s" % ["[OK] " if ok else "[HATA]", label, ("  -> " + detail) if detail != "" else ""])

func near(a: float, b: float, eps: float = 0.05) -> bool:
	return absf(a - b) < eps

## 1 başbakan, 2 ortak, 3 muhalefet.
## requests: false ise yatırım istekleri silinir (diğer bölümleri etkilemesin).
func new_game(requests: bool = false) -> void:
	mm.players = {}
	pm.parties = {}
	var cores := {1: ["isveren", "dindar"], 2: ["isci", "milliyetci"], 3: ["genc", "ilerici"]}
	for peer_id in cores.keys():
		mm.players[peer_id] = {"name": "Lider%d" % peer_id}
		pm.parties[peer_id] = {
			"name": "Parti%d" % peer_id, "icon_index": 0, "icon_color": Color.WHITE,
			"bg_color": Color(0.3, 0.5, 0.7), "groups": VoterGroups.start_affinities(cores[peer_id]), "ready": true,
		}
	cm.init_game()
	cm.turn_order = [1, 2, 3]
	cm.current_turn_index = 0
	cm.last_seats = {1: 250, 2: 100, 3: 150}
	cm.last_vote_shares = {1: 40.0, 2: 20.0, 3: 40.0}
	cm.election_seats = cm.last_seats.duplicate()
	cm.last_election_round = 1
	gm.government = {"pm": 1, "deputy_pm": 2}
	gm.main_gov_peer_id = 1
	gm._set_phase(gm.Phase.GOVERNING)
	cm.funds = {1: 500.0, 2: 500.0, 3: 500.0}
	cm.agenda = {}
	cm.crisis = {}
	cm.start_approval()
	if not requests:
		cm.invest_requests = {}

func _initialize() -> void:
	load("res://scripts/bot_brain.gd").skill_variance = false
	await process_frame
	await process_frame
	mm = root.get_node("MultiplayerManager")
	pm = root.get_node("PartyManager")
	cm = root.get_node("CardManager")
	cm.enforce_turn_flow = false
	cm.cabinet_meetings = false
	gm = root.get_node("GovernmentManager")
	cp = root.get_node("CardPresets")
	cm.fixed_map_seed = 1950
	mm.room_code = ""
	gm.result_hold_seconds = 0.0
	GameRules.configure(8, 12)

	print("=== 1) BAŞLANGIÇ ===")
	new_game()
	var s1: float = cm.quota_share(1)
	var s2: float = cm.quota_share(2)
	check("bakanlık payları toplamı 1", near(s1 + s2, 1.0, 0.001), "%.2f + %.2f" % [s1, s2])
	check("0.0.360: görev onayı %50'den başlar", near(cm.approval_value(), 50.0, 0.001))
	check("ortakların oy oranı taban olarak saklanır", (cm.approval["base"] as Dictionary).has(1) and (cm.approval["base"] as Dictionary).has(2))
	gm.government = {}
	gm.main_gov_peer_id = -1
	check("hükümet yokken onay yok", not cm.has_approval())

	print("=== 2) TUR SONU: OLAYLAR OYA, OY ONAYA ===")
	new_game()
	var start: float = cm.approval_value()
	var v1: float = cm.voter_total(1)
	cm.start_disaster("deprem", [cm._province_ids[0]])
	cm.disaster["active"]["aid"] = {1: 20.0, 3: 10.0}
	check("tur içinde değer değişmez", near(cm.approval_value(), start, 0.001))
	cm._finish_round()
	check("afet: hükümet daha çok yardım etti -> ortaklar oy kazanır, onay artar",
		cm.voter_total(1) > v1 and cm.approval_value() > start, "%.1f -> %.1f" % [start, cm.approval_value()])
	check("değişim etiketi tur sonu farkı", near(cm.approval_delta(), cm.approval_value() - start, 0.01))
	check("geçmiş tur tur birikir", (cm.approval["history"] as Array).size() == 2)
	var mid: float = cm.approval_value()
	cm.start_disaster("deprem", [cm._province_ids[0]])
	cm.disaster["active"]["aid"] = {3: 10.0}
	cm.invest_requests = {}
	v1 = cm.voter_total(1)
	cm._finish_round()
	check("afet: muhalefet daha çok yardım etti, ortaklar oy kaybeder", cm.voter_total(1) < v1 and cm.approval_value() <= mid,
		"%.1f -> %.1f" % [mid, cm.approval_value()])
	mid = cm.approval_value()
	cm.invest_requests = {}
	cm.disaster["active"] = {}
	cm.approval["value"] = 60.0  # %50 üstü: kendiliğinden kayıp yok
	cm._finish_round()
	check("olaysız tur: oy değişmezse onay değişmez", near(cm.approval_value(), mid, 0.2), "%.1f -> %.1f" % [mid, cm.approval_value()])

	print("=== 3) KRİZ YASASI ===")
	new_game()
	cm.agenda = {"type": "kriz_isci", "until": cm.round_number + 1}
	var law: String = cp.law_type("isci")
	var before: float = cm.approval_value()
	cm.apply_law_result(3, law, {1: 1, 2: 1, 3: 1}, true, [1, 2])
	var items: Array = cm.approval["pending"]
	check("kriz yasası geçti: olumlu onay olayı", items.size() == 1 and float(items[0]["amount"]) > 0.0)
	cm._finish_round()
	var all_yes: float = cm.approval_value()
	print("    (yasanın kendi oy etkileri de onaya yansır: %%%.1f -> %%%.1f)" % [before, all_yes])
	new_game()
	cm.agenda = {"type": "kriz_isci", "until": cm.round_number + 1}
	cm.apply_law_result(3, law, {1: 1, 2: -1, 3: 1}, true, [1, 2])
	var no_item: Dictionary = (cm.approval["pending"] as Array)[1]
	check("ortağın HAYIR'ı yalnız ona yazılır", int(no_item["peer"]) == 2)
	cm._finish_round()
	check("ortak HAYIR dedi: onay hepsi EVET'ten düşük", cm.approval_value() < all_yes, "%.1f < %.1f" % [cm.approval_value(), all_yes])
	new_game()
	cm.agenda = {"type": "kriz_isci", "until": cm.round_number + 1}
	cm.apply_law_result(3, law, {1: -1, 2: -1, 3: 1}, false, [1, 2])
	var pending_sum := 0.0
	for item in cm.approval["pending"]:
		pending_sum += float(item["amount"])
	check("hükümet krizli grubun yasasına HAYIR: ağır olumsuz onay olayı", pending_sum <= PublicOpinion.APPROVAL_CRISIS_LAW_NO, str(pending_sum))
	new_game()
	cm.agenda = {}
	cm.apply_law_result(3, cp.law_type("ilerici"), {1: -1, 2: -1, 3: 1}, false, [1, 2])
	check("gündem dışı yasa onay olayı yazmaz", (cm.approval.get("pending", []) as Array).is_empty())

	print("=== 4) DÜŞÜK ONAYIN OYA ETKİSİ ===")
	new_game()
	cm.approval["value"] = 50.0
	check("%50 nötr: seçmen etkisi yok", near(cm.approval_national(1), 0.0, 0.001) and near(cm.approval_national(2), 0.0, 0.001))
	cm.approval["value"] = 100.0
	check("%50 üstü artı yazmaz (onay oy değişiminden gelir)", near(cm.approval_national(1), 0.0, 0.001))
	cm.approval["value"] = 0.0
	check("%0: ortaklara bakanlık payıyla bölünmüş tam kayıp",
		near(cm.approval_national(1), -PublicOpinion.APPROVAL_NATIONAL_MAX * cm.quota_share(1), 0.001)
		and near(cm.approval_national(2), -PublicOpinion.APPROVAL_NATIONAL_MAX * cm.quota_share(2), 0.001))
	cm.approval["value"] = 20.0
	v1 = cm.voter_total(1)
	var v3: float = cm.voter_total(3)
	cm.invest_requests = {}
	cm._finish_round()
	check("düşük onay: hükümet partisi seçmen kaybeder", cm.voter_total(1) < v1, "%.1f -> %.1f" % [v1, cm.voter_total(1)])
	check("muhalefet etkilenmez", near(cm.approval_national(3), 0.0, 0.001))

	print("=== 5) YATIRIM İSTEKLERİ ===")
	new_game(true)
	var want := maxi(PublicOpinion.REQUEST_MIN, int(roundf(float(cm._province_ids.size()) / float(PublicOpinion.REQUEST_PROVINCES_PER))))
	check("hükümet kurulunca istekler seçilir", cm.invest_requests.size() == want, "%d il" % cm.invest_requests.size())
	var turns: Vector2i = cm.request_turns()
	check("pasta dilimi = oyuncu sayısı, tur başında hepsi dolu", turns == Vector2i(3, 3))
	cm.current_turn_index = 2
	check("son sırada tek dilim kalır", cm.request_turns() == Vector2i(1, 3))
	cm.current_turn_index = 0
	var ids: Array = cm.invest_requests.keys()
	var done_id: String = ids[0]
	var miss_id: String = ids[1]
	before = cm.approval_value()
	var local_before: float = cm.voter_total(1, miss_id)
	cm._fulfil_invest_request(done_id, float(cm.invest_requests[done_id]["amount"]) - 10.0)
	check("istenenden az yatırım isteği karşılamaz", not bool(cm.invest_requests[done_id]["done"]))
	check("kısmi yatırımda kalan gösterilir", is_equal_approx(cm.invest_request_remaining(done_id), 10.0), str(cm.invest_request_remaining(done_id)))
	cm._fulfil_invest_request(done_id, 10.0)
	check("0.0.338: iki yatırım birikerek isteği karşılar", bool(cm.invest_requests[done_id]["done"]))
	check("onay tur içinde değişmez", near(cm.approval_value(), before, 0.001))
	cm._finish_round()
	check("tur sonu: istek sonuçları oya, oy onaya yazıldı", (cm.approval["history"] as Array).size() == 2, "%.1f -> %.1f" % [before, cm.approval_value()])
	check("karşılanmayan ilde hükümet partisi seçmen kaybeder", cm.voter_total(1, miss_id) < local_before * 0.995,
		"%.2f -> %.2f" % [local_before, cm.voter_total(1, miss_id)])
	check("yeni tur için yeni istekler", cm.invest_requests.size() == want and not cm.invest_requests.values().any(func(r): return bool(r["done"])))
	gm.government = {}
	gm.main_gov_peer_id = -1
	cm._finish_round()
	check("hükümet yokken istek yok", cm.invest_requests.is_empty())

	print("=== 6) KAYIT ===")
	new_game()
	cm.approval["value"] = 57.0
	var packed: Dictionary = cm._pack_state(true)
	cm.approval = {}
	var req_before: Dictionary = cm.invest_requests.duplicate(true)
	cm.invest_requests = {}
	cm._apply_state(packed)
	check("onay durumla taşınır", near(cm.approval_value(), 57.0, 0.001))
	check("istekler durumla taşınır", cm.invest_requests == req_before)

	new_game(true)
	mm.players[2]["bot"] = true
	cm.current_turn_index = 1
	var target: String = cm.invest_requests.keys()[0]
	cm.invest_requests = {target: {"amount": 150.0, "done": false}}
	var action: Dictionary = root.get_node("BotManager").do_action(2)
	check("koalisyon botu 150 milyonluk görevi tamamlar",
		action.get("type") == "invest" and bool(cm.invest_requests[target]["done"]), str(action))

	print("SONUC: %s (%d hata)" % ["TAMAM" if fails == 0 else "HATA", fails])
	quit(1 if fails > 0 else 0)
