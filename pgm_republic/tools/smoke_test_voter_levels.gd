extends SceneTree
## SEÇMEN SEVİYELERİ (0.0.228): il × grup × parti × sadakat seviyesi tabanı.
var fails := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, label: String, detail: String = "") -> void:
	if not ok:
		fails += 1
	print(("  [OK]  " if ok else "  [HATA] ") + label + ("  -> " + detail if detail != "" else ""))

var mm
var pm
var cm
var gm

func cell(pid: int, pi: int, group: String) -> Array:
	var arr: PackedFloat32Array = cm.voter_base[pid]
	var i: int = cm._vb_i(pi, VoterGroups.GROUP_IDS.find(group), 0)
	return [arr[i], arr[i + 1], arr[i + 2]]

func total(pid: int, pi: int, group: String) -> float:
	var c := cell(pid, pi, group)
	return float(c[0]) + float(c[1]) + float(c[2])

func setc(pid: int, pi: int, group: String, l1: float, l2: float, l3: float) -> void:
	var arr: PackedFloat32Array = cm.voter_base[pid]
	var i: int = cm._vb_i(pi, VoterGroups.GROUP_IDS.find(group), 0)
	arr[i] = l1
	arr[i + 1] = l2
	arr[i + 2] = l3
	cm.voter_base[pid] = arr

func clear_all() -> void:
	for pid in cm.voter_base.keys():
		var arr: PackedFloat32Array = cm.voter_base[pid]
		arr.fill(0.0)
		cm.voter_base[pid] = arr

func run() -> void:
	mm = root.get_node("MultiplayerManager")
	pm = root.get_node("PartyManager")
	cm = root.get_node("CardManager")
	gm = root.get_node("GovernmentManager")
	root.get_node("BotManager").set_process(false)
	mm.start_offline("Ben")
	for i in 2:
		mm.add_bot()
	mm.start_game()
	pm.set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "dindar"], true)
	cm.set_rng_seed(5)
	var me: int = mm.owner_id
	var ids: Array = cm.party_ids()
	var a: int = me
	var b: int = -1
	for pid in ids:
		if int(pid) != me:
			b = int(pid)
			break
	cm._vb_ensure()

	print("=== baslangic ===")
	var groups: Dictionary = pm.groups_of(a)
	check(absf(float(groups["isveren"]) - 10.0) < 1.5, "cekirdek grup ~%10 ile baslar", "%.2f" % groups["isveren"])
	var core_l3 := 0.0
	var core_all := 0.0
	for p in cm._province_ids.size():
		var c := cell(a, p, "isveren")
		core_l3 += float(c[2])
		core_all += float(c[0]) + float(c[1]) + float(c[2])
	check(core_all > 0.0 and absf(core_l3 - core_all) < 0.001, "cekirdek grubun secmeni 3. seviyeden baslar (0.0.316)", "%.0f / %.0f" % [core_l3, core_all])
	check(is_equal_approx(VoterGroups.effective_delta({"isveren": 10.0}, "isveren", 10.0, ["isveren"]),
		VoterGroups.effective_delta({"isveren": 10.0}, "isveren", 10.0, [])), "cekirdek grupta kazanc carpani yok (0.0.316)")

	print("=== miting: odak bilesimi degistirir ===")
	var province: String = String(cm._province_ids[0])
	var pi: int = cm._vb_index[province]
	clear_all()
	var no_focus: Dictionary = cm._vb_miting(a, province, [], 1.0)
	clear_all()
	var with_focus: Dictionary = cm._vb_miting(a, province, ["emekli"], 1.0)
	check(float(with_focus["emekli"]) > float(no_focus["emekli"]) * 1.5 and float(with_focus["ozerkci"]) < float(no_focus["ozerkci"]), "odak emekliden daha cok, digerlerinden daha az ceker")

	print("=== once kismen kararsiz, sonra rakip ===")
	clear_all()
	var count: float = cm._vb_count(pi, VoterGroups.GROUP_IDS.find("emekli"))
	setc(b, pi, "emekli", count * 0.3, 0.0, 0.0)
	cm._vb_pull(a, pi, VoterGroups.GROUP_IDS.find("emekli"), count * 0.1, cm.MITING_STEAL, cm.MITING_DEMOTE)
	var b_after := total(b, pi, "emekli")
	check(b_after < count * 0.3 and b_after > count * 0.3 - count * 0.1, "cekilenin bir kismi rakipten, bir kismi kararsizdan", "%.0f -> %.0f" % [count * 0.3, b_after])

	print("=== 3. seviye zor calinir, rakip baskisi seviye dusurur ===")
	clear_all()
	setc(b, pi, "emekli", 0.0, 0.0, count * 0.6)
	cm._vb_pull(a, pi, VoterGroups.GROUP_IDS.find("emekli"), count * 0.2, cm.MITING_STEAL, cm.MITING_DEMOTE)
	var c3 := cell(b, pi, "emekli")
	check(total(b, pi, "emekli") > count * 0.57, "tek miting 3. seviyeden az secmen calar (cogunu yalniz dusurur)", "%.0f / %.0f / %.0f" % [c3[0], c3[1], c3[2]])
	var core_after_first := float(c3[2])
	# Gerçekçi odaklı miting: grubun ~%10'u, birkaç rakipten toplam 8 miting.
	for i in 8:
		cm._vb_pull(a, pi, VoterGroups.GROUP_IDS.find("emekli"), count * 0.1, cm.MITING_STEAL, cm.MITING_DEMOTE)
	c3 = cell(b, pi, "emekli")
	check(float(c3[2]) < core_after_first, "rakiplerin birkac mitingi 3. seviyeyi asagi ceker", "%.0f / %.0f / %.0f" % [c3[0], c3[1], c3[2]])
	clear_all()
	setc(b, pi, "emekli", 0.0, count * 0.5, 0.0)
	cm._vb_pull(a, pi, VoterGroups.GROUP_IDS.find("emekli"), count * 0.2, cm.INVEST_STEAL, cm.INVEST_DEMOTE)
	var after_inv := total(b, pi, "emekli")
	setc(b, pi, "emekli", 0.0, count * 0.5, 0.0)
	setc(a, pi, "emekli", 0.0, 0.0, 0.0)
	cm._vb_pull(a, pi, VoterGroups.GROUP_IDS.find("emekli"), count * 0.2, cm.MITING_STEAL, cm.MITING_DEMOTE)
	var after_mit := total(b, pi, "emekli")
	check(after_inv < after_mit - 0.1, "ikinci seviye az da olsa calinir; yatirim mitingden kolay calar (0.0.399)", "%.0f / %.0f" % [after_inv, after_mit])
	clear_all()
	setc(a, pi, "isci", 0.0, count * 0.15, count * 0.15)
	cm._vb_opposite_loss(a, pi, VoterGroups.GROUP_IDS.find("isveren"), count)
	var opposed := cell(a, pi, "isci")
	check(absf(total(a, pi, "isci") - count * 0.30) < 0.1 and float(opposed[0]) > 0.0 and float(opposed[2]) > 0.0,
		"zit grup baskisi bir kademe dusurur, kemik secmen kararsizlasmaz")
	cm._add_local(province, a, -100.0)
	check(float(cell(a, pi, "isci")[2]) > 0.0, "ulusal ve yerel kayiplar kemik kitleyi tek hamlede silemez")
	clear_all()
	var ranked_groups := VoterGroups.groups_by_population(cm.province_profile(province))
	pm.parties[a]["core"] = [ranked_groups[0], ranked_groups[-1]]
	var large_rates: Vector2 = cm.miting_loyalty_rates(a, province, String(ranked_groups[0]), 1)
	var small_rates: Vector2 = cm.miting_loyalty_rates(a, province, String(ranked_groups[-1]), 1)
	check(small_rates.x > large_rates.x and small_rates.y > large_rates.y, "ayni ilde kucuk grup daha hizli saglamlasir")
	pm.parties[a]["core"] = [VoterGroups.opposite(String(ranked_groups[-1]))]
	var opposite_rates: Vector2 = cm.miting_loyalty_rates(a, province, String(ranked_groups[-1]), 1)
	check(small_rates.y > opposite_rates.y, "cekirdek grup ulusal destekten bagimsiz daha hizli saglamlasir")
	cm._vb_miting(a, province, [ranked_groups[0]], 1.0)
	check(float(cell(a, pi, String(ranked_groups[0]))[1]) == 0.0, "yeni secmen ilk mitingde terfi etmez")

	print("=== il buyuklugu ===")
	var sizes: Array = []
	for i in cm._province_ids.size():
		sizes.append([cm.province_seat_count(String(cm._province_ids[i])), i])
	sizes.sort_custom(func(x, y): return int(x[0]) < int(y[0]))
	var small_pi: int = int(sizes[0][1])
	var big_pi: int = int(sizes[-1][1])
	check(cm.vb_size_factor(small_pi) < cm.vb_size_factor(big_pi), "kucuk ilin carpani kucuk, buyugunku buyuk",
		"%.2f / %.2f" % [cm.vb_size_factor(small_pi), cm.vb_size_factor(big_pi)])
	clear_all()
	var small_n: float = cm._vb_count(small_pi, 0)
	var big_n: float = cm._vb_count(big_pi, 0)
	var arr: PackedFloat32Array = cm.voter_base[a]
	arr[cm._vb_i(small_pi, 0, 0)] = small_n * 0.5
	arr[cm._vb_i(big_pi, 0, 0)] = big_n * 0.5
	cm.voter_base[a] = arr
	cm._vb_promote(a, small_pi, 0, 0.2, 0.0)
	cm._vb_promote(a, big_pi, 0, 0.2, 0.0)
	var small_up: float = cm.voter_base[a][cm._vb_i(small_pi, 0, 1)] / (small_n * 0.5)
	var big_up: float = cm.voter_base[a][cm._vb_i(big_pi, 0, 1)] / (big_n * 0.5)
	check(small_up > big_up, "kucuk ilde seviye atlamak daha hizli", "%.3f / %.3f" % [small_up, big_up])
	# Aynı oranda baskı: kalabalık ildeki 2. seviyenin daha büyük kısmı düşer.
	cm._vb_demote_own(a, small_pi, 0, small_n * 0.5 * 0.05, false)
	cm._vb_demote_own(a, big_pi, 0, big_n * 0.5 * 0.05, false)
	var small_ref: float = cm.voter_base[a][cm._vb_i(small_pi, 0, 1)] / (small_n * 0.5)
	var big_ref: float = cm.voter_base[a][cm._vb_i(big_pi, 0, 1)] / (big_n * 0.5)
	cm._vb_demote_own(a, small_pi, 0, small_n * 0.5 * 0.05)
	cm._vb_demote_own(a, big_pi, 0, big_n * 0.5 * 0.05)
	var small_left: float = cm.voter_base[a][cm._vb_i(small_pi, 0, 1)] / (small_n * 0.5)
	var big_left: float = cm.voter_base[a][cm._vb_i(big_pi, 0, 1)] / (big_n * 0.5)
	check((small_ref - small_left) / small_ref < (big_ref - big_left) / big_ref,
		"kalabalik ilde secmen daha kolay duser", "kucuk %.3f->%.3f, buyuk %.3f->%.3f" % [small_ref, small_left, big_ref, big_left])
	clear_all()
	setc(a, pi, "isci", 0.0, 0.0, count * 0.2)
	setc(a, pi, "isveren", 0.0, count * 0.2, 0.0)
	cm._vb_promote(a, pi, VoterGroups.GROUP_IDS.find("isveren"), 0.0, 0.5)
	check(float(cell(a, pi, "isci")[2]) > 0.0 and float(cell(a, pi, "isveren")[2]) > 0.0, "terfi karsi grubun kemik kitlesini silmez")

	print("=== skandal ===")
	clear_all()
	setc(b, pi, "emekli", count * 0.1, count * 0.1, count * 0.1)
	cm._vb_scandal(b)
	var sc := cell(b, pi, "emekli")
	check(is_equal_approx(float(sc[0]), count * 0.1) and is_equal_approx(float(sc[1]), count * 0.035) and is_equal_approx(float(sc[2]), count * 0.065), "skandal bir kademe dusurur ve kemik kitleyi korur", str(sc))
	var other_pi: int = 1
	setc(b, other_pi, "emekli", count * 0.1, 0.0, 0.0)
	cm._vb_scandal(b, province)
	check(is_equal_approx(float(cell(b, other_pi, "emekli")[0]), count * 0.1), "karalama yalniz hedef ilde")
	clear_all()
	setc(b, pi, "emekli", 0.0, 0.0, count * 0.2)
	cm._vb_scandal(b, "", 0.5)
	check(absf(float(cell(b, pi, "emekli")[2]) - count * 0.165) < 1.0, "yarim skandal kemik kitle korumasini uygular")

	print("=== secim ===")
	clear_all()
	for g in VoterGroups.GROUP_IDS:
		setc(a, pi, String(g), cm._vb_count(pi, VoterGroups.GROUP_IDS.find(g)) * 0.5, 0.0, 0.0)
	var st: Dictionary = cm.vb_province_state(province)
	var shares: Dictionary = ElectionModel.voter_shares(st, cm._vb_parties(), {})
	check(float(shares[a]) > 0.5, "ildeki seçmenin yarisi bagli parti ilde ilk sirada", "%.2f" % shares[a])

	print("")
	print("SONUC: ", "TUM TESTLER GECTI" if fails == 0 else "%d HATA" % fails)
	quit(1 if fails > 0 else 0)
