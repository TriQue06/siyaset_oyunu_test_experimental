extends SceneTree
## KABİNE (BAKAN DOSYALARI, 0.0.373) + GÖREV ONAYI + GENSORU testleri, yerel mod.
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
	gm.government = {"pm": 1, "deputy_pm": 2, "ministry_interior": 1, "ministry_finance": 1, "ministry_education": 2, "ministry_health": 2}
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

	print("=== 1) DOSYA KURALLARI ===")
	var CF = load("res://scripts/cabinet_files.gd")
	check("dokuz bakanlık sırada", CF.ROTATION.size() == 9)
	var all_posts: Array = root.get_node("GovernmentPresets").post_ids()
	check("toplam 10 görev (başbakan + 9 bakanlık)", all_posts.size() == 10 and all_posts.has("ministry_labor"))
	var four := true
	for ministry in CF.ROTATION:
		four = four and all_posts.has(ministry) and (CF.FILES[ministry] as Array).size() == 4
	check("her bakanlıkta 4 dosya", four)
	check("toplantılar 3 + 3 + 3, sonra başa", CF.ministries_at(0)[0] == CF.ROTATION[0] and CF.ministries_at(6)[2] == CF.ROTATION[8]
		and CF.ministries_at(9)[0] == CF.ROTATION[0])
	var rej: Dictionary = CF.reject_effects("ministry_labor", 0)
	check("ret: kazandıracağı grubun yarısı gider, zarar göreceği grup etkilenmez",
		is_equal_approx(float(rej["isci"]), -3.0 * CF.FILE_LEVEL * CF.REJECT_LOSS) and not rej.has("isveren"), str(rej))

	print("=== 2) AKIŞ ===")
	new_game()
	cm.economy["treasury"] = 1000.0
	cm.cabinet_deck = {}
	cm._open_cabinet()
	check("toplantı açıldı", cm.cabinet_stage() == "open")
	var files: Array = cm.cabinet_files()
	check("ilk toplantı: İçişleri, Maliye, Milli Eğitim", files.size() == 3 and files[0]["ministry"] == "ministry_interior"
		and files[1]["ministry"] == "ministry_finance" and files[2]["ministry"] == "ministry_education")
	check("dosyayı bakanlığı tutan parti getirir", int(files[0]["party"]) == 1 and int(files[2]["party"]) == 2)
	check("bot ortak kendi dosyasına hemen karar verdi", String(files[2]["decision"]) != "")
	check("tur durur", cm.is_turn_blocked())
	check("başkası insanın dosyasına karar veremez", not cm.can_decide_cabinet_file(2, 0) and not cm.can_decide_cabinet_file(3, 0))
	# Bot ortağın dosyası imzalı olsun (veto denemesi için).
	files[2]["decision"] = "sign"
	files[2]["by"] = 2
	var t0: float = cm.state_treasury()
	var cost0: float = CF.cost_of(String(files[0]["ministry"]), int(files[0]["file"]))
	cm._apply_cabinet_decision(1, 0, "sign")
	check("imza bedeli hazineden düşer", is_equal_approx(cm.state_treasury(), t0 - cost0), "%.1f -> %.1f" % [t0, cm.state_treasury()])
	var g_before := {}
	for g in VoterGroups.GROUP_IDS:
		g_before[g] = float(pm.groups_of(1).get(g, 0.0))
	var rej_groups: Dictionary = CF.reject_effects(String(files[1]["ministry"]), int(files[1]["file"]))
	cm._apply_cabinet_decision(1, 1, "reject")
	check("başbakanın vetosu beklerken toplantı açık", cm.cabinet_stage() == "open" and cm.cabinet_veto_pending())
	var t1: float = cm.state_treasury()
	var cost2: float = CF.cost_of(String(files[2]["ministry"]), int(files[2]["file"]))
	cm._apply_cabinet_decision(1, 2, "veto")
	check("veto: dosya reddedilir, bedel hazineye döner, toplantı biter", cm.cabinet_stage() == "reveal"
		and String(cm.last_cabinet["files"][2]["decision"]) == "veto" and is_equal_approx(cm.state_treasury(), t1 + cost2))
	var lost := true
	for g in rej_groups.keys():
		lost = lost and float(pm.groups_of(1).get(g, 0.0)) <= float(g_before[g]) + 0.001
	check("reddeden parti kazandıracağı gruplardan kaybeder", lost)
	check("veto onaya olay olarak yazıldı", (cm.approval.get("pending", []) as Array).size() > 0)
	cm.tick(cm.CABINET_REVEAL_SECONDS + 0.1)
	check("sonuç ekranı bitti, tur akıyor", cm.cabinet_stage() == "" and not cm.is_turn_blocked())
	cm.economy["treasury"] = 0.0
	cm._open_cabinet()
	check("ikinci toplantı: sıradaki üç bakanlık", cm.cabinet_files()[0]["ministry"] == CF.ROTATION[3])
	check("hazine yetmezse imza yok", not cm.can_sign_cabinet_file(1, 1))
	cm.tick(cm.CABINET_TIMEOUT + 0.1)
	var timed := true
	for f in cm.last_cabinet["files"]:
		timed = timed and String(f["decision"]) in ["reject", "timeout"]
	check("süre dolunca karar verilmemiş dosyalar reddedilir", cm.cabinet_stage() == "reveal" and timed)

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
