class_name GovernmentHud
extends RefCounted
## Oyun ekranının sol panelindeki kategoriler (hükümet, puan tablosu) ve
## meclis durum metni. Hepsi mevcut autoload durumundan okuyarak çizer,
## kendi durumu yoktur.

## Konsept .gov .chipico: 32 px pul.
const BADGE_SIZE := Vector2(32.0 / 1.5, 32.0 / 1.5)
const BADGE_ICON_PIXEL_SIZE := 48

## Hükümet panelinde açık onay satırı ("" / "withdraw" / "dissolve").
static var _confirming := ""

static func party_name_of(peer_id: int) -> String:
	return PartyManager.data_of(peer_id).get("name", "?")

static func leader_name_of(peer_id: int) -> String:
	return PoliticianPresets.display_name(peer_id)

static func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

## Konsept .gov: anahtar Nunito 800 (soluk), değer PGM Display (koyu).
static func _label(text: String, font_size: int, color: Color = UiTheme.TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if color == UiTheme.TEXT_MUTED:
		label.add_theme_font_override("font", UiTheme.mono_regular())
	else:
		label.add_theme_font_override("font", UiTheme.mono(true))
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return label

## Bölüm başlığı: monospace, altın, "> " önekli (tarzın imzası).
static func section_title(text: String) -> Label:
	return UiTheme.section_label(text)

## Monospace etiket: tablodaki sayılar sütun sütun hizalansın.
static func _mono_label(text: String, font_size: int, color: Color) -> Label:
	var label := _label(text, font_size, Color.WHITE)
	label.add_theme_font_override("font", UiTheme.mono())
	label.add_theme_color_override("font_color", color)
	return label

static func _badge(peer_id: int) -> Control:
	var badge := PartyBadge.build(PartyManager.data_of(peer_id), BADGE_SIZE, BADGE_ICON_PIXEL_SIZE)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return badge

## "Başbakan [logo] Parti  ·  Yrd. [logo]" — TEK SATIR.
## Dar sol panelde iki parti adı yan yana sığmıyor, ikisi de kırpılıyordu;
## bu yüzden yardımcının partisi sadece LOGOSUYLA gösterilir (adı ipucunda).
## Başbakan ve Yardımcısı yan yana iki kartta: parti logosu ve kalın parti adı.
## Başbakan ve ortakların başbakan yardımcılıkları (0.0.374: her ortak bir
## yardımcılık alır; tek başına iktidarda yardımcı yok).
static func _leadership_row(pm: int, deputies: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	# 0.0.379: başbakan / başkan kartı yardımcılardan geniş (başlıklar
	# kaydırılır, uzun "BAŞKAN YARDIMCISI" kartı genişletip başkanı ezmez).
	var head := _post_card(GovernmentPresets.post_title(GovernmentPresets.POST_PM), pm, CardManager.president != -1 and pm == CardManager.president)
	head.size_flags_stretch_ratio = 1.35
	row.add_child(head)
	var title := L.t("Başkan yardımcısı") if CardManager.president != -1 else L.t("Başbakan Yrd.")
	if deputies.size() <= 1:
		row.add_child(_post_card(title, int(deputies[0]) if not deputies.is_empty() else -1))
		return row
	# 0.0.389: ÇOK YARDIMCI (2+): yan yana daralan kartlar taşıyordu. Başkan
	# kartı tam genişlikte üstte; yardımcılar altta TEK kartta, küçük
	# madalyalı bir ızgarada (en çok 3 sütun, gerekirse alt satıra iner).
	head.size_flags_stretch_ratio = 1.0
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 6)
	stack.add_child(row)
	stack.add_child(_deputies_card(L.t("Başkan yardımcıları") if CardManager.president != -1 else L.t("Başbakan yardımcıları"), deputies))
	return stack

## Birden çok yardımcı: tek kart, başlık + küçük madalya ızgarası.
static func _deputies_card(title: String, deputies: Array) -> Control:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := BoardBox.new()
	style.fill = UiTheme.ROW
	style.set_radius(14)
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	style.content_margin_left = 6
	style.content_margin_right = 6
	card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	var key := _label(title.to_upper(), 9, UiTheme.TEXT_MUTED)
	key.add_theme_font_override("font", UiTheme.body_black())
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(key)
	var grid := GridContainer.new()
	grid.columns = mini(3, deputies.size())
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(grid)
	for pid in deputies:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 3)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size.x = 1
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var medal := PartyBadge.medal(PartyManager.data_of(int(pid)), 34.0)
		medal.tooltip_text = party_name_of(int(pid))
		cell.add_child(medal)
		var name := _label(party_name_of(int(pid)), 10)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.clip_text = true
		name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name.custom_minimum_size.x = 1
		cell.add_child(name)
		grid.add_child(cell)
	return card

## Hükümetteki başbakan yardımcıları (ortak partiler), sıralı.
static func _deputies_of(government: Dictionary) -> Array:
	var ids: Array = []
	for post_id in government.keys():
		if GovernmentPresets.is_deputy(String(post_id)) and not ids.has(int(government[post_id])):
			ids.append(int(government[post_id]))
	ids.sort()
	return ids

static func _post_card(title: String, pid: int, seal: bool = false) -> Control:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Konsept A: düz açık mavi satır kartı, gölge / kenar yok.
	var style := BoardBox.new()
	style.fill = UiTheme.ROW
	style.set_radius(14)
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	style.content_margin_left = 4
	style.content_margin_right = 4
	card.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	var key := _label(title.to_upper(), 9, UiTheme.TEXT_MUTED)
	key.add_theme_font_override("font", UiTheme.body_black())
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	key.custom_minimum_size.x = 1
	box.add_child(key)
	if pid == -1:
		var none := _label("—", 16)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(none)
		return card
	var medal: Control
	if seal:
		# BAŞKAN (0.0.371): madalya yerine ortasında parti logosu olan mühür.
		var party: Dictionary = PartyManager.data_of(pid)
		medal = PresidentSeal.make(58.0, "", party.get("bg_color", PresidentSeal.GOLD),
			PartyPresets.get_icon_texture(int(party.get("icon_index", 0)), 64) if party.has("icon_index") else null)
		medal.mouse_filter = Control.MOUSE_FILTER_PASS
		medal.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		style.fill = Color("FFF4D2")
		style.rings = [[0.0, 3.0, UiTheme.GOLD]]
	else:
		medal = PartyBadge.medal(PartyManager.data_of(pid), 46.0)
	box.add_child(medal)
	# 0.0.355: yalnız parti adı, kalın (başkanın adı madalyanın ipucunda).
	var party := _label(party_name_of(pid), 11)
	party.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	party.clip_text = true
	party.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(party)
	return card

## Eski tek satırlık başkan / yardımcı satırı (kullanılmıyor, önizlemeler için).
static func _leadership_row_compact(pm: int, deputy: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var pm_label := _label(GovernmentPresets.post_title(GovernmentPresets.POST_PM), UiTheme.fs(16), UiTheme.TEXT_MUTED)
	row.add_child(pm_label)
	var chip := _party_chip(pm, true)
	row.add_child(chip)
	var used := pm_label.get_combined_minimum_size().x + 28.0 + 16.0
	if deputy != -1:
		var dep_label := _label(L.t("Yrd."), UiTheme.fs(16), UiTheme.TEXT_MUTED)
		row.add_child(dep_label)
		row.add_child(_party_chip(deputy, false))
		used += dep_label.get_combined_minimum_size().x + 28.0 + 12.0
	# Parti adı KISALTILMAZ: sığmazsa yazısı küçülür (sütun ~256 px).
	var name_label := chip.get_node_or_null("Name") as Label
	if name_label != null:
		var room := 250.0 - used
		var font := name_label.get_theme_font("font")
		var size := UiTheme.fs(20)
		while size > 8 and font.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > room:
			size -= 1
		name_label.add_theme_font_size_override("font_size", size)
	return row

## Küçük "logo (+ parti adı)" öbeği. Ad gösterilmese de ipucunda durur.
static func _party_chip(peer_id: int, show_name: bool) -> Control:
	if peer_id == -1:
		return _label("—", 13)
	var chip := HBoxContainer.new()
	chip.add_theme_constant_override("separation", 4)
	# Kalan genişliği ADI GÖSTEREN öbek alır; sadece logo olan öbek büzülür.
	if show_name:
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	chip.add_child(_badge(peer_id))
	if show_name:
		var name_label := _label(party_name_of(peer_id), UiTheme.fs(20))
		name_label.name = "Name"
		name_label.clip_text = true
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_child(name_label)
	return chip

## "Başbakan: [logo] Parti" satırı.
static func _post_row(title: String, peer_id: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var title_label := _label(title, 12, UiTheme.TEXT_MUTED)
	title_label.custom_minimum_size = Vector2(92, 0)
	row.add_child(title_label)
	if peer_id == -1:
		row.add_child(_label("—", 13))
		return row
	row.add_child(_badge(peer_id))
	var name_label := _label(party_name_of(peer_id), 13)
	name_label.clip_text = true
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)
	return row

## Kurulu hükümet: başbakan ve yardımcısının partisi, her partinin bakanlık
## sayısı (logo + sayı) ve meclis gücü.
## Mecliste bir hükümet teklifi oylanırken kurulu hükümet yerine OYLANAN
## hükümet aynı düzende gösterilir — herkes neye oy verdiğini görsün.
static func fill_government_panel(box: VBoxContainer) -> void:
	_clear(box)
	if GovernmentManager.is_voting() and GovernmentManager.proposal_kind == GovernmentManager.KIND_GOVERNMENT:
		# İki satır: tek satırda sol paneli genişletip yandaki alanı itiyordu.
		var title := section_title(L.t("%s\n%s teklifi") % [
			L.t("KOALİSYON GÖRÜŞMESİ") if GovernmentManager.is_coalition_stage() else L.t("OYLANAN HÜKÜMET"),
			party_name_of(GovernmentManager.proposal_peer_id)])
		box.add_child(title)
		_fill_cabinet(box, GovernmentManager.proposal_assignments)
		return

	box.add_child(section_title(L.t("HÜKÜMET")))
	if not GovernmentManager.has_government():
		box.add_child(_label(L.t("Hükümet yok"), 13, UiTheme.TEXT_MUTED))
		return
	_fill_cabinet(box, GovernmentManager.government)

	var me := box.multiplayer.get_unique_id()
	# 0.0.300: ortak "Koalisyondan Çekil", başbakan "Koalisyonu Dağıt" /
	# "Hükümetten Ayrıl". Basınca onay satırı açılır: Onayla ya da Vazgeç.
	var kind := ""
	var title := ""
	var warning := ""
	var presidential := CardManager.president != -1
	if GovernmentManager.can_withdraw(me):
		kind = "withdraw"
		if presidential:
			title = L.t("Hükümetten Ayrıl")
			warning = L.t("Bakanlıkların başkanın partisine geçer. Başkanlık protokolün etkilenmez; o sonraki seçim içindir.")
		else:
			title = L.t("Koalisyondan Çekil")
			warning = L.t("Görevlerin başbakanın partisine geçer. Ortağın yalnız kalıp düşerse −%d puan alır.") % GovernmentPresets.ABANDONED_FALL_PENALTY
	elif GovernmentManager.can_dissolve_government(me):
		kind = "dissolve"
		var coalition := GovernmentManager.government_party_ids().size() > 1
		if presidential:
			title = L.t("Başkanlıktan İstifa Et")
			warning = L.t("Hükümet tamamen dağılır, tur sonunda seçime gidilir.")
		else:
			title = L.t("Koalisyonu Dağıt") if coalition else L.t("Hükümetten Ayrıl")
			warning = L.t("Hükümet düşer ve yeni hükümet kurulur.")
	if kind == "":
		_confirming = ""
		return
	if _confirming != kind:
		_confirming = ""
		var leave := Button.new()
		UiSkin.skin_button(leave)
		leave.text = title
		leave.add_theme_font_size_override("font_size", 12)
		UiSkin.set_side_icon(leave, "koalisyondan_cekil", 16)
		leave.pressed.connect(func():
			_confirming = kind
			fill_government_panel.call_deferred(box))
		box.add_child(leave)
		return
	box.add_child(_label(L.t("%s: emin misin?") % title, 12))
	var hint := _label(warning, 11, UiTheme.TEXT_MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(150, 0)
	box.add_child(hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var cancel := Button.new()
	UiSkin.skin_button(cancel)
	cancel.text = L.t("Vazgeç")
	cancel.add_theme_font_size_override("font_size", 12)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(func():
		_confirming = ""
		fill_government_panel.call_deferred(box))
	row.add_child(cancel)
	var confirm := Button.new()
	UiSkin.skin_color_button(confirm, UiTheme.RED_DARK)
	confirm.text = L.t("Onayla")
	confirm.add_theme_font_size_override("font_size", 12)
	confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm.pressed.connect(func():
		_confirming = ""
		if kind == "withdraw":
			GovernmentManager.withdraw_from_coalition()
		else:
			GovernmentManager.dissolve_government())
	row.add_child(confirm)
	box.add_child(row)

## government: post_id -> peer_id
static func _fill_cabinet(box: VBoxContainer, government: Dictionary) -> void:
	var party_ids: Array = []
	for post_id in government.keys():
		var owner: int = int(government[post_id])
		if not party_ids.has(owner):
			party_ids.append(owner)

	# BAŞBAKAN ve YARDIMCISI TEK SATIRDA: ikisini ayrı satıra yaymak paneli
	# gereksiz uzatıyordu, üstelik yardımcı çoğu zaman boş kalıyor.
	box.add_child(_leadership_row(
		int(government.get(GovernmentPresets.POST_PM, -1)), _deputies_of(government)))

	# Bakanlık sayıları, hükümet partilerinin sırasıyla.
	var ministries: Dictionary = {}
	for post_id in government.keys():
		if post_id == GovernmentPresets.POST_PM or GovernmentPresets.is_deputy(String(post_id)):
			continue
		var peer_id: int = int(government[post_id])
		ministries[peer_id] = int(ministries.get(peer_id, 0)) + 1

	var ministry_row := HBoxContainer.new()
	ministry_row.add_theme_constant_override("separation", 6)
	# Konsept A: yazı yerine bina simgesi (ad ipucunda).
	var ministry_icon := UiIcons.rect("bank", 16.0, UiTheme.TEXT_MUTED)
	ministry_icon.mouse_filter = Control.MOUSE_FILTER_PASS
	ministry_row.add_child(ministry_icon)
	var chips := HFlowContainer.new()
	chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips.add_theme_constant_override("h_separation", 10)
	chips.add_theme_constant_override("v_separation", 4)
	for peer_id in party_ids:
		if not ministries.has(peer_id):
			continue
		var chip := HBoxContainer.new()
		chip.add_theme_constant_override("separation", 3)
		chip.add_child(_badge(peer_id))
		chip.add_child(_label("×%d" % int(ministries[peer_id]), 13))
		chips.add_child(chip)
	ministry_row.add_child(chips)
	box.add_child(ministry_row)

	var seats := 0
	for peer_id in party_ids:
		seats += GovernmentManager.seats_of(peer_id)
	var total := GovernmentManager.total_seats()
	var majority: bool = seats * 2 > total
	# Konsept A: meclis simgesi + "191/300"; çoğunluk yeşil onay, azınlık
	# kırmızı düz hap.
	var summary := HBoxContainer.new()
	summary.add_theme_constant_override("separation", 6)
	summary.mouse_filter = Control.MOUSE_FILTER_PASS
	summary.add_child(UiIcons.rect("parl", 16.0, UiTheme.TEXT_MUTED))
	summary.add_child(_label("%d/%d" % [seats, total], 13))
	if majority:
		summary.add_child(UiIcons.rect("check", 15.0, UiTheme.GREEN, 3.0))
	else:
		var tag := _label(L.t("AZINLIK"), 11, UiTheme.ON_COLOR)
		tag.add_theme_font_override("font", UiTheme.body_black())
		var pill := StyleBoxFlat.new()
		pill.bg_color = UiTheme.RED
		pill.set_corner_radius_all(6)
		pill.content_margin_left = 7
		pill.content_margin_right = 7
		tag.add_theme_stylebox_override("normal", pill)
		summary.add_child(tag)
	box.add_child(summary)

## Yasa oylaması: 1. satır yasa ve oy durumu, 2. satır bu oyuncu için oyların
## genel etkisi (yasanın hedef seçmen grubu ve karşıtı).
static func _law_status_text(my_id: int, time_text: String) -> String:
	var law_type := GovernmentManager.proposal_law
	var totals := GovernmentManager.vote_seat_totals()
	var first := L.t("YASA: %s (%s) — %s getirdi · EVET %d / ÇEK. %d / HAYIR %d · %s") % [
		CardPresets.card_title(law_type), CardPresets.law_direction_text(law_type),
		party_name_of(GovernmentManager.proposal_peer_id), totals.x, GovernmentManager.abstain_seats(), totals.y, time_text,
	]
	if GovernmentManager.has_voted(my_id):
		return first + L.t("\nOyun: %s · diğer partilerin oyu bekleniyor") % GovernmentManager.vote_text(GovernmentManager.my_vote())
	# IPUCU SATIRI KALDIRILDI: teklifi veren parti artik parlamento
	# diyagraminin yaninda logosuyla gosteriliyor (bkz. game_screen.gd).
	return first

## Bu oyuncunun oylamadaki yeri için EVET / HAYIR ipuçları.
static func law_vote_hint(my_id: int) -> Dictionary:
	var proposer := GovernmentManager.proposal_peer_id
	if CardPresets.is_tax_law(GovernmentManager.proposal_law):
		var level := CardPresets.tax_law_level(GovernmentManager.proposal_law)
		var now := Economy.tax_title(CardManager.tax_level())
		return {"yes": L.t("EVET: vergi %s olur (gelir %s / dönem)") % [Economy.tax_title(level), Economy.money_full(CardManager.expected_revenue(level))],
			"no": L.t("HAYIR: vergi %s kalır") % now,
			"short": L.t("Vergi %s » %s: seçmen tepkisi kademeli gelir, en çok başbakanın partisi hisseder") % [now, Economy.tax_title(level)]}
	var no_text := L.t("HAYIR: yasaya yakın illerde güç kaybı, zıt illerde kazanç")
	if my_id == proposer:
		return {"yes": L.t("EVET: kabul edilirse yasanın etkisi 2 katına çıkar"), "no": no_text,
			"short": L.t("Senin yasan: kabul edilirse il etkileri 2 kat")}
	var me_gov := GovernmentManager.proposal_gov_ids.has(my_id)
	var proposer_gov := GovernmentManager.proposal_gov_ids.has(proposer)
	if me_gov and not proposer_gov:
		return {"yes": L.t("EVET: muhalefete gündem kaptırırsın — her ilde eksi, yasaya yakın illerde nötr/artı"),
			"no": no_text,
			"short": L.t("İktidardasın: muhalefetin yasasına EVET her ilde eksi (yakın illerde az) · kabul edilirse getiren güçlenir")}
	return {"yes": L.t("EVET: yasaya yakın illerde artı, zıt illerde eksi"), "no": no_text,
		"short": L.t("Etkisi il il değişir: yasaya yakın illerde EVET, zıt illerde HAYIR kazandırır")}

## Hükümet teklifi: 1/2 koalisyon görüşmesi ya da 2/2 meclis oylaması.
static func _government_status_text(my_id: int, time_text: String) -> String:
	var eligible: Array = GovernmentManager.eligible_voter_ids()
	var voted := 0
	for peer_id in eligible:
		if GovernmentManager.has_voted(peer_id):
			voted += 1
	var proposer := party_name_of(GovernmentManager.proposal_peer_id)
	if GovernmentManager.is_coalition_stage():
		var text := L.t("1/2 KOALİSYON GÖRÜŞMESİ — %s teklifi · ortak onayı %d/%d · %s") % [
			proposer, voted, eligible.size(), time_text]
		if eligible.has(my_id) and not GovernmentManager.has_voted(my_id):
			text += L.t("\nORTAK önerildin: EVET kabul, HAYIR ret (çekimser yok)")
		elif my_id == GovernmentManager.proposal_peer_id:
			text += L.t("\nOrtaklarının cevabı bekleniyor")
		return text
	var totals := GovernmentManager.vote_seat_totals()
	var text2 := L.t("2/2 MECLİS OYLAMASI — %s hükümeti · EVET %d / ÇEK. %d / HAYIR %d · %d/%d oy · %s") % [
		proposer, totals.x, GovernmentManager.abstain_seats(), totals.y, voted, eligible.size(), time_text]
	if GovernmentManager.has_voted(my_id):
		text2 += L.t("\nOyun: %s") % GovernmentManager.vote_text(GovernmentManager.my_vote())
	return text2

## Meclis butonlarının altındaki durum metni (kalan süre dahil).
static func proposal_status_text(my_id: int) -> String:
	var time_text := GameRules.format_seconds(GovernmentManager.phase_seconds_left())
	match GovernmentManager.phase:
		GovernmentManager.Phase.FORMING:
			var holder: int = GovernmentManager.mandate_peer_id()
			if holder == -1:
				return ""
			return L.t("%s hükümet kuruyor… (%d. teklif hakkı, %s)") % [
				party_name_of(holder), GovernmentManager.current_attempt_number(), time_text,
			]
		GovernmentManager.Phase.VOTING:
			if GovernmentManager.is_resolving():
				var totals := GovernmentManager.vote_seat_totals()
				return L.t("Oylama tamamlandı — EVET %d / ÇEKİMSER %d / HAYIR %d · sonuç açıklanıyor…") % [
					totals.x, GovernmentManager.abstain_seats(), totals.y]
			if GovernmentManager.proposal_kind == GovernmentManager.KIND_LAW:
				return _law_status_text(my_id, time_text)
			if GovernmentManager.proposal_kind == GovernmentManager.KIND_GOVERNMENT:
				return _government_status_text(my_id, time_text)
			var mine := ""
			if GovernmentManager.has_voted(my_id):
				mine = L.t("  (oyun: %s)") % GovernmentManager.vote_text(GovernmentManager.my_vote())
			var totals_now := GovernmentManager.vote_seat_totals()
			if GovernmentManager.proposal_kind == GovernmentManager.KIND_EARLY:
				return L.t("ERKEN SEÇİM önergesi oylanıyor — %s getirdi · EVET %d / HAYIR %d · %s kaldı%s") % [
					party_name_of(GovernmentManager.proposal_peer_id), totals_now.x, totals_now.y, time_text, mine,
				]
			if GovernmentManager.proposal_kind == GovernmentManager.KIND_CONSTITUTION:
				# 0.0.330: kurallar meclisin üst şeridinde; burada yalnız sayım.
				return L.t("EVET %d / gereken %d (2/3) · %s kaldı%s") % [
					totals_now.x, GovernmentManager.constitution_threshold_seats(), time_text, mine,
				]
			return L.t("GENSORU oylanıyor — %d/%d oy, %s kaldı%s") % [
				GovernmentManager.votes.size(), GovernmentManager.voter_ids().size(), time_text, mine,
			]
		_:
			if GovernmentManager.last_resolution_reason != "":
				return GovernmentManager.last_resolution_reason
			return ""
