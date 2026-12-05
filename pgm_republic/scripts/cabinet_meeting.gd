class_name CabinetMeeting
extends Control
## KABİNE TOPLANTISI EKRANI: BAKAN DOSYALARI (0.0.373; konseptler/
## kabine_bakan_dosyalari.html). Durum CardManager.cabinet'te; GameScreen her
## değişimde sync() çağırır. Herkes aynı masayı görür:
##   open   : sıradaki üç bakanlığın dosyaları masada. Bakanlığı tutan partinin
##            genel başkanı İMZALA / REDDET der; başbakan (başkan) koalisyonda
##            ortağın imzaladığı bir dosyayı VETO edebilir.
##   reveal : kararlar mühürlü kalır, tıklayınca (tek insanlı oyunda) kapanır.
##   ""     : ekran kapanır.

const MANILA := Color("E9D3A2")
const MANILA_LIP := Color("B99860")
const MANILA_TEXT := Color("6D5427")
const PAPER := Color("FBF6EA")
const PAPER_INK := Color("1C1A2E")
const PAPER_MUTED := Color("6F6556")
const STAMP_GREEN := Color("2A7D47")
const STAMP_RED := Color("C8453A")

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

func _build() -> void:
	if _body != null and is_instance_valid(_body):
		_body.queue_free()
	_timer_label = null
	var me := CardManager.party_of(multiplayer.get_unique_id())
	var files := CardManager.cabinet_files()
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
	title.add_child(UiTheme.mono_label(L.t("KABİNE TOPLANTISI"), 28, UiTheme.TEAL_DEEP, true))
	var sub := UiTheme.mono_label(L.t("%d. TUR · %d DOSYA") % [CardManager.round_number, files.size()], 13, UiTheme.TEXT_MUTED, true)
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.add_child(sub)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(gap)
	for pid in CardManager.cabinet_parties():
		title.add_child(_party_chip(int(pid), int(pid) == CardManager.cabinet_head()))
	if _stage == "open":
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
	for file in files:
		table.active.append(String(file["ministry"]))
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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(row)
	for i in files.size():
		row.add_child(_file_card(i, files[i], me))

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	var note := UiTheme.body_label(_foot_text(me), 13, UiTheme.TEXT_MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(note)
	if _stage == "open" and me == CardManager.cabinet_head() and multiplayer.get_unique_id() == me and CardManager.cabinet_veto_pending():
		var finish := Button.new()
		finish.text = L.t("VETO ETMEDEN BİTİR")
		finish.focus_mode = Control.FOCUS_NONE
		finish.custom_minimum_size = Vector2(210, 40)
		UiSkin.skin_color_button(finish, UiTheme.GOLD)
		finish.pressed.connect(func():
			AudioManager.play("click")
			CardManager.finish_cabinet())
		foot.add_child(finish)
	right.add_child(foot)

func _role_text(me: int) -> String:
	var head := CardManager.cabinet_head()
	var head_name := head_title()
	if not CardManager.cabinet_parties().has(me):
		return L.t("Hükümet bakanlarının dosyalarını izliyorsun. Onaylanan projeler hükümet partilerine, reddedilenler kayıp olarak yine onlara yazılır.")
	var text := L.t("Bakanlıklarının dosyalarını sen imzalarsın. Bedel devlet hazinesinden çıkar; reddedersen dosyanın kazandıracağı grupların yarısını kaybedersin.")
	if me == head and CardManager.cabinet_parties().size() > 1:
		text += " " + L.t("%s olarak ortağın imzaladığı bir dosyayı veto edebilirsin (toplantı başına bir kez). Veto hükümet onayını düşürür; dosyanın kaybını sen üstlenirsin.") % head_name
	elif me != head:
		text += " " + L.t("%s imzaladığın bir dosyayı veto edebilir.") % head_name
	return text

func _foot_text(me: int) -> String:
	if _stage == "reveal":
		return L.t("Toplantı bitti. Onaylanan projelerin etkisi seçmene yansıdı. Devam etmek için tıkla.")
	if me == CardManager.cabinet_head() and CardManager.cabinet_veto_pending():
		return L.t("Ortağın imzaladığı dosyalardan birini veto edebilir ya da toplantıyı bitirebilirsin.")
	for file in CardManager.cabinet_files():
		if String(file.get("decision", "")) == "" and int(file["party"]) == me:
			return L.t("Dosyalarını imzala ya da reddet. Süre dolunca karar verilmemiş dosyalar reddedilir.")
	return L.t("Diğer bakanların kararı bekleniyor.")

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
		if String(file.get("decision", "")) == "sign":
			bar.spent += CabinetFiles.cost_of(String(file["ministry"]), int(file["file"]))
	col.add_child(bar)
	panel.add_child(col)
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
	style.set_radius(12)
	style.radius_tl = 4
	style.lips = [[5.0, MANILA_LIP]]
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
	paper.bg_color = PAPER
	paper.set_corner_radius_all(8)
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
	var head := UiTheme.mono_label(L.t(String(data.get("title", ""))), 19, PAPER_INK, true)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(head)
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 5)
	who.add_child(_pawn(owner, 14))
	who.add_child(UiTheme.body_label(L.t("%s bakanı sunuyor") % _party_name(owner), 12, PAPER_MUTED))
	inner.add_child(who)
	var desc := UiTheme.body_label(L.t(String(data.get("text", ""))), 12, Color("4A4438"))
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
		overlay.text = _stamp_text(decision)
		overlay.color = STAMP_GREEN if decision == "sign" else STAMP_RED
		overlay.tilt = -0.17 if decision == "sign" else 0.14
		folder.add_child(overlay)
		if String(_seen.get(index, "")) != decision:
			_seen[index] = decision
			overlay.stamp()
			AudioManager.play("vote_yes" if decision == "sign" else "vote_no")
	return folder

func _stamp_text(decision: String) -> String:
	match decision:
		"sign":
			return L.t("ONAYLANDI")
		"veto":
			return L.t("VETO")
		"timeout":
			return L.t("SÜRE DOLDU")
	return L.t("REDDEDİLDİ")

func _actions(index: int, file: Dictionary, owner: int, me: int) -> Control:
	var peer := multiplayer.get_unique_id()
	var decision := String(file.get("decision", ""))
	if _stage == "open" and CardManager.can_decide_cabinet_file(peer, index):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var sign := _button(L.t("İMZALA"), UiTheme.TEAL)
		sign.disabled = not CardManager.can_sign_cabinet_file(peer, index)
		if sign.disabled:
			sign.tooltip_text = L.t("Devlet hazinesi bu dosyaya yetmiyor.")
		sign.pressed.connect(func(): CardManager.decide_cabinet_file(index, true))
		row.add_child(sign)
		var reject := _button(L.t("REDDET"), UiTheme.SLOT)
		reject.pressed.connect(func(): CardManager.decide_cabinet_file(index, false))
		row.add_child(reject)
		return row
	if _stage == "open" and CardManager.can_veto_cabinet_file(peer, index):
		var veto := _button(L.t("VETO ET"), UiTheme.CRISIS)
		veto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		veto.tooltip_text = L.t("Dosya reddedilir, bedeli hazineye döner. Kaybı sen üstlenirsin; hükümet onayı düşer.")
		veto.pressed.connect(func(): CardManager.veto_cabinet_file(index))
		return veto
	var text := ""
	match decision:
		"":
			text = L.t("%s karar veriyor") % _party_name(owner) if owner != me else L.t("Karar bekleniyor")
		"sign":
			text = L.t("%s imzaladı") % _party_name(int(file.get("by", owner)))
		"veto":
			text = L.t("%s veto etti") % _party_name(int(file.get("by", owner)))
		"timeout":
			text = L.t("Karar verilmedi")
		_:
			text = L.t("%s reddetti") % _party_name(int(file.get("by", owner)))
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
	UiSkin.apply_style(chip, "panel", UiSkin.flat(Color.WHITE, 12))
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
	_timer_label = UiTheme.mono_label("0:00", 17, UiTheme.WOOD_TEXT, true)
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
	UiSkin.apply_style(chip, "panel", UiSkin.flat(Color("F3E3B5") if head else UiTheme.SLOT, 18))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.add_child(_pawn(pid, 22))
	row.add_child(UiTheme.mono_label(_party_name(pid), 13, UiTheme.TEXT, true))
	if head:
		row.add_child(UiTheme.body_label(head_title(), 12, UiTheme.TEXT_MUTED))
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
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, Color("D6C9A8"))
		var total := maxf(1.0, left + spent)
		var wl := size.x * left / total
		draw_rect(Rect2(0, 0, wl, size.y), UiTheme.GOLD)
		var x := wl
		var stripe := 0
		while x < wl + size.x * spent / total:
			draw_rect(Rect2(x, 0, minf(5.0, wl + size.x * spent / total - x), size.y), Color("B8862A") if stripe % 2 == 0 else Color("C99A3C"))
			x += 5.0
			stripe += 1
		draw_rect(rect, Color(0, 0, 0, 0.18), false, 1.0)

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
		draw_rect(r, Color(PAPER, 0.88 * alpha))
		draw_rect(r, Color(color, alpha), false, 4.0)
		draw_string(font, Vector2(-tw * 0.5, 9.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(color, alpha))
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
		_ellipse(c + Vector2(0, 6), rx, ry, UiTheme.WOOD_SHADOW)
		_ellipse(c, rx, ry, UiTheme.WOOD)
		_ellipse(c, rx * 0.8, ry * 0.72, UiTheme.WOOD_LIGHT.darkened(0.05))
		var font := UiTheme.mono(true)
		var text := L.t("KABİNE")
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		draw_string(font, c + Vector2(-tw * 0.5, 7), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 0.93, 0.8, 0.75))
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
			draw_circle(seat + Vector2(0, 2), r + 3.0, Color(0, 0, 0, 0.3))
			draw_circle(seat, r + 3.0, UiTheme.GOLD if pid == me else UiTheme.PANEL)
			draw_circle(seat, r, col)
			draw_circle(seat + Vector2(-r * 0.3, -r * 0.35), r * 0.3, Color(1, 1, 1, 0.35))
			var label := short_name(post_id)
			var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var ly := seat.y + r + 14.0 if dir.y >= -0.2 else seat.y - r - 6.0
			draw_string(font, Vector2(seat.x - lw * 0.5, ly), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiTheme.TEXT if on else UiTheme.TEXT_MUTED)
			if on:
				var front := c + Vector2(dir.x * rx * 0.74, dir.y * ry * 0.66)
				draw_set_transform(front, dir.angle() * 0.25, Vector2.ONE)
				draw_rect(Rect2(Vector2(-13, -9), Vector2(26, 18)), MANILA)
				draw_rect(Rect2(Vector2(-13, -9), Vector2(26, 18)), MANILA_LIP, false, 1.5)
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
