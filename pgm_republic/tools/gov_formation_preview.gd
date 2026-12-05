extends SceneTree
## Hükümet kurma ekranı: ortak ekle/çıkar sonrası renkler doğru mu?
## `godot --path . --resolution 1280x720 --script res://tools/gov_formation_preview.gd`

func _initialize() -> void:
	# PREVIEW_SIZE=1280x720 gibi: kullanıcının tam ekran ayarına dokunmadan pencere boyutu.
	await process_frame
	if OS.get_environment("PREVIEW_LANG") != "":
		# Ayar dosyasına yazmadan (GameSettings açılışta dili yükledikten sonra).
		root.get_node("GameSettings").language = OS.get_environment("PREVIEW_LANG")
		TranslationServer.set_locale(OS.get_environment("PREVIEW_LANG"))
	var forced := OS.get_environment("PREVIEW_SIZE")
	if forced != "":
		var parts := forced.split("x")
		for i in 3:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(int(parts[0]), int(parts[1])))
			await process_frame
	await process_frame
	await process_frame
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	var gm = root.get_node("GovernmentManager")
	mm.room_code = ""
	mm.players = {}
	pm.parties = {}
	var colors := [Color("E0283A"), Color("2B8FD9"), Color("F08A24"), Color("7B5BD6"), Color("2BB5A8")]
	var me: int = root.multiplayer.get_unique_id()
	var ids := [me, 2, 3, 4, 5]
	for i in ids.size():
		mm.players[ids[i]] = {"name": "Lider %d" % i, "bot": i != 0}
		pm.parties[ids[i]] = {
			"name": ["Yeni Yol", "Mavi Hareket", "Emek Birliği", "Ilım Cephesi", "Toprak Partisi"][i], "icon_index": i, "icon_color": Color.WHITE,
			"bg_color": colors[i], "groups": VoterGroups.start_affinities([["isci", "ilerici"], ["isveren", "milliyetci"], ["isci", "ozerkci"], ["dindar", "milliyetci"], ["emekli", "dindar"]][i]), "ready": true,
		}
	cm.init_game()
	# Önizleme: tabanlar daha geniş (yalnız çekirdek gruplar değil).
	var extra := [{"genc": 9.0, "ozerkci": 4.0}, {"emekli": 6.0, "dindar": 5.0}, {"genc": 6.0, "ilerici": 8.0}, {"emekli": 7.0}, {"milliyetci": 6.0, "isci": 5.0}]
	for i in ids.size():
		for g in extra[i].keys():
			pm.parties[ids[i]]["groups"][g] = extra[i][g]
	cm.last_seats = {me: 112, 2: 68, 3: 41, 4: 25, 5: 54}
	cm.last_vote_shares = {me: 37.0, 2: 23.0, 3: 14.0, 4: 8.0, 5: 18.0}
	gm.start_formation()

	var screen: Node = (load("res://scenes/GovernmentFormation.tscn") as PackedScene).instantiate()
	root.add_child(screen)
	await process_frame
	await process_frame
	await create_timer(0.4).timeout
	var shot := func(name: String):
		var img := root.get_viewport().get_texture().get_image()
		img.save_png("user://gov_%s.png" % name)
		print("kaydedildi: gov_%s.png" % name)
	# 1) Başlangıç: sadece görevli parti ortak.
	shot.call("1_baslangic")
	# 2) Parti 2 eklendi.
	screen._on_partner_toggled(2)
	await process_frame
	await create_timer(0.3).timeout
	shot.call("2_eklendi")
	print("ortaklar: ", screen._partners)
	# 3) Çıkarıldı.
	screen._on_partner_toggled(2)
	await process_frame
	await create_timer(0.3).timeout
	shot.call("3_cikarildi")
	# 4) Tekrar eklendi: renk orijinaline dönmeli.
	screen._on_partner_toggled(2)
	await process_frame
	await create_timer(0.3).timeout
	shot.call("4_tekrar_eklendi")
	print("ortaklar: ", screen._partners)
	# 5) Ucuncu ortak ve gorev dagitimi (gorev kartina dokunmak sirayla dondurur)
	screen._on_partner_toggled(3)
	for post_id in ["pm", "ministry_foreign", "ministry_justice"]:
		screen._on_post_pressed(post_id)
	screen._on_post_pressed("ministry_health")
	screen._on_post_pressed("ministry_health")
	await process_frame
	await create_timer(0.3).timeout
	shot.call("5_dagitim")
	screen._on_sort_pressed("closeness")
	await process_frame
	await create_timer(0.3).timeout
	shot.call("5b_yakinlik")
	print("teklif: ", screen._full_assignments())
	screen._on_partner_toggled(3)
	await process_frame
	await create_timer(0.3).timeout
	shot.call("6_dagitim_cikarildi")
	screen._on_partner_toggled(3)
	await process_frame
	await create_timer(0.3).timeout
	shot.call("7_dagitim_tekrar_eklendi")
	quit()
