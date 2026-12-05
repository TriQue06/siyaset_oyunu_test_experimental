extends SceneTree
## KABİNE (BAKAN DOSYALARI, akış 0.0.379) + GÖREV ONAYI + GENSORU testleri, yerel mod.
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

## Seçmen tabanının seviye ağırlıklı toplamı (seviye düşünce azalır).
func vb_score(pid: int) -> float:
	cm._vb_ensure()
	var arr: PackedFloat32Array = cm.voter_base[pid]
	var total := 0.0
	for i in arr.size():
		total += arr[i] * float(i % 3 + 1)
	return total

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
	var rej: Dictionary = CF.reject_effects("ministry_labor", 0)
	check("ret: kazandıracağı grubun yarısı gider, zarar göreceği grup etkilenmez",
		is_equal_approx(float(rej["isci"]), -3.0 * CF.FILE_LEVEL * CF.REJECT_LOSS) and not rej.has("isveren"), str(rej))
	check("pay: gönderen > başbakan > koalisyon", CF.share_for(2, 2, 1) > CF.share_for(1, 2, 1) and CF.share_for(1, 2, 1) > CF.share_for(3, 2, 1))

	print("=== 2) AKIŞ ===")
	new_game()
	# 2 insan olsun: ortağın gönderme kararı elle.
	mm.players[2]["bot"] = false
	cm.economy["treasury"] = 1000.0
	cm.cabinet_deck = {}
	cm._open_cabinet()
	check("toplantı açıldı: hazırlık", cm.cabinet_stage() == "draft")
	var files: Array = cm.cabinet_files()
	var mine: Array = []
	var theirs: Array = []
	for i in files.size():
		if int(files[i]["party"]) == 1:
			mine.append(i)
		elif int(files[i]["party"]) == 2:
			theirs.append(i)
	check("her parti kendi bakanlıklarından en çok 2 dosya", mine.size() == 2 and theirs.size() == 2, "%d / %d" % [mine.size(), theirs.size()])
	check("dosyalar partinin bakanlıklarından", files[mine[0]]["ministry"] in ["ministry_interior", "ministry_finance"]
		and files[theirs[0]]["ministry"] in ["ministry_education", "ministry_health"])
	check("muhalefetin dosyası yok", files.filter(func(f): return int(f["party"]) == 3).is_empty())
	check("tur durur", cm.is_turn_blocked())
	check("başkası ortağın dosyasını gönderemez", not cm.can_draft_cabinet_file(1, theirs[0]) and not cm.can_draft_cabinet_file(3, theirs[0]))
	check("hazırlıkta onay yok", not cm.can_judge_cabinet_file(1, theirs[0]))
	# Başbakan kendi dosyasını çıkarır: doğrudan onaylanır, bedel düşer.
	var t0: float = cm.state_treasury()
	var cost0: float = CF.cost_of(String(files[mine[0]]["ministry"]), int(files[mine[0]]["file"]))
	cm._apply_cabinet_decision(1, mine[0], "send")
	check("başbakan dosyasını çıkardı: onaylı, bedel düştü", String(files[mine[0]]["decision"]) == "approve"
		and is_equal_approx(cm.state_treasury(), t0 - cost0))
	cm._apply_cabinet_decision(1, mine[1], "drop")
	check("başbakan bitirdi ama ortak hazırlıyor: aşama sürer", cm.cabinet_stage() == "draft")
	cm._apply_cabinet_decision(2, theirs[0], "send")
	cm._apply_cabinet_decision(2, theirs[1], "send")
	check("hepsi hazır: karar aşaması", cm.cabinet_stage() == "decide")
	check("ortak karar veremez, başbakan verir", not cm.can_judge_cabinet_file(2, theirs[0]) and cm.can_judge_cabinet_file(1, theirs[0]))
	check("başbakanın kendi dosyası yeniden karara gelmez", not cm.can_judge_cabinet_file(1, mine[0]))
	var g_before := {}
	for p in [1, 2, 3]:
		g_before[p] = pm.groups_of(p).duplicate()
	var f_ok: Dictionary = files[theirs[0]]
	var f_no: Dictionary = files[theirs[1]]
	var t1: float = cm.state_treasury()
	cm._apply_cabinet_decision(1, theirs[0], "approve")
	check("onay bedeli hazineden düşer", is_equal_approx(cm.state_treasury(), t1 - CF.cost_of(String(f_ok["ministry"]), int(f_ok["file"]))))
	cm._apply_cabinet_decision(1, theirs[1], "reject")
	check("hepsi karara bağlandı: sonuç", cm.cabinet_stage() == "reveal")
	check("tutanakta onaylananlar", cm.last_cabinet_approved().size() == 2)
	cm.tick(cm.CABINET_REVEAL_SECONDS + 0.1)
	check("sonuç ekranı bitti, tur akıyor", cm.cabinet_stage() == "" and not cm.is_turn_blocked())

	print("=== 2b) PAYLAR ===")
	new_game()
	mm.players[2]["bot"] = false
	cm.economy["treasury"] = 1000.0
	cm.cabinet_deck = {}
	cm._open_cabinet()
	files = cm.cabinet_files()
	var idx := -1
	for i in files.size():
		if int(files[i]["party"]) == 1:
			cm._apply_cabinet_decision(1, i, "drop")
		elif idx == -1:
			idx = i
			cm._apply_cabinet_decision(2, i, "send")
		else:
			cm._apply_cabinet_decision(2, i, "drop")
	var score_before := {1: vb_score(1), 2: vb_score(2), 3: vb_score(3)}
	cm._apply_cabinet_decision(1, idx, "reject")
	var lost2: float = score_before[2] - vb_score(2)
	var lost1: float = score_before[1] - vb_score(1)
	check("ret: gönderen kaybeder, başbakandan çok", lost2 > 0.0 and lost2 > lost1, "gönderen %.2f başbakan %.2f" % [lost2, lost1])
	cm._close_cabinet()

	print("=== 2c) SÜRE ===")
	new_game()
	mm.players[2]["bot"] = false
	cm.economy["treasury"] = 0.0
	cm.cabinet_deck = {}
	cm._open_cabinet()
	files = cm.cabinet_files()
	var first := -1
	for i in files.size():
		if int(files[i]["party"]) == 1:
			check("hazine yetmezse çıkarılamaz", not cm.can_send_cabinet_file(1, i))
		elif first == -1:
			first = i
	cm._apply_cabinet_decision(2, first, "send")
	cm.tick(cm.CABINET_DRAFT_TIMEOUT + 0.1)
	check("hazırlık süresi doldu: kalanlar masada, karar aşaması", cm.cabinet_stage() == "decide"
		and String(cm.cabinet_files()[first]["step"]) == "sent")
	cm.tick(cm.CABINET_DECIDE_TIMEOUT + 0.1)
	check("karar süresi doldu: gelen dosya reddedilir", cm.cabinet_stage() == "reveal" and String(cm.last_cabinet["files"][first]["decision"]) == "timeout")
	cm._close_cabinet()

	print("=== 2d) BOT ===")
	new_game()
	cm.economy["treasury"] = 1000.0
	cm.cabinet_deck = {}
	cm._open_cabinet()
	var bot_done := true
	for f in cm.cabinet_files():
		if int(f["party"]) == 2:
			bot_done = bot_done and String(f["step"]) != "draft"
	check("bot ortak hemen karar verdi", bot_done)
	for i in cm.cabinet_files().size():
		if int(cm.cabinet_files()[i]["party"]) == 1:
			cm._apply_cabinet_decision(1, i, "drop")
	check("insan başbakan bitirince karar aşaması ya da sonuç", cm.cabinet_stage() in ["decide", "reveal"])
	cm._close_cabinet()
	mm.players[1]["bot"] = true
	cm.cabinet_deck = {}
	cm._open_cabinet()
	check("bütün hükümet bot: toplantı kendiliğinden sonuçlanır", cm.cabinet_stage() in ["reveal", ""])
	mm.players[1]["bot"] = false
	cm._close_cabinet()
	cm.cabinet_deck = {}
	cm._open_cabinet()
	var used_next: Array = []
	for f in cm.cabinet_files():
		if int(f["party"]) == 1:
			used_next.append(String(f["ministry"]))
	check("dosya getiren bakanlıklar sırayla döner", not used_next.is_empty())
	cm._close_cabinet()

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
	check("seçimsiz yeni tur başında toplantı açılır", cm.cabinet_stage() == "draft", "tur %d" % cm.round_number)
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
	check("sıra başbakana gelince toplantı açılır", cm.cabinet_stage() == "draft" and cm.current_turn_peer_id() == 1)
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
