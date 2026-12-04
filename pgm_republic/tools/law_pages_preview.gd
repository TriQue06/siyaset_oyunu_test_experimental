extends SceneTree
## MECLİS + YASA SAYFALARI ÖNİZLEMESİ (0.0.366, konsept B): tek sayfalık hamle
## listesi, gensoru / erken seçim onayı, grup / vergi / anayasa sayfaları,
## sıra başkasındayken görüntüleme. Ekran görüntüleri user:// içine law_*.png.
##   godot --resolution 1600x900 --path . --script res://tools/law_pages_preview.gd

var fails := 0

func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		fails += 1
	print("  %s %s%s" % ["[OK] " if ok else "[HATA]", label, ("  -> " + detail) if detail != "" else ""])

func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout

func _shot(name: String) -> void:
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/law_%s.png" % [OS.get_user_data_dir(), name])

func _inside(control: Control) -> bool:
	var view := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	return view.encloses(control.get_global_rect().grow(-1.0))

func _find(node: Node, pred: Callable) -> Array:
	var out: Array = []
	for child in node.get_children():
		if pred.call(child):
			out.append(child)
		out.append_array(_find(child, pred))
	return out

func _initialize() -> void:
	await process_frame
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	var gm = root.get_node("GovernmentManager")
	var bm = root.get_node("BotManager")
	var gp = root.get_node("GovernmentPresets")
	bm.set_process(false)
	mm.start_offline("Barış")
	for i in 3:
		mm.add_bot()
	mm.start_game()
	pm.set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "dindar"], true)
	cm.set_rng_seed(4242)
	gm.result_hold_seconds = 0.0
	cm._hold_election(cm.round_number, false)
	var me: int = mm.owner_id
	var gov: int = int(mm.bot_ids()[0])
	var seats := {}
	for pid in cm.party_ids():
		seats[int(pid)] = 60
	seats[me] = 120
	seats[gov] = 200
	cm.last_seats = seats
	var posts := {}
	for post in gp.POSTS:
		posts[post["id"]] = gov
	gm.government = posts
	gm.main_gov_peer_id = gov
	gm._set_phase(gm.Phase.GOVERNING)
	gm.formed_round = -5
	cm.funds[me] = 150.0
	cm.inventories[me] = ["karalama", "kaset", "steal_weak"]
	cm.current_turn_index = cm.turn_order.find(me)
	cm._grant_turn_income()
	cm._push_state({"type": "timer"})
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _wait(0.8)
	scene._event_fx.skip_all()
	await _wait(0.8)
	var flow = scene._parliament_flow
	flow.open_flow()
	await _wait(0.5)
	var rows := _find(flow._content, func(n): return n is Button and n.has_meta("entry_id"))
	check("bes hamle tek sayfada, sekme yok", rows.size() == 5 and not flow._tabs_row.visible, str(rows.size()))
	check("liste ekrana sigiyor", _inside(flow._panel), str(flow._panel.get_global_rect()))
	_shot("1_list")
	(rows[0] as Button).pressed.emit()
	await _wait(0.4)
	check("gensoru onay istiyor", flow._confirm == "censure" and not cm.parliament_closed_stages(me).has("censure"))
	_shot("2_confirm")
	flow._confirm = ""
	flow._shown_key = ""
	flow.refresh()
	await _wait(0.2)
	for page in [0, 1, 2]:
		flow.open_law_page(page)
		await _wait(0.4)
		check("yasa sayfasi %d acildi" % page, flow.law_host.visible and flow.law_pages.is_visible_in_tree() and flow.law_pages.page == page)
		check("yasa sayfasi %d ekrana sigiyor" % page, _inside(flow._panel), str(flow._panel.get_global_rect()))
		var submit := _find(flow.law_pages, func(n): return n is Button and n.has_meta("law_submit"))
		check("sayfa %d tek MECLISE SUN" % page, submit.size() == 1)
		_shot("3_page%d_empty" % page)
	# Grup seç: özet dolar.
	flow.open_law_page(0)
	await _wait(0.3)
	var tiles := _find(flow.law_pages, func(n): return n is Button and n.has_meta("group"))
	check("sekiz grup karosu", tiles.size() == 8, str(tiles.size()))
	var picked_group := String(tiles[2].get_meta("group"))
	(tiles[2] as Button).pressed.emit()
	await _wait(0.3)
	check("grup secildi", flow.law_pages._group == picked_group)
	_shot("4_group_selected")
	# Vergi: kademe seç.
	flow.open_law_page(1)
	await _wait(0.3)
	flow.law_pages._tax = 0 if cm.tax_level() != 0 else 2
	flow.law_pages.rebuild()
	await _wait(0.3)
	_shot("5_tax_selected")
	# Anayasa: baraj değiştir.
	flow.open_law_page(2)
	await _wait(0.3)
	flow.law_pages._step("threshold", 1)
	flow.law_pages._step("seat_method", 1)
	await _wait(0.3)
	check("anayasa taslagi degisti", flow.law_pages._changed("threshold", flow.law_pages._current_rules()))
	_shot("6_const_changed")
	# Sunma: anayasa teklifi gider, liste geri gelir.
	var before: bool = cm.has_proposed_law_this_round(me, "constitution")
	(_find(flow.law_pages, func(n): return n is Button and n.has_meta("law_submit"))[0] as Button).pressed.emit()
	await _wait(0.5)
	check("anayasa sunuldu", not before and cm.has_proposed_law_this_round(me, "constitution"))
	# Sıra başkasında: pencere açılır, sayfalar gezilir.
	gm._set_phase(gm.Phase.GOVERNING)
	cm.current_turn_index = cm.turn_order.find(gov)
	cm._push_state({"type": "timer"})
	await _wait(0.4)
	scene._on_parliament_button_pressed()
	await _wait(0.5)
	check("sira baskasindayken meclis acildi", flow.visible and flow._view_only)
	_shot("7_view_only")
	flow.open_law_page(1)
	await _wait(0.3)
	check("sira baskasindayken vergi sayfasi gezildi", flow.law_pages.is_visible_in_tree())
	_shot("8_view_only_tax")
	flow.close_flow()
	scene._open_shop()
	await _wait(0.4)
	check("sira baskasindayken kart pazari acildi", is_instance_valid(scene._shop) and scene._shop.is_inside_tree())
	_shot("9_shop")
	print("=== LAW PAGES PREVIEW: %s ===" % ("PASS" if fails == 0 else "%d HATA" % fails))
	quit()
