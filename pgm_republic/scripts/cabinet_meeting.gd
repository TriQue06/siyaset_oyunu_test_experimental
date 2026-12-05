class_name CabinetMeeting
extends Control
## KABİNE TOPLANTISI EKRANI: BAKAN DOSYALARI (0.0.373, akış 0.0.379). Durum
## CardManager.cabinet'te; GameScreen her değişimde sync() çağırır.
##   draft  : hükümet partileri bakanlıklarının dosyalarını görür; ortaklar
##            GÖNDER / MASADA BIRAK, başbakan (başkan) kendi dosyalarını ÇIKAR.
##   decide : başbakan gelen dosyaları ONAYLA / REDDET; ortaklar bekler.
##   reveal : kararlar mühürlü kalır, tıklayınca (tek insanlı oyunda) kapanır.
##   ""     : ekran kapanır.
## Muhalefet masayı görmez: bekleme ekranında son onaylanan dosyaları görür.

## Konsept A: dosyalar düz açık mavi kart, sekmeler yumuşak altın; mühürler
## yeşil / kırmızı. Gölge, kâğıt dokusu, kahverengi yok.
const MANILA := Color("FFE7A6")
const MANILA_LIP := Color("FFC53D")
const MANILA_TEXT := Color("5A3D00")
const PAPER := Color("F1F7FF")
const PAPER_INK := Color("1D2B4F")
const PAPER_MUTED := Color("6F7FA3")
const STAMP_GREEN := Color("21B36B")
const STAMP_RED := Color("FF5D5D")

var _round := -1
var _deadline_ms := 0
var _timer_label: Label
var _body: Control
var _closing := false
## Dosya -> son görülen karar (yeni mühür animasyonu için).
var _seen: Dictionary = {}
var _stage := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 120
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.06, 0.04, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.position = Vector2.ZERO
	dim.size = get_viewport_rect().size
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	sync()

func _process(_delta: float) -> void:
	if _timer_label != null and is_instance_valid(_timer_label):
		var left := maxi(0, int(ceil(float(_deadline_ms - Time.get_ticks_msec()) / 1000.0)))
		_timer_label.text = "%d:%02d" % [left / 60, left % 60]

## CardManager.cabinet'e göre görünümü kurar ya da kapatır.
func sync() -> void:
	if _closing:
		return
	var stage := CardManager.cabinet_stage()
	if stage == "":
		close()
		return
	var round_now := int(CardManager.cabinet.get("round", 0))
	if round_now != _round:
		_round = round_now
		_seen = {}
	_deadline_ms = Time.get_ticks_msec() + int(CardManager.cabinet_seconds_left() * 1000.0)
	if stage == "reveal" and _stage != "reveal":
		AudioManager.play("paper_slap")
	_stage = stage
	_build()

func close() -> void:
	if _closing:
		return
	_closing = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)

# ==============================================================================
# MASA
# ==============================================================================

func _member(me: int) -> bool:
	return CardManager.cabinet_parties().has(me)

## Ekranda gösterilen dosyalar (dizin): hazırlıkta kendi dosyaların ve
## gönderilenler, sonra yalnız gönderilenler.
func _visible_files(me: int) -> Array:
	var out: Array = []
	var files := CardManager.cabinet_files()
	for i in files.size():
		var file: Dictionary = files[i]
		var step := String(file.get("step", ""))
		if step == "sent" or (_stage == "draft" and int(file["party"]) == me):
			out.append(i)
	return out

func _build() -> void:
	if _body != null and is_instance_valid(_body):
		_body.queue_free()
	_timer_label = null
	var me := CardManager.party_of(multiplayer.get_unique_id())
	var member := _member(me)
	var files := CardManager.cabinet_files()
	var shown := _visible_files(me) if member else []
	var view := get_viewport_rect().size
	var board := PanelContainer.new()
	UiSkin.apply_style(board, "panel", UiSkin.board())
	board.size = Vector2(minf(1200.0, view.x - 40.0), minf(600.0, view.y - 40.0))
	board.position = (view - board.size) * 0.5
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(board)
	_body = board
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	board.add_child(box)

	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 12)
	title.add_child(UiIcons.rect("people", 28.0, UiTheme.INK))
	title.add_child(UiTheme.mono_label(L.t("KABİNE TOPLANTISI"), 26, UiTheme.INK, true))
	var sub := UiTheme.mono_label(_stage_text(), 13, UiTheme.TEXT_MUTED, true)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.add_child(sub)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(gap)
	for pid in CardManager.cabinet_parties():
		title.add_child(_party_chip(int(pid), int(pid) == CardManager.cabinet_head()))
	if _stage in ["draft", "decide"]:
		title.add_child(_timer_chip())
	box.add_child(title)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.custom_minimum_size.x = 350
	body.add_child(left)
	var table := CabinetTable.new()
	table.custom_minimum_size = Vector2(350, 280)
	table.me = me
	if member:
		for i in shown:
			table.active.append(String(files[i]["ministry"]))
	left.add_child(table)
	left.add_child(_treasury_box(files))
	var role := UiTheme.body_label(_role_text(me), 13, UiTheme.TEXT_MUTED)
	role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	role.custom_minimum_size = Vector2(350, 0)
	left.add_child(role)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	if member:
		right.add_child(_file_grid(shown, files, me))
	else:
		right.add_child(_opposition_view())

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	var note := UiTheme.body_label(_foot_text(me), 13, UiTheme.TEXT_MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(note)
	right.add_child(foot)

func _stage_text() -> String:
	match _stage:
		"draft":
			return L.t("%d. TUR · DOSYA HAZIRLIĞI") % CardManager.round_number
		"decide":
			return L.t("%d. TUR · KARAR") % CardManager.round_number
	return L.t("%d. TUR · SONUÇ") % CardManager.round_number

## Dosya kartları: üç sütun; sığmazsa kaydırılır.
func _file_grid(shown: Array, files: Array, me: int) -> Control:
	if shown.is_empty():
		var empty := UiTheme.body_label(L.t("Masada gösterilecek dosya yok."), 15, UiTheme.TEXT_MUTED)
		empty.size_flags_vertical = Control.SIZE_EXPAND_FILL
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		return empty
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid := GridContainer.new()
	grid.columns = clampi(shown.size(), 1, 3)
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	var tall := shown.size() <= 3
	for i in shown:
		var card := _file_card(int(i), files[i], me)
		card.custom_minimum_size.y = 400 if tall else 330
		grid.add_child(card)
	return scroll

func _role_text(me: int) -> String:
	var head := CardManager.cabinet_head()
	var head_name := head_title()
	if not _member(me):
		return L.t("Muhalefettesin: kabine kapalı kapılar ardında toplanıyor. Bakanların dosyaları ve kararlar açıklanınca onaylananları görürsün.")
	var share := L.t("Onay da ret de dosyayı gönderen partiye en çok, %s makamına orta düzeyde, koalisyonun geneline az etki eder.") % head_name
	if me == head:
		if CardManager.cabinet_parties().size() > 1:
			return L.t("Önce kendi bakanlıklarının dosyalarını çıkar (bedel hazineden düşer), sonra ortakların gönderdiği dosyaları onayla ya da reddet.") + " " + share
		return L.t("Bakanlıklarının dosyalarından hangilerini çıkaracağını seç; bedel devlet hazinesinden düşer.")
	return L.t("Bakanlıklarının dosyalarından hangilerini göndereceğini seç. Gönderdiğin dosyaya %s karar verir; masada bıraktığın dosyanın etkisi yoktur.") % head_name + " " + share

func _foot_text(me: int) -> String:
	if _stage == "reveal":
		return L.t("Toplantı bitti. Kararların etkisi seçmene yansıdı. Devam etmek için tıkla.")
	if not _member(me):
		return L.t("Kabine toplantısı sürüyor; tur bitince devam eder.")
	var files := CardManager.cabinet_files()
	if _stage == "draft":
		for file in files:
			if String(file.get("step", "")) == "draft" and int(file["party"]) == me:
				if me == CardManager.cabinet_head():
					return L.t("Dosyalarını çıkar ya da masada bırak. Süre dolunca kalanlar masada kalır.")
				return L.t("Dosyalarını gönder ya da masada bırak. Süre dolunca kalanlar masada kalır.")
		return L.t("Diğer bakanların dosyaları bekleniyor.")
	if me == CardManager.cabinet_head():
		return L.t("Gelen dosyaları onayla ya da reddet. Süre dolunca karar verilmemiş dosyalar reddedilir.")
	return L.t("%s gelen dosyalara karar veriyor.") % head_title()

func _treasury_box(files: Array) -> PanelContainer:
	var panel := PanelContainer.new()
	UiSkin.apply_style(panel, "panel", UiSkin.groove())
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()
	top.add_child(UiTheme.mono_label(L.t("DEVLET HAZİNESİ"), 12, UiTheme.TEXT_MUTED, true))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	top.add_child(UiTheme.mono_label(GameRules.money(CardManager.state_treasury()), 22, UiTheme.TEXT, true))
	col.add_child(top)
	var bar := TreasuryBar.new()
	bar.custom_minimum_size = Vector2(0, 16)
	bar.left = CardManager.state_treasury()
	for file in files:
		if String(file.get("decision", "")) == "approve":
			bar.spent += CabinetFiles.cost_of(String(file["ministry"]), int(file["file"]))
	col.add_child(bar)
	panel.add_child(col)
	return panel

# ==============================================================================
# MUHALEFET: BEKLEME
# ==============================================================================

func _opposition_view() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var wait := PanelContainer.new()
	UiSkin.apply_style(wait, "panel", UiSkin.groove())
	var wbox := VBoxContainer.new()
	wbox.add_theme_constant_override("separation", 4)
	var heading := L.t("KABİNE TOPLANTIDA") if _stage != "reveal" else L.t("KABİNE KARARLARINI AÇIKLADI")
	wbox.add_child(UiTheme.mono_label(heading, 20, UiTheme.TEXT, true))
	var line := L.t("Hükümet bakanları dosyalarını görüşüyor; kapı kapalı.") if _stage != "reveal" \
		else L.t("Bu toplantıda onaylanan dosyalar aşağıda.")
	wbox.add_child(UiTheme.body_label(line, 13, UiTheme.TEXT_MUTED))
	wait.add_child(wbox)
	col.add_child(wait)
	var last: Dictionary = CardManager.last_cabinet
	var approved: Array = CardManager.last_cabinet_approved()
	var label := L.t("SON ONAYLANAN DOSYALAR")
	if not last.is_empty():
		label += " · " + L.t("%d. TUR") % int(last.get("round", 0))
	col.add_child(UiTheme.mono_label(label, 13, UiTheme.TEXT_MUTED, true))
	if approved.is_empty():
		var none := UiTheme.body_label(L.t("Henüz onaylanan dosya yok."), 14, UiTheme.TEXT_MUTED)
		col.add_child(none)
		return col
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for file in approved:
		list.add_child(_approved_row(file))
	col.add_child(scroll)
	return col

## Onaylanan dosya satırı: gönderen pul, bakanlık, başlık, grup etkileri, bedel.
func _approved_row(file: Dictionary) -> PanelContainer:
	var ministry := String(file["ministry"])
	var data := CabinetFiles.file_data(ministry, int(file["file"]))
	var panel := PanelContainer.new()
	var paper := StyleBoxFlat.new()
	paper.bg_color = PAPER
	paper.set_corner_radius_all(14)
	paper.anti_aliasing = true
	paper.content_margin_left = 14
	paper.content_margin_right = 14
	paper.content_margin_top = 8
	paper.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", paper)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)
	row.add_child(_pawn(int(file["party"]), 26))
	var mid := VBoxContainer.new()
	mid.add_theme_constant_override("separation", 3)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(UiTheme.mono_label("%s · %s" % [GovernmentPresets.post_title(ministry).to_upper(), _party_name(int(file["party"]))], 10, PAPER_MUTED, true))
	var head := UiTheme.mono_label(L.t(String(data.get("title", ""))), 16, PAPER_INK, true)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(head)
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 5)
	tags.add_theme_constant_override("v_separation", 5)
	var fx: Dictionary = data.get("fx", {})
	for group in fx.keys():
		tags.add_child(_effect_tag(String(group), int(fx[group])))
	mid.add_child(tags)
	row.add_child(mid)
	var cost := UiTheme.mono_label(GameRules.money(float(data.get("cost", 0))), 16, PAPER_INK, true)
	cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(cost)
	return panel

# ==============================================================================
# DOSYA
# ==============================================================================

func _file_card(index: int, file: Dictionary, me: int) -> Control:
	var ministry := String(file["ministry"])
	var data := CabinetFiles.file_data(ministry, int(file["file"]))
	var owner := int(file["party"])
	var decision := String(file.get("decision", ""))
	var folder := PanelContainer.new()
	folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	folder.custom_minimum_size.x = 1
	var style := BoardBox.new()
	style.fill = MANILA
	style.set_radius(16)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 10
	style.content_margin_bottom = 14
	folder.add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	folder.add_child(col)
	var tab := HBoxContainer.new()
	tab.add_theme_constant_override("separation", 6)
	tab.add_child(_pawn(owner, 16))
	tab.add_child(UiTheme.mono_label(CabinetTable.short_name(ministry).to_upper(), 12, MANILA_TEXT, true))
	col.add_child(tab)

	var sheet := PanelContainer.new()
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var paper := StyleBoxFlat.new()
	paper.bg_color = Color.WHITE
	paper.set_corner_radius_all(12)
	paper.anti_aliasing = true
	paper.content_margin_left = 12
	paper.content_margin_right = 12
	paper.content_margin_top = 10
	paper.content_margin_bottom = 10
	sheet.add_theme_stylebox_override("panel", paper)
	col.add_child(sheet)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 7)
	sheet.add_child(inner)
	inner.add_child(UiTheme.mono_label(GovernmentPresets.post_title(ministry).to_upper(), 10, PAPER_MUTED, true))
	var head := UiTheme.mono_label(L.t(String(data.get("title", ""))), 18, PAPER_INK, true)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(head)
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 5)
	who.add_child(_pawn(owner, 14))
	var who_label := UiTheme.body_label(L.t("%s bakanı sunuyor") % _party_name(owner), 12, PAPER_MUTED)
	who_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	who_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(who_label)
	inner.add_child(who)
	var desc := UiTheme.body_label(L.t(String(data.get("text", ""))), 12, PAPER_MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(desc)
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 5)
	tags.add_theme_constant_override("v_separation", 5)
	var fx: Dictionary = data.get("fx", {})
	for group in fx.keys():
		tags.add_child(_effect_tag(String(group), int(fx[group])))
	inner.add_child(tags)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.add_child(spacer)
	var cost := HBoxContainer.new()
	cost.add_theme_constant_override("separation", 6)
	cost.add_child(UiTheme.mono_label(GameRules.money(float(data.get("cost", 0))), 18, PAPER_INK, true))
	var from := UiTheme.body_label(L.t("hazineden"), 12, PAPER_MUTED)
	from.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cost.add_child(from)
	inner.add_child(cost)

	col.add_child(_actions(index, file, owner, me))

	if decision != "":
		var overlay := StampOverlay.new()
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.text = _stamp_text(decision, owner)
		overlay.color = STAMP_GREEN if decision == "approve" else STAMP_RED
		overlay.tilt = -0.17 if decision == "approve" else 0.14
		folder.add_child(overlay)
		if String(_seen.get(index, "")) != decision:
			_seen[index] = decision
			overlay.stamp()
			AudioManager.play("vote_yes" if decision == "approve" else "vote_no")
	return folder

func _stamp_text(decision: String, owner: int) -> String:
	match decision:
		"approve":
			return L.t("ÇIKARILDI") if owner == CardManager.cabinet_head() else L.t("ONAYLANDI")
		"timeout":
			return L.t("SÜRE DOLDU")
	return L.t("REDDEDİLDİ")

func _actions(index: int, file: Dictionary, owner: int, me: int) -> Control:
	var peer := multiplayer.get_unique_id()
	var step := String(file.get("step", ""))
	var decision := String(file.get("decision", ""))
	var head := CardManager.cabinet_head()
	if CardManager.can_draft_cabinet_file(peer, index):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var send := _button(L.t("ÇIKAR") if owner == head else L.t("GÖNDER"), Color("4C8DFF"))
		send.disabled = not CardManager.can_send_cabinet_file(peer, index)
		if send.disabled:
			send.tooltip_text = L.t("Devlet hazinesi bu dosyaya yetmiyor.")
		elif owner != head:
			send.tooltip_text = L.t("Dosya %s önüne gider; onay ya da ret kararını o verir.") % head_title()
		send.pressed.connect(func(): CardManager.draft_cabinet_file(index, true))
		row.add_child(send)
		var keep := _button(L.t("MASADA BIRAK"), UiTheme.SLOT)
		keep.pressed.connect(func(): CardManager.draft_cabinet_file(index, false))
		row.add_child(keep)
		return row
	if CardManager.can_judge_cabinet_file(peer, index):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var ok := _button(L.t("ONAYLA"), UiTheme.GREEN)
		ok.disabled = not CardManager.can_approve_cabinet_file(peer, index)
		if ok.disabled:
			ok.tooltip_text = L.t("Devlet hazinesi bu dosyaya yetmiyor.")
		ok.pressed.connect(func(): CardManager.judge_cabinet_file(index, true))
		row.add_child(ok)
		var no := _button(L.t("REDDET"), UiTheme.RED)
		no.pressed.connect(func(): CardManager.judge_cabinet_file(index, false))
		row.add_child(no)
		return row
	var text := ""
	if step == "draft":
		text = L.t("%s hazırlıyor") % _party_name(owner) if owner != me else L.t("Karar bekleniyor")
	elif step == "kept":
		text = L.t("Masada kaldı")
	else:
		match decision:
			"":
				text = L.t("%s önünde") % head_title() if _stage == "decide" else L.t("Gönderildi")
			"approve":
				text = L.t("%s çıkardı") % _party_name(owner) if owner == head else L.t("%s onayladı") % _party_name(head)
			"timeout":
				text = L.t("Karar verilmedi")
			_:
				text = L.t("%s reddetti") % _party_name(head)
	var label := UiTheme.mono_label(text, 12, MANILA_TEXT, true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size.y = 40
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label

func _button(text: String, color: Color) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 40)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiSkin.skin_color_button(button, color)
	button.pressed.connect(func(): AudioManager.play("click"))
	return button

## Grup etkisi etiketi: simge + ad + basamak kadar "+" / "−".
func _effect_tag(group: String, level: int) -> PanelContainer:
	var chip := PanelContainer.new()
	UiSkin.apply_style(chip, "panel", UiSkin.flat(Color("E3F7EC") if level > 0 else Color("FFE6E6"), 8))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var icon := VoterGroupIcon.make(group, 18)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var sign := ("+" if level > 0 else "−").repeat(absi(level))
	row.add_child(UiTheme.mono_label("%s %s" % [VoterGroups.title(group), sign], 12, STAMP_GREEN if level > 0 else STAMP_RED, true))
	chip.add_child(row)
	return chip

# ==============================================================================
# ORTAK PARÇALAR
# ==============================================================================

func _timer_chip() -> Control:
	var chip := PanelContainer.new()
	UiSkin.apply_style(chip, "panel", UiSkin.flat(UiTheme.INK, 10))
	_timer_label = UiTheme.mono_label("0:00", 17, Color.WHITE, true)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.custom_minimum_size = Vector2(62, 0)
	chip.add_child(_timer_label)
	_process(0.0)
	return chip

## Hükümetin başı: başkanlık sisteminde Başkan, yoksa Başbakan.
static func head_title() -> String:
	return L.t("Başkan") if CardManager.president != -1 else L.t("Başbakan")

func _party_name(pid: int) -> String:
	return String(PartyManager.data_of(pid).get("name", "?"))

func _pawn(pid: int, px: int) -> Control:
	var badge := PartyBadge.build(PartyManager.data_of(pid), Vector2(px, px), px)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Satır yüksekliğine gerilmesin: pul hep yuvarlak kalır.
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return badge

## Parti çipi: pul + ad; toplantıyı yöneten partide makam adı.
func _party_chip(pid: int, head: bool) -> PanelContainer:
	var chip := PanelContainer.new()
	UiSkin.apply_style(chip, "panel", UiSkin.flat(Color("FFE7A6") if head else UiTheme.ROW, 99))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(_pawn(pid, 22))
	row.add_child(UiTheme.mono_label(_party_name(pid), 13, UiTheme.TEXT, true))
	if head:
		row.add_child(UiTheme.body_label(head_title(), 12, UiTheme.TEXT_MUTED))
	if _stage == "draft":
		var ready := true
		for file in CardManager.cabinet_files():
			if int(file["party"]) == pid and String(file.get("step", "")) == "draft":
				ready = false
		row.add_child(UiTheme.mono_label(L.t("HAZIR") if ready else L.t("HAZIRLIYOR"), 11, UiTheme.GREEN if ready else UiTheme.TEXT_MUTED, true))
	chip.add_child(row)
	return chip

# ==============================================================================
# GİRDİ
# ==============================================================================

func _gui_input(event: InputEvent) -> void:
	if _stage == "reveal" and event is InputEventMouseButton and event.pressed:
		CardManager.skip_cabinet_reveal()

func _unhandled_input(event: InputEvent) -> void:
	if _stage == "reveal" and event is InputEventKey and event.pressed and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		CardManager.skip_cabinet_reveal()

# ==============================================================================
# ÇİZİM PARÇALARI
# ==============================================================================

## Hazine çubuğu: kalan altın, bu toplantıda imzalananlar taralı.
class TreasuryBar extends Control:
	var left := 0.0
	var spent := 0.0
	func _draw() -> void:
		# Konsept A: yuvarlak iz, altın dolgu; imzalananlar açık altın.
		var rect := Rect2(Vector2.ZERO, size)
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(int(size.y * 0.5))
		box.anti_aliasing = true
		box.bg_color = Color("E2EBF8")
		draw_style_box(box, rect)
		var total := maxf(1.0, left + spent)
		var wl := size.x * left / total
		var ws := size.x * spent / total
		if wl + ws > 1.0:
			box.bg_color = Color("FFE7A6")
			draw_style_box(box, Rect2(0, 0, maxf(size.y, wl + ws), size.y))
		if wl > 1.0:
			box.bg_color = UiTheme.GOLD
			draw_style_box(box, Rect2(0, 0, maxf(size.y, wl), size.y))

## Mühür: dosyanın üstüne eğik basılan çerçeveli yazı.
class StampOverlay extends Control:
	var text := ""
	var color := Color.RED
	var tilt := -0.17
	var scale_now := 1.0
	var alpha := 1.0
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func stamp() -> void:
		scale_now = 1.9
		alpha = 0.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(self, "scale_now", 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(self, "alpha", 1.0, 0.12)
	func _process(_delta: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var font := UiTheme.mono(true)
		var fsize := 26
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var box := Vector2(tw + 28.0, 46.0)
		draw_set_transform(size * Vector2(0.5, 0.6), tilt, Vector2(scale_now, scale_now))
		var r := Rect2(-box * 0.5, box)
		var pill := StyleBoxFlat.new()
		pill.bg_color = Color(color, alpha)
		pill.set_corner_radius_all(14)
		pill.anti_aliasing = true
		draw_style_box(pill, r)
		draw_string(font, Vector2(-tw * 0.5, 9.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(1, 1, 1, alpha))
		draw_set_transform(Vector2.ZERO)

## Masa: yukarıdan oval ahşap kabine masası, koltuklar parti renginde; dosya
## getiren bakanlıkların koltuğu altın halkalı, önünde dosya.
class CabinetTable extends Control:
	var me := -1
	var active: Array = []
	func _draw() -> void:
		var c := size * 0.5 + Vector2(0, -4)
		var rx := size.x * 0.31
		var ry := size.y * 0.27
		_ellipse(c, rx, ry, Color("E2EBF8"))
		_ellipse(c, rx * 0.8, ry * 0.72, Color("F1F7FF"))
		var font := UiTheme.mono(true)
		var text := L.t("KABİNE")
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(font, c + Vector2(-tw * 0.5, 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("C9D3E6"))
		var posts := GovernmentPresets.post_ids()
		var n := posts.size()
		for i in n:
			var post_id := String(posts[i])
			var pid := int(GovernmentManager.government.get(post_id, -1))
			var ang := PI + TAU * float(i) / float(n)
			var dir := Vector2(cos(ang), sin(ang))
			var seat := c + Vector2(dir.x * (rx + 30.0), dir.y * (ry + 30.0))
			var big := i < 2
			var r := 16.0 if big else 12.0
			var col: Color = PartyManager.data_of(pid).get("bg_color", UiTheme.PANEL_LIGHT) if pid != -1 else UiTheme.PANEL_LIGHT
			var on := active.has(post_id)
			if on:
				draw_arc(seat, r + 8.0, 0, TAU, 32, UiTheme.GOLD, 3.0, true)
			draw_circle(seat, r + 3.0, UiTheme.INK if pid == me else Color.WHITE, true, -1.0, true)
			draw_circle(seat, r, col, true, -1.0, true)
			var label := short_name(post_id)
			var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var ly := seat.y + r + 14.0 if dir.y >= -0.2 else seat.y - r - 6.0
			draw_string(font, Vector2(seat.x - lw * 0.5, ly), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiTheme.TEXT if on else UiTheme.TEXT_MUTED)
			if on:
				var front := c + Vector2(dir.x * rx * 0.74, dir.y * ry * 0.66)
				draw_set_transform(front, dir.angle() * 0.25, Vector2.ONE)
				draw_rect(Rect2(Vector2(-13, -9), Vector2(26, 18)), MANILA_LIP)
				draw_set_transform(Vector2.ZERO)
	func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
		var pts := PackedVector2Array()
		for i in 48:
			var a := TAU * float(i) / 48.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, color)
	static func short_name(post_id: String) -> String:
		match post_id:
			GovernmentPresets.POST_PM:
				return CabinetMeeting.head_title()
			GovernmentPresets.POST_DEPUTY_PM:
				return L.t("Yardımcı")
		var short := {"ministry_interior": L.t("İçişleri"), "ministry_foreign": L.t("Dışişleri"), "ministry_finance": L.t("Maliye"),
			"ministry_justice": L.t("Adalet"), "ministry_education": L.t("Eğitim"), "ministry_health": L.t("Sağlık"),
			"ministry_defense": L.t("Savunma"), "ministry_agriculture": L.t("Tarım"), "ministry_labor": L.t("Çalışma")}
		return String(short[post_id]) if short.has(post_id) else GovernmentPresets.post_title(post_id)
