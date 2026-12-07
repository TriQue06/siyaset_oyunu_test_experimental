extends SceneTree
## SEÇİM BAŞLANGIÇ YILI (0.0.393): lobi ayarı takvimi, kaydı ve sınırları belirler.
##   godot --headless --path . --script res://tools/smoke_test_start_year.gd

var failures := 0

func check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		print("  [HATA] ", label)
	else:
		print("  [OK]  ", label)

func _initialize() -> void:
	await process_frame
	var mm = root.get_node("MultiplayerManager")
	mm.start_offline("Barış")
	check(int(mm.world_settings["start_year"]) == 2000 and GameRules.START_YEAR == 2000, "varsayılan 2000")
	check(mm.election_count == 6 and is_equal_approx(mm.election_interval, 2.0), "varsayılan 6 seçim, 2 yılda bir")
	check(GameRules.ELECTION_COUNT_MAX == 16, "en çok 16 seçim")
	check(mm.WORLD_OPTIONS["turn_seconds"] == [60, 90, 120] and int(mm.world_settings["turn_seconds"]) == 90, "tur süresi 60/90/120, varsayılan 90")
	check(not mm.VOTE_TIME_OPTIONS.has(60), "oylama süresinde 60 yok")
	mm.set_world_setting("start_year", 1985)
	check(GameRules.START_YEAR == 1985 and GameRules.year_of_round(1) == 1985, "1985'e çekildi, ilk tur 1985")
	mm.set_world_setting("start_year", 1800)
	check(GameRules.START_YEAR == 1985, "sınır dışı yıl reddedilir")
	# Kayıt / ağ: JSON'dan ondalıklı gelen yıl tam sayıya çevrilir.
	var world: Dictionary = mm.world_settings.duplicate()
	world["start_year"] = 2010.0
	mm._apply_world_settings(world)
	check(GameRules.START_YEAR == 2010 and mm.world_settings["start_year"] is int, "ondalıklı gelen yıl kabul edilir")
	var scene: Node = (load("res://scenes/RoomLobby.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame
	scene.year_edit.text = "1999"
	scene._commit_start_year()
	check(GameRules.START_YEAR == 1999 and scene.year_edit.text == "1999", "yazılan yıl uygulanır")
	scene.year_edit.text = "abc"
	scene._commit_start_year()
	check(GameRules.START_YEAR == 1999 and scene.year_edit.text == "1999", "geçersiz yazı eski yıla döner")
	scene._change_start_year(1)
	check(GameRules.START_YEAR == 2000, "artı düğmesi bir yıl ileri")
	scene.queue_free()
	mm.leave_room()
	print("=== %s ===" % ("TUM TESTLER GECTI" if failures == 0 else "%d TEST BASARISIZ" % failures))
	quit(1 if failures > 0 else 0)
