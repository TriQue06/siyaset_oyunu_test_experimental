extends SceneTree
## SİYASETÇİ PROFİLİ TESTİ: harita oyun başında kurulur, memleket ve meslek
## kuralları oyuna doğru yansır (bkz. PP).
##   godot --headless --path . --script res://tools/smoke_test_politician.gd

var _failed := 0
## Autoload'lardan sonra yüklenir (sınıf autoload adlarını kullanıyor).
var PP

## Meslek etkisi kontrolü: meslekler kapalıyken (0.0.314) atlanır.
func check(label: String, ok: bool, detail: String = "") -> void:
	if not ok:
		_failed += 1
	print("  [%s]  %s%s" % ["OK" if ok else "HATA", label, ("  -> " + detail) if detail != "" else ""])

func _initialize() -> void:
	load("res://scripts/bot_brain.gd").skill_variance = false
	await process_frame
	PP = load("res://scripts/politician_presets.gd")
	var mm = root.get_node("MultiplayerManager")
	var cm = root.get_node("CardManager")
	var pm = root.get_node("PartyManager")
	var gmap = root.get_node("GameMap")
	root.get_node("BotManager").set_process(false)

	print("=== SIYASETCI PROFILI ===")
	mm.start_offline("Barış")
	for i in 3:
		mm.add_bot()
	mm.start_game()
	check("harita oyun baslarken kuruldu", mm.game_map_seed != 0 and not gmap.province_ids().is_empty())
	var map_before: Array = gmap.province_ids().duplicate()
	pm.set_my_politician(PP.make("Ayla", "Gökyelken", "is_insani", "f"))
	var core: Array = ["isci", "ilerici"]
	pm.set_party_and_ready("Yeni Yol", 3, Color.WHITE, Color("F20C1F"), core, true)
	var me: int = mm.owner_id
	check("oyun basladi", mm.stage == mm.Stage.IN_GAME)
	check("oyun ayni haritada", gmap.province_ids() == map_before)
	check("kimlik korunur, meslek saklanmaz", String(pm.politicians[me]["first_name"]) == "Ayla" and not pm.politicians[me].has("background"))
	check("baslangicta teskilat yok", cm.org_count(me) == 0)
	var first_income: float = cm.turn_income(me) if cm.current_turn_peer_id() == me else 0.0
	check("meslek ek para vermez", is_equal_approx(cm.funds_of(me), GameRules.FUNDS_START + first_income))
	check("cekirdek gruplar korundu (botlar az pay alabilir)", float(pm.parties[me]["groups"]["isci"]) <= VoterGroups.CORE_START * 1.3 and float(pm.parties[me]["groups"]["isci"]) > VoterGroups.CORE_START * 0.8, str(pm.parties[me]["groups"]["isci"]))
	# Rastgele isim ve güvenilirlik.
	var all_ok := true
	var seen := {}
	for i in 500:
		var n: Dictionary = PP.random_name()
		seen[n["surname"]] = true
		if PP.is_banned_surname(String(n["surname"])) or String(n["first_name"]) == "":
			all_ok = false
	check("500 rastgele isimde yasakli soyad yok", all_ok)
	var males := 0
	for i in 4000:
		if PP.random_name()["gender"] == "m":
			males += 1
	check("botlarin ~%75'i erkek", absf(males / 4000.0 - 0.75) < 0.03, "%.3f" % (males / 4000.0))
	var gender_ok := true
	for i in 300:
		if PP.FEMALE_NAMES.has(PP.random_first_name("m")) or PP.MALE_NAMES.has(PP.random_first_name("f")):
			gender_ok = false
	check("ad secilen cinsiyete uyar (unisex ikisinde)", gender_ok and PP.names_for("m").has("Deniz") and PP.names_for("f").has("Deniz"))
	check("Umit ve Ozgur sadece erkek", not PP.names_for("f").has("Ümit") and not PP.names_for("f").has("Özgür") and PP.names_for("m").has("Ümit") and PP.names_for("m").has("Özgür"))
	check("istenen adlar var", PP.MALE_NAMES.has("Recep") and PP.MALE_NAMES.has("Necdet") and PP.FEMALE_NAMES.has("Meral") and PP.FEMALE_NAMES.has("Tansu"))
	var overlap := false
	for n in PP.MALE_NAMES:
		if PP.FEMALE_NAMES.has(n) or PP.UNISEX_NAMES.has(n):
			overlap = true
	check("erkek ve kadin listeleri ayrik", not overlap)
	check("soyadlar cesitli", seen.size() > 300, str(seen.size()))
	var yilmaz := false
	for i in 2000:
		if PP.random_surname() == "Yılmaz":
			yilmaz = true
	check("Yilmaz soyadi cikabilir", yilmaz)
	check("Karabulut gecerli", not PP.is_banned_surname("Karabulut"))
	check("Bayraktar, Soylu, Albayrak yasakli", PP.is_banned_surname("Bayraktar") and PP.is_banned_surname("Soylu") and PP.is_banned_surname("Albayrak"))
	check("elle yazilan gercek soyad kabul edilir (kara liste yalniz rastgelede)", PP.is_valid(PP.make("Ali", "Erdoğan", "sendikaci")))
	check("rastgele soyad kullanilani vermez", not PP.random_surname(["Gökyelken"]).is_empty())
	var bot_surnames := {}
	for b in mm.bot_ids():
		bot_surnames[PP.surname_of(b)] = true
	check("botlarin soyadlari farkli ve dolu", bot_surnames.size() == mm.bot_ids().size() and not bot_surnames.has(""))
	check("guvenilirlik 100 baslar", is_equal_approx(cm.credibility_of(me), 100.0))
	check("oy kaybinda dusus", is_equal_approx(cm.credibility_drop(20.0, 17.0), 11.0))
	check("oy artisinda dusus yok", cm.credibility_drop(17.0, 20.0) == 0.0)
	cm.credibility[me] = 100.0
	cm._update_credibility({me: 20.0}, {me: 15.0})
	check("guvenilirlik guncellendi", is_equal_approx(cm.credibility_of(me), 85.0), str(cm.credibility_of(me)))

	# 0.0.222: isim dili düğmesi.
	check("isim dili sirayla: tr -> en -> tr", PP.next_name_lang("tr") == "en" and PP.next_name_lang("en") == "tr")
	check("dil dugmesi dilin kendi adini yazar", PP.name_lang_title("tr") == "Türkçe" and PP.name_lang_title("en") == "English")
	var en_ok := true
	for i in 50:
		var first: String = PP.random_first_name("f", "", null, "en")
		var last: String = PP.random_surname([], null, "en")
		if not (PP.EN_FEMALE_NAMES + PP.EN_UNISEX_NAMES).has(first) or not PP.EN_SURNAMES.has(last) or PP.is_banned_surname(last):
			en_ok = false
	check("Ingilizce ad ve soyad uretilir, gercek siyasetci soyadi yok", en_ok)
	check("yabanci siyasetci soyadi kara listede (rastgele uretimde)", PP.is_banned_surname("Trump"))
	check("elle yazilan kara liste soyadi gecerli", PP.is_valid(PP.make("Ahmet", "Soylu", "")))

	print("")
	print("=== %s ===" % ("TUM TESTLER GECTI" if _failed == 0 else "%d TEST BASARISIZ" % _failed))
	quit(1 if _failed > 0 else 0)
