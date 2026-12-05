extends SceneTree
## Başkanlıklı seçim gecesi (0.0.371): iki ekran (vekil / başkanlık), kayan
## geçiş, alttaki önizlemeler ve ikinci tur gecesi. Ekran görüntüleri
## user:// altına "pres_night_*.png" olarak kaydedilir.
##   godot --script res://tools/presidential_night_preview.gd

const PARTIES := [
	{"name": "Yeni Yol", "leader": "Sen", "color": "F20C1F", "icon": 0, "core": ["isveren", "milliyetci"]},
	{"name": "Halkçı", "leader": "Bot Ayşe", "color": "1C48C9", "icon": 5, "core": ["isci", "milliyetci"]},
	{"name": "Millet", "leader": "Bot Mehmet", "color": "F2920C", "icon": 12, "core": ["dindar", "milliyetci"]},
	{"name": "Özgürlük", "leader": "Bot Deniz", "color": "8C21C2", "icon": 20, "core": ["isveren", "ilerici"]},
	{"name": "Yeşiller", "leader": "Bot Can", "color": "29A33D", "icon": 6, "core": ["isci", "ozerkci"]},
	{"name": "Anadolu", "leader": "Bot Elif", "color": "13DBED", "icon": 30, "core": ["dindar", "ozerkci"]},
]

var _failures := 0

func _check(ok: bool, text: String) -> void:
	if not ok:
		_failures += 1
		print("  [HATA] ", text)

func _initialize() -> void:
	await process_frame
	var forced := OS.get_environment("PREVIEW_SIZE")
	if forced != "":
		var parts := forced.split("x")
		for i in 3:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(int(parts[0]), int(parts[1])))
			await process_frame
	await process_frame
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	mm.room_code = ""
	mm.election_threshold = 7.0
	mm.players = {}
	mm.world_settings["presidential"] = 1
	pm.parties = {}
	for i in PARTIES.size():
		var p: Dictionary = PARTIES[i]
		mm.players[i + 1] = {"name": p["leader"], "bot": true}
		pm.parties[i + 1] = {
			"name": p["name"], "icon_index": p["icon"], "icon_color": Color.WHITE,
			"bg_color": Color(p["color"]), "core": (p["core"] as Array).duplicate(), "groups": VoterGroups.start_affinities(p["core"]), "ready": true,
		}
	cm.init_game()
	cm.turn_order = [1, 2, 3, 4, 5, 6]
	# 0.0.377: 3 -> 1, 4 -> 2 protokol ortağı; 5 ve 6 kendi adayı.
	cm.protocols = {1: {"members": {3: []}, "offers": {}, "declined": {}}, 2: {"members": {4: []}, "offers": {}, "declined": {}}}
	cm._hold_election(1, false)
	cm.election_night_mode = "full"
	_check(not cm.presidential_night.is_empty(), "ilk seçimde başkanlık gecesi verisi yok")
	_check((cm.presidential_night.get("candidates", []) as Array).size() == 4, "aday sayısı 4 olmalı")
	print("başkanlık sonucu: ", cm.presidential_night.get("result", {}), " finalist: ", cm.finalists, " başkan: ", cm.president)

	var out := OS.get_user_data_dir()
	var scene: Node = (load("res://scenes/ElectionResults.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for i in 5:
		await process_frame
	_check(scene._dual, "ilk seçim gecesi iki ekranlı olmalı")
	_check(scene._pages.size() == 2, "iki sayfa olmalı")
	_check(scene._minis.size() == 2, "iki önizleme olmalı")
	# Zorunlu geçiş: 5 saniye sonra kendiliğinden başkanlık ekranına kayar.
	scene._switch_left = 0.01
	for i in 4:
		await process_frame
	_check(scene._page_index == 1, "5 saniyelik geçiş başkanlık ekranına kaydırmadı")
	await create_timer(0.4).timeout
	_shot(out, "pres_night_slide")
	# Önizlemeye tıklama: vekil ekranına dön, sayaç baştan.
	scene._minis[0].pressed.emit(0)
	_check(scene._page_index == 0 and scene._switch_left > GameRules.ELECTION_NIGHT_SWITCH - 0.1, "önizleme tıklaması geçiş yapmadı")
	for moment in [6.0, 14.0, GameRules.ELECTION_NIGHT_SECONDS]:
		scene._t = moment
		scene._refresh_left = 0.0
		scene._map_refresh_left = 0.0
		for page in 2:
			scene._go_page(page)
			await create_timer(1.2).timeout
			_shot(out, "pres_night_%02d_%s" % [int(moment), "vekil" if page == 0 else "baskan"])
	_check(scene._finished, "gece bitmedi")
	var cands: float = 0.0
	for c in scene._pres_shares:
		cands += float(scene._pres_shares[c])
	_check(absf(cands - 100.0) < 0.01, "aday oranları toplamı 100 değil: %s" % cands)
	scene._hold_left = 0.0
	for i in 75:
		await process_frame
	_check(scene._paper_started, "gazete başlamadı")
	_check(scene._papers.size() == 1, "başkanlık gazetesi sırada beklemeli")
	_shot(out, "pres_night_paper1")
	scene.queue_free()
	await process_frame

	# İkinci tur gecesi (yalnız başkanlık ekranı).
	if cm.finalists.is_empty():
		cm.president = -1
		cm.finalists = [1, 2]
	cm.protocols = {1: {"members": {3: []}, "offers": {}, "declined": {}}, 2: {"members": {4: [], 5: []}, "offers": {}, "declined": {}}}
	cm._count_presidential()
	cm.election_night_mode = "runoff"
	var runoff: Node = (load("res://scenes/ElectionResults.tscn") as PackedScene).instantiate()
	root.add_child(runoff)
	for i in 5:
		await process_frame
	_check(not runoff._dual and runoff._pages.size() == 1 and runoff._race == null, "ikinci tur gecesi yalnız başkanlık ekranı olmalı")
	_check(is_equal_approx(runoff._duration, GameRules.RUNOFF_NIGHT_SECONDS), "ikinci tur süresi")
	for moment in [5.0, GameRules.RUNOFF_NIGHT_SECONDS]:
		runoff._t = moment
		runoff._refresh_left = 0.0
		runoff._map_refresh_left = 0.0
		await create_timer(1.0).timeout
		_shot(out, "pres_night_runoff_%02d" % int(moment))
	_check(runoff._finished and runoff._office.state == "winner", "ikinci tur sonunda başkan çıkmadı")
	runoff._hold_left = 0.0
	for i in 75:
		await process_frame
	_shot(out, "pres_night_runoff_paper")
	print("başkan: ", cm.president)
	print("=== PREVIEW DONE (%d hata) ===" % _failures)
	quit(1 if _failures > 0 else 0)

func _shot(out: String, name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var path := "%s/%s.png" % [out, name]
	root.get_texture().get_image().save_png(path)
	print("screenshot: ", path)
