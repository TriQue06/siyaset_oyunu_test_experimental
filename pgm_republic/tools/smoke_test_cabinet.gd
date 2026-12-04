extends SceneTree
## KABİNE TOPLANTISI + GÖREV ONAYI + GENSORU (0.0.360) testleri, yerel mod.
##   godot --headless --path . --script res://tools/smoke_test_cabinet.gd

var mm
var pm
var cm
var gm
var fails := 0

func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		fails += 1
	print("  %s %s%s" % ["[OK] " if ok else "[HATA]", label, ("  -> " + detail) if detail != "" else ""])

## 1 başbakan (insan), 2 ortak (bot), 3 muhalefet (bot).
func new_game() -> void:
	mm.players = {}
	pm.parties = {}
	var cores := {1: ["isveren", "dindar"], 2: ["isci", "milliyetci"], 3: ["genc", "ilerici"]}
	for peer_id in cores.keys():
		mm.players[peer_id] = {"name": "Lider%d" % peer_id, "bot": peer_id != 1}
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
	gm.government = {"pm": 1, "deputy_pm": 2, "ministry_interior": 1, "ministry_finance": 1, "ministry_health": 2}
	gm.main_gov_peer_id = 1
	gm._set_phase(gm.Phase.GOVERNING)
	cm.funds = {1: 500.0, 2: 500.0, 3: 500.0}
	cm.agenda = {}
	cm.crisis = {}
	cm.start_approval()
	cm.invest_requests = {}

func _initialize() -> void:
	load("res://scripts/bot_brain.gd").skill_variance = false
	await process_frame
	await process_frame
	mm = root.get_node("MultiplayerManager")
	pm = root.get_node("PartyManager")
	cm = root.get_node("CardManager")
	cm.enforce_turn_flow = false
	gm = root.get_node("GovernmentManager")
	root.get_node("BotManager").set_process(false)
	cm.fixed_map_seed = 1950
	mm.room_code = ""
	gm.result_hold_seconds = 0.0
	GameRules.configure(8, 12)
	var CR = load("res://scripts/cabinet_rules.gd")

	print("=== 1) KURALLAR ===")
	check("tek uç net", CR.kind_of(6, 0) == "clear")
	check("6-2 az zıtlık", CR.kind_of(6, 2) == "mild")
	check("5-3 kararsız", CR.kind_of(5, 3) == "split")
	check("4-4 kararsız", CR.kind_of(4, 4) == "split")
	check("boş eksen", CR.kind_of(0, 0) == "none")
	var norm: Dictionary = CR.normalize({"isci": 3, "xx": 4, "genc": -2}, 6, "isveren")
	check("normalize: geçersiz atılır, artan en çok puanlıya", norm == {"isci": 6}, str(norm))
	norm = CR.normalize({"isci": 5, "genc": 5}, 6, "isveren")
	check("normalize: bütçe aşımı kırpılır", int(norm.get("isci", 0)) + int(norm.get("genc", 0)) == 6, str(norm))
	var res: Dictionary = CR.resolve({1: {"isveren": 5, "genc": 3, "dindar": 2}, 2: {"isci": 2, "genc": 2, "ilerici": 3, "milliyetci": 3}})
	var kinds := {}
	for axis in res["axes"]:
		kinds[axis["pair"]] = axis["kind"]
	check("örnek: emek az zıtlık, kuşak net, inanç kararsız, yönetim net",
		kinds == {"emek": "mild", "kusak": "clear", "inanc": "split", "yonetim": "clear"}, str(kinds))
	var e1: Dictionary = res["effects"][1]
	var e2: Dictionary = res["effects"][2]
	check("net uçta kazanç, kaybeden uçta kayıp", float(e1["isveren"]) > 0.0 and float(e1.get("isci", 0.0)) < 0.0, str(e1))
	check("az zıtlıkta azınlık ucuna puan veren o uçtan yine az kazanır", float(e2["isci"]) > 0.0, str(e2))
	check("kararsız eksende iki uçtan kayıp (iki ortak)", float(e1["dindar"]) < 0.0 and float(e1["ilerici"]) < 0.0
		and float(e2["dindar"]) < 0.0 and float(e2["ilerici"]) < 0.0)
	var net1 := 0.0
	for g in e1.keys():
		net1 += float(e1[g])
	check("toplamda net kazanç", net1 > 0.0, "%.2f" % net1)

	print("=== 2) AKIŞ ===")
	new_game()
	cm._open_cabinet()
	check("toplantı açıldı", cm.cabinet_stage() == "open")
	check("koltuk başına 2 puan (3 koltuk = 6, 2 koltuk = 4)", cm.cabinet_budget(1) == 6 and cm.cabinet_budget(2) == 4,
		"%d / %d" % [cm.cabinet_budget(1), cm.cabinet_budget(2)])
	check("muhalefetin puanı yok", cm.cabinet_budget(3) == 0)
	check("bot ortak hemen hazır", cm.cabinet_is_ready(2) and not cm.cabinet_is_ready(1))
	check("tur durur", cm.is_turn_blocked())
	var shares_before := {}
	for pid in [1, 2, 3]:
		shares_before[pid] = cm.expected_national_percent(pid)
	var g_before: float = float(pm.groups_of(1).get("dindar", 0.0))
	cm._apply_cabinet_submit(1, {"isveren": 4, "dindar": 2})
	check("herkes hazır: açılış", cm.cabinet_stage() == "reveal" and not cm.cabinet.get("result", {}).is_empty())
	check("net eksende (Muhafazakâr) partinin grup desteği arttı", float(pm.groups_of(1).get("dindar", 0.0)) > g_before,
		"%.2f -> %.2f" % [g_before, float(pm.groups_of(1).get("dindar", 0.0))])
	for pid in [1, 2, 3]:
		print("    parti %d ulusal oy: %.2f -> %.2f" % [pid, shares_before[pid], cm.expected_national_percent(pid)])
	check("tutanak saklandı", int(cm.last_cabinet.get("round", -1)) == cm.round_number)
	check("açılışta tur hâlâ durur", cm.is_turn_blocked())
	cm.tick(cm.CABINET_REVEAL_SECONDS + 0.1)
	check("açılış bitti, tur akıyor", cm.cabinet_stage() == "" and not cm.is_turn_blocked())

	new_game()
	cm._open_cabinet()
	cm.tick(cm.CABINET_TIMEOUT + 0.1)
	check("süre dolunca oyuncunun puanı otomatik dağıtılır", cm.cabinet_stage() == "reveal")
	var auto: Dictionary = (cm.cabinet["result"]["picks"] as Dictionary).get(1, {})
	var total := 0
	for g in auto.keys():
		total += int(auto[g])
	check("otomatik dağıtım tam bütçe", total == 6, str(auto))

	new_game()
	gm.government = {}
	gm.main_gov_peer_id = -1
	cm._open_cabinet()
	check("hükümet yoksa toplantı yok", cm.cabinet_stage() == "")

	new_game()
	cm.invest_requests = {}
	cm.disaster["active"] = {}
	cm.early_election_pending = false
	cm.round_number = 2
	cm.last_election_round = 1
	GameRules.set_election_anchor(1)
	cm._finish_round()
	check("seçimsiz yeni tur başında toplantı açılır", cm.cabinet_stage() == "open", "tur %d" % cm.round_number)
	cm._close_cabinet()
	# 0.0.362: başbakanın partisi 2. sıradaysa toplantı onun sırasında açılır.
	new_game()
	cm.invest_requests = {}
	cm.disaster["active"] = {}
	cm.early_election_pending = false
	cm.turn_order = [3, 1, 2]
	cm.current_turn_index = 0  # tur sonunda sıra başa sarmış
	cm.round_number = 2
	cm.last_election_round = 1
	GameRules.set_election_anchor(1)
	cm._finish_round()
	check("başbakan 2. sırada: tur başında toplantı yok", cm.cabinet_stage() == "" and cm.current_turn_peer_id() == 3,
		"%s sıra %d tur %d borç %d" % [cm.cabinet_stage(), cm.current_turn_peer_id(), cm.round_number, cm._cabinet_due_round])
	cm._advance_turn()
	await process_frame
	check("sıra başbakana gelince toplantı açılır", cm.cabinet_stage() == "open" and cm.current_turn_peer_id() == 1)
	cm._close_cabinet()
	cm._advance_turn()
	await process_frame
	check("aynı turda ikinci toplantı yok", cm.cabinet_stage() == "")

	print("=== 3) GÖREV ONAYI ===")
	new_game()
	check("onay %50'den başlar", is_equal_approx(cm.approval_value(), 50.0))
	# Başbakan eriyor, ortak yükseliyor: toplam artıysa onay yüksek.
	cm._add_national(1, -2.0)
	cm._add_national(2, 6.0)
	var d1: float = cm.expected_national_percent(1) - float(cm.approval["base"][1])
	var d2: float = cm.expected_national_percent(2) - float(cm.approval["base"][2])
	cm._finish_round()
	check("onay ortakların toplam oy değişimini gösterir", absf(cm.approval_value() - clampf(50.0 + (d1 + d2) * PublicOpinion.APPROVAL_PER_VOTE_POINT, 0.0, 100.0)) < 0.6,
		"başbakan %+.2f, ortak %+.2f -> %%%.1f" % [d1, d2, cm.approval_value()])
	check("başbakan oy kaybederken onay yine %50 üstünde", d1 < 0.0 and cm.approval_value() > 50.0)
	cm.approval["value"] = 70.0
	check("%50 üstü artı yazmaz", is_equal_approx(cm.approval_national(1), 0.0))
	cm.approval["value"] = 20.0
	check("%50 altı kayıp yazar", cm.approval_national(1) < 0.0 and cm.approval_national(3) == 0.0)

	print("=== 4) GENSORU ===")
	new_game()
	cm.current_turn_index = 2
	check("çoğunluklu hükümete de gensoru verilebilir", gm.has_majority() and cm.can_censure(3))
	var BB = load("res://scripts/bot_brain.gd")
	gm.formed_round = -5
	cm.approval["value"] = 40.0
	check("bot çoğunluklu ve onayı %25 üstü hükümete gensoru vermez", not BB._censure_worth_it(3))
	cm.last_seats = {1: 100, 2: 50, 3: 350}
	check("bot azınlık hükümetine gensoru verir (geçecekse)", BB._censure_worth_it(3))
	cm.last_seats = {1: 250, 2: 100, 3: 150}
	cm.approval["value"] = 20.0
	print("    onay %%20, çoğunluk var: bot kararı = %s" % str(BB._censure_worth_it(3)))

	print("=== KABİNE: %s ===" % ("PASS" if fails == 0 else "%d HATA" % fails))
	quit(1 if fails else 0)
