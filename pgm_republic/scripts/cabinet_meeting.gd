class_name CabinetMeeting
extends Control
## KABİNE TOPLANTISI EKRANI (0.0.360; konseptler/kabine_toplantisi_konseptleri.html
## D1 + A1 + T1). Durum CardManager.cabinet'te; GameScreen her değişimde sync()
## çağırır.
##   open   : hükümet partisinin genel başkanı masada puanlarını dağıtır (gizli);
##            diğerleri "kabine toplanıyor" kartını görür.
##   reveal : dört eksen sırayla açılır (jetonlar uçar, ibre oturur, mühür),
##            sonra tutanak düşer. Ortaklar kimin ne verdiğini, muhalefet yalnız
##            toplamları görür.
##   ""     : ekran kapanır.

const FELT := Color("173F2E")
const PAPER := Color("FBF6EA")
const PAPER_INK := Color("1C1A2E")
const LINE := Color(0.31, 0.24, 0.12, 0.25)
const TOKEN_LIP := Color(0, 0, 0, 0.32)

var _mode := ""            # "open" / "wait" / "reveal"
var _round := -1
var _deadline_ms := 0
var _timer_label: Label
var _body: Control
var _closing := false

# --- dağıtım ---
var _picks: Dictionary = {}       # grup -> puan
var _budget := 0
var _counts: Dictionary = {}      # grup -> Label
var _meters: Dictionary = {}      # eksen -> Meter
var _pool: TokenStrip
var _pool_label: Label
var _ready_button: Button
var _status_chips: Control

# --- açılış ---
var _reveal_rows: Array = []
var _party_chips: Dictionary = {}  # parti -> Control (jetonların kalktığı yer)
var _paper: Control
var _animating := false
var _skip := false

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
	_deadline_ms = Time.get_ticks_msec() + int(CardManager.cabinet_seconds_left() * 1000.0)
	var round_now := int(CardManager.cabinet.get("round", 0))
	if stage == "open":
		var me := multiplayer.get_unique_id()
		var mode := "open" if CardManager.can_submit_cabinet(me) else "wait"
		if mode != _mode or round_now != _round:
			_round = round_now
			_mode = mode
			if mode == "open":
				_build_open()
			else:
				_build_wait()
		elif _status_chips != null:
			_refresh_status()
	elif _mode != "reveal":
		_round = round_now
		_mode = "reveal"
		_build_reveal()

func close() -> void:
	if _closing:
		return
	_closing = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(queue_free)

func _clear_body() -> void:
	if _body != null and is_instance_valid(_body):
		_body.queue_free()
	_body = null
	_timer_label = null
	_status_chips = null
	_counts = {}
	_meters = {}
	_reveal_rows = []
	_party_chips = {}
	_paper = null

# ==============================================================================
# ORTAK PARÇALAR
# ==============================================================================

func _board(width: float, height: float) -> PanelContainer:
	var view := get_viewport_rect().size
	var board := PanelContainer.new()
	UiSkin.apply_style(board, "panel", UiSkin.board())
	board.size = Vector2(minf(width, view.x - 40.0), minf(height, view.y - 40.0))
	board.position = (view - board.size) * 0.5
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(board)
	_body = board
	return board

func _title_row(title: String, sub: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var t := UiTheme.mono_label(title, 28, UiTheme.TEAL_DEEP, true)
	row.add_child(t)
	var s := UiTheme.mono_label(sub, 13, UiTheme.TEXT_MUTED, true)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	return row

func _timer_chip() -> Control:
	var chip := PanelContainer.new()
	UiSkin.apply_style(chip, "panel", UiSkin.flat(UiTheme.INK, 10))
	_timer_label = UiTheme.mono_label("0:00", 17, UiTheme.WOOD_TEXT, true)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.custom_minimum_size = Vector2(62, 0)
	chip.add_child(_timer_label)
	return chip

func _party_color(pid: int) -> Color:
	return PartyManager.data_of(pid).get("bg_color", UiTheme.PANEL_LIGHT)

func _party_name(pid: int) -> String:
	return String(PartyManager.data_of(pid).get("name", "?"))

## Parti çipi: pul + ad (+ durum).
func _party_chip(pid: int, status: String = "", ready := false, dark := false) -> PanelContainer:
	var chip := PanelContainer.new()
	var bg := Color(1, 1, 1, 0.12) if dark else (Color("D8EBD0") if ready else UiTheme.SLOT)
	UiSkin.apply_style(chip, "panel", UiSkin.flat(bg, 18))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var badge := PartyBadge.build(PartyManager.data_of(pid), Vector2(22, 22), 22)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(badge)
	row.add_child(UiTheme.mono_label(_party_name(pid), 13, UiTheme.WOOD_TEXT if dark else UiTheme.TEXT, true))
	if status != "":
		row.add_child(UiTheme.body_label(status, 12, UiTheme.WOOD_TEXT_MUTED if dark else UiTheme.TEXT_MUTED))
	chip.add_child(row)
	return chip

func _status_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_status_chips = row
	_refresh_status()
	return row

func _refresh_status() -> void:
	if _status_chips == null or not is_instance_valid(_status_chips):
		return
	for child in _status_chips.get_children():
		child.queue_free()
	for pid in CardManager.cabinet_parties():
		var ready := CardManager.cabinet_is_ready(int(pid))
		_status_chips.add_child(_party_chip(int(pid), L.t("hazır") if ready else L.t("düşünüyor"), ready))

# ==============================================================================
# DAĞITIM (D1: masa ve eksen terazileri)
# ==============================================================================

func _build_open() -> void:
	_clear_body()
	_budget = CardManager.cabinet_budget(multiplayer.get_unique_id())
	_picks = {}
	var board := _board(1120.0, 560.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	board.add_child(box)
	var title := _title_row(L.t("KABİNE TOPLANTISI"), L.t("%d. TUR · GİZLİ DAĞITIM") % CardManager.round_number)
	title.add_child(_status_row())
	title.add_child(_timer_chip())
	box.add_child(title)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)
	# Sol: masa ve jetonlar.
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	body.add_child(left)
	var table := CabinetTable.new()
	table.custom_minimum_size = Vector2(380, 300)
	table.me = CardManager.party_of(multiplayer.get_unique_id())
	left.add_child(table)
	var pool := PanelContainer.new()
	UiSkin.apply_style(pool, "panel", UiSkin.groove())
	var pool_row := HBoxContainer.new()
	pool_row.add_theme_constant_override("separation", 10)
	pool_row.add_child(UiTheme.mono_label(L.t("JETONLARIN"), 12, UiTheme.TEXT_MUTED, true))
	_pool = TokenStrip.new()
	_pool.color = _party_color(table.me)
	_pool.total = _budget
	_pool.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pool.custom_minimum_size = Vector2(0, 26)
	pool_row.add_child(_pool)
	_pool_label = UiTheme.mono_label(str(_budget), 24, UiTheme.TEXT, true)
	pool_row.add_child(_pool_label)
	pool.add_child(pool_row)
	left.add_child(pool)
	left.add_child(UiTheme.body_label(L.t("Her koltuk 2 puan. Ortakların ne verdiğini toplantı bitince görürsün; zıt uçlara giden puanlar kararsızlık yaratır ve iki taraftan da oy kaybettirir."), 12, UiTheme.TEXT_MUTED))
	(left.get_child(left.get_child_count() - 1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	(left.get_child(left.get_child_count() - 1) as Label).custom_minimum_size = Vector2(380, 0)
	# Sağ: dört eksen.
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 9)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	for pair in VoterGroups.PAIR_IDS:
		right.add_child(_axis_row(String(pair)))
	var hint := _partner_hint()
	if hint != "":
		var label := UiTheme.body_label(hint, 12, UiTheme.TEXT_MUTED)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		right.add_child(label)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(gap)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	var reset := Button.new()
	reset.text = L.t("Sıfırla")
	reset.focus_mode = Control.FOCUS_NONE
	UiSkin.skin_color_button(reset, UiTheme.PANEL_LIGHT)
	reset.pressed.connect(func():
		_picks = {}
		_refresh_open())
	buttons.add_child(reset)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(spacer)
	_ready_button = Button.new()
	_ready_button.focus_mode = Control.FOCUS_NONE
	_ready_button.custom_minimum_size = Vector2(170, 0)
	UiSkin.skin_color_button(_ready_button, UiTheme.GOLD)
	_ready_button.pressed.connect(_on_ready)
	buttons.add_child(_ready_button)
	right.add_child(buttons)
	_refresh_open()
	AudioManager.play("paper_slap")

## Geçen toplantının tutanağından ortakların eğilimi (bilgi amaçlı).
func _partner_hint() -> String:
	var me := CardManager.party_of(multiplayer.get_unique_id())
	var last: Dictionary = CardManager.last_cabinet
	if last.is_empty() or not (last.get("picks", {}) as Dictionary).has(me):
		return ""
	var parts: PackedStringArray = []
	var picks: Dictionary = last["picks"]
	for pid in picks.keys():
		if int(pid) == me or not CardManager.cabinet_parties().has(int(pid)):
			continue
		var own: PackedStringArray = []
		for group in (picks[pid] as Dictionary).keys():
			own.append("%s %d" % [VoterGroups.title(String(group)), int(picks[pid][group])])
		if not own.is_empty():
			parts.append("%s: %s" % [_party_name(int(pid)), ", ".join(own)])
	if parts.is_empty():
		return ""
	return L.t("Geçen toplantı (tutanak) · %s") % " · ".join(parts)

func _axis_row(pair: String) -> PanelContainer:
	var a := String(VoterGroups.PAIRS[pair][0])
	var b := String(VoterGroups.PAIRS[pair][1])
	var panel := PanelContainer.new()
	UiSkin.apply_style(panel, "panel", UiSkin.card(UiTheme.PANEL_DARK, UiTheme.PANEL_LIGHT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	row.add_child(_end(a, false))
	var meter := Meter.new()
	meter.color_a = VoterGroups.color(a)
	meter.color_b = VoterGroups.color(b)
	meter.custom_minimum_size = Vector2(150, 40)
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(meter)
	_meters[pair] = meter
	row.add_child(_end(b, true))
	return panel

func _end(group: String, mirror: bool) -> HBoxContainer:
	var end := HBoxContainer.new()
	end.add_theme_constant_override("separation", 8)
	end.custom_minimum_size = Vector2(190, 0)
	var icon := VoterGroupIcon.make(group, 36)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	var name := UiTheme.mono_label(VoterGroups.title(group), 15, VoterGroups.color(group).darkened(0.35), true)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if mirror else HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(name)
	var ctrl := HBoxContainer.new()
	ctrl.add_theme_constant_override("separation", 4)
	ctrl.alignment = BoxContainer.ALIGNMENT_END if mirror else BoxContainer.ALIGNMENT_BEGIN
	var minus := _step_button("−", group, -1)
	var count := UiTheme.mono_label("0", 20, UiTheme.TEXT, true)
	count.custom_minimum_size = Vector2(26, 0)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_counts[group] = count
	var plus := _step_button("+", group, 1)
	ctrl.add_child(minus)
	ctrl.add_child(count)
	ctrl.add_child(plus)
	col.add_child(ctrl)
	if mirror:
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		end.add_child(gap)
		end.add_child(col)
		end.add_child(icon)
	else:
		end.add_child(icon)
		end.add_child(col)
	return end

func _step_button(text: String, group: String, step: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(30, 28)
	UiSkin.skin_color_button(button, UiTheme.SLOT)
	UiSkin.compact(button, 4)
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(func():
		var n := int(_picks.get(group, 0)) + step
		if n < 0 or (step > 0 and _used() >= _budget):
			return
		if n == 0:
			_picks.erase(group)
		else:
			_picks[group] = n
		AudioManager.play("click")
		_refresh_open())
	return button

func _used() -> int:
	var used := 0
	for group in _picks.keys():
		used += int(_picks[group])
	return used

func _refresh_open() -> void:
	for group in _counts.keys():
		(_counts[group] as Label).text = str(int(_picks.get(group, 0)))
	for pair in _meters.keys():
		var meter: Meter = _meters[pair]
		meter.pa = int(_picks.get(String(VoterGroups.PAIRS[pair][0]), 0))
		meter.pb = int(_picks.get(String(VoterGroups.PAIRS[pair][1]), 0))
		meter.queue_redraw()
	var left := _budget - _used()
	_pool.used = _used()
	_pool.queue_redraw()
	_pool_label.text = str(left)
	_ready_button.disabled = left > 0
	_ready_button.text = L.t("HAZIR") if left == 0 else L.t("%d PUAN KALDI") % left

func _on_ready() -> void:
	if _used() < _budget:
		return
	AudioManager.play("vote_yes")
	CardManager.submit_cabinet(_picks.duplicate())

# ==============================================================================
# BEKLEME (muhalefet, partinin yardımcısı ya da kararını vermiş ortak)
# ==============================================================================

func _build_wait() -> void:
	_clear_body()
	var board := _board(640.0, 250.0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	board.add_child(box)
	var title := _title_row(L.t("KABİNE TOPLANIYOR"), L.t("%d. TUR") % CardManager.round_number)
	title.add_child(_timer_chip())
	box.add_child(title)
	var me := multiplayer.get_unique_id()
	var text := L.t("Hükümet ortakları bu turun icraat hedeflerini birbirinden habersiz belirliyor. Sonuç birazdan açıklanacak.")
	if CardManager.cabinet_is_ready(me):
		text = L.t("Kararın verildi. Ortakların bekleniyor; puanlar herkes hazır olunca açılır.")
	elif CardManager.cabinet_budget(me) > 0:
		text = L.t("Puanları partinin genel başkanı dağıtıyor.")
	var label := UiTheme.body_label(text, 15, UiTheme.TEXT)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	box.add_child(_status_row())

# ==============================================================================
# AÇILIŞ (A1) VE TUTANAK (T1)
# ==============================================================================

func _build_reveal() -> void:
	_clear_body()
	var result: Dictionary = CardManager.cabinet.get("result", {})
	if result.is_empty():
		return
	var view := get_viewport_rect().size
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_body = holder
	var width := minf(1240.0, view.x - 40.0)
	var height := minf(600.0, view.y - 40.0)
	var origin := (view - Vector2(width, height)) * 0.5
	# Çuha sahne (eksenler).
	var stage_w := width * 0.6
	var stage := PanelContainer.new()
	UiSkin.apply_style(stage, "panel", UiSkin.board(FELT, UiTheme.WOOD))
	stage.position = origin
	stage.size = Vector2(stage_w, height)
	holder.add_child(stage)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	stage.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	head.add_child(UiTheme.mono_label(L.t("KABİNE KARARLARI"), 28, UiTheme.WOOD_TEXT, true))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(gap)
	var picks: Dictionary = result.get("picks", {})
	# 0.0.362: muhalefet kimin ne verdiğini görmez: jetonlar tek "Hükümet"
	# çipinden, grup renginde uçar.
	if picks.has(CardManager.party_of(multiplayer.get_unique_id())):
		for pid in picks.keys():
			var chip := _party_chip(int(pid), "", false, true)
			head.add_child(chip)
			_party_chips[int(pid)] = chip
	else:
		var gov_chip := PanelContainer.new()
		UiSkin.apply_style(gov_chip, "panel", UiSkin.flat(Color(1, 1, 1, 0.12), 18))
		gov_chip.add_child(UiTheme.mono_label(L.t("HÜKÜMET"), 13, UiTheme.WOOD_TEXT, true))
		head.add_child(gov_chip)
		_party_chips[-1] = gov_chip
	box.add_child(head)
	for axis in result.get("axes", []):
		var row := RevealRow.new()
		row.setup(axis)
		row.custom_minimum_size = Vector2(0, 92)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		row.modulate.a = 0.25
		box.add_child(row)
		_reveal_rows.append(row)
	var hint := UiTheme.body_label(L.t("Tıkla: atla"), 12, UiTheme.WOOD_TEXT_MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(hint)
	# Tutanak (sağda, açılış bitince düşer).
	_paper = _tutanak(result, Vector2(width - stage_w - 24.0, height))
	_paper.position = origin + Vector2(stage_w + 24.0, 0)
	_paper.modulate.a = 0.0
	holder.add_child(_paper)
	_play_reveal.call_deferred(result)

func _play_reveal(result: Dictionary) -> void:
	_animating = true
	await get_tree().process_frame
	await get_tree().process_frame
	AudioManager.play("paper_slap")
	var picks: Dictionary = result.get("picks", {})
	var parties: Array = picks.keys()
	parties.sort()
	var partner := picks.has(CardManager.party_of(multiplayer.get_unique_id()))
	for i in _reveal_rows.size():
		if not is_inside_tree() or _closing:
			return
		var row: RevealRow = _reveal_rows[i]
		var axis: Dictionary = row.axis
		create_tween().tween_property(row, "modulate:a", 1.0, 0.0 if _skip else 0.25)
		if not _skip:
			await get_tree().create_timer(0.15).timeout
		# Jetonlar parti çiplerinden uçlara.
		var flights := 0
		if partner:
			for pid in parties:
				var by: Array = (axis.get("by", {}) as Dictionary).get(pid, [0, 0])
				for side in 2:
					for k in int(by[side]):
						if _skip:
							row.add_token(side, _party_color(int(pid)))
							continue
						_fly_token(int(pid), row, side, flights * 0.04)
						flights += 1
		else:
			for side in 2:
				var group := String(axis["a"] if side == 0 else axis["b"])
				for k in int(axis["pa"] if side == 0 else axis["pb"]):
					if _skip:
						row.add_token(side, VoterGroups.color(group))
						continue
					_fly_token(-1, row, side, flights * 0.04, VoterGroups.color(group))
					flights += 1
		if not _skip and flights > 0:
			await get_tree().create_timer(0.45 + flights * 0.04).timeout
		if not is_inside_tree() or _closing:
			return
		row.settle(not _skip)
		if not _skip:
			await get_tree().create_timer(0.75).timeout
			AudioManager.play("vote_no" if String(axis["kind"]) == CabinetRules.KIND_SPLIT else "vote_yes")
		row.stamp(not _skip)
		if not _skip:
			await get_tree().create_timer(0.3).timeout
	if _paper != null and is_instance_valid(_paper):
		var end_pos := _paper.position
		_paper.position = end_pos + Vector2(0, -30)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_paper, "modulate:a", 1.0, 0.2)
		tw.tween_property(_paper, "position", end_pos, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		AudioManager.play("paper_slap")
	_animating = false

func _fly_token(pid: int, row: RevealRow, side: int, delay: float, color = null) -> void:
	var chip: Control = _party_chips.get(pid)
	var token := Token.new()
	token.color = _party_color(pid) if color == null else color
	token.size = Vector2(18, 18)
	token.top_level = true
	token.z_index = 130
	add_child(token)
	var start := chip.global_position + Vector2(12, chip.size.y * 0.5 - 9) if chip != null else row.global_position
	token.global_position = start
	token.modulate.a = 0.0
	var target := row.heap_global(side) - Vector2(9, 9)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(token, "modulate:a", 1.0, 0.05)
	tw.tween_property(token, "global_position", target, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		row.add_token(side, token.color)
		token.queue_free())

## Tutanak kağıdı: ortaklar kimin ne verdiğini, muhalefet yalnız toplamı görür.
func _tutanak(result: Dictionary, paper_size: Vector2) -> Control:
	var me := CardManager.party_of(multiplayer.get_unique_id())
	var picks: Dictionary = result.get("picks", {})
	var partner := picks.has(me)
	var sheet := PanelContainer.new()
	var style := UiSkin.flat(PAPER, 6)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 14
	style.shadow_offset = Vector2(0, 8)
	style.border_color = LINE
	style.set_border_width_all(2)
	style.set_content_margin_all(18)
	UiSkin.apply_style(sheet, "panel", style)
	sheet.size = paper_size
	sheet.rotation = deg_to_rad(-0.8 if partner else 0.8)
	sheet.pivot_offset = paper_size * 0.5
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	sheet.add_child(box)
	var kicker := UiTheme.mono_label(L.t("GİZLİDİR · KOALİSYON ORTAKLARINA") if partner else L.t("BASINA DUYURULDU"), 11, UiTheme.TEXT_MUTED, true)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(kicker)
	var title := UiTheme.mono_label(L.t("Kabine Tutanağı") if partner else L.t("Kabine Kararları"), 26, PAPER_INK, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var meta := UiTheme.body_label(L.t("%d. tur · hükümet %d puan dağıttı") % [CardManager.round_number, _total_points(picks)], 12, UiTheme.TEXT_MUTED)
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(meta)
	box.add_child(UiTheme.rule(LINE))
	var clear: PackedStringArray = []
	var split: PackedStringArray = []
	for axis in result.get("axes", []):
		box.add_child(_tutanak_line(axis, partner))
		match String(axis["kind"]):
			CabinetRules.KIND_CLEAR, CabinetRules.KIND_MILD:
				clear.append(VoterGroups.title(String(axis["winner"])))
			CabinetRules.KIND_SPLIT:
				split.append(VoterGroups.title(String(axis["a"])) + " / " + VoterGroups.title(String(axis["b"])))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(gap)
	if partner:
		box.add_child(_summary_box(L.t("Partinin seçmen etkisi"), _effects_text((result.get("effects", {}) as Dictionary).get(me, {}))))
	else:
		box.add_child(_summary_box(L.t("Hükümetin yönü"), ", ".join(clear) if not clear.is_empty() else L.t("belirsiz")))
	if not split.is_empty():
		box.add_child(_summary_box(L.t("Kabinede kararsızlık"), ", ".join(split), UiTheme.RED_DARK))
	return sheet

func _total_points(picks: Dictionary) -> int:
	var total := 0
	for pid in picks.keys():
		for group in (picks[pid] as Dictionary).keys():
			total += int(picks[pid][group])
	return total

func _effects_text(effects: Dictionary) -> String:
	var keys: Array = effects.keys()
	keys.sort_custom(func(x, y): return absf(float(effects[x])) > absf(float(effects[y])))
	var parts: PackedStringArray = []
	for group in keys.slice(0, 4):
		var v := float(effects[group])
		parts.append("%s %s%s" % [VoterGroups.title(String(group)), "+" if v >= 0.0 else "−", L.dec(absf(v), 1)])
	return "  ".join(parts) if not parts.is_empty() else L.t("etki yok")

func _summary_box(label: String, value: String, color: Color = PAPER_INK) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := UiSkin.flat(Color("F1E8D4"), 8)
	style.set_content_margin_all(8)
	UiSkin.apply_style(panel, "panel", style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.add_child(UiTheme.body_label(label, 11, UiTheme.TEXT_MUTED))
	var v := UiTheme.mono_label(value, 15, color, true)
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(v)
	panel.add_child(col)
	return panel

func _tutanak_line(axis: Dictionary, partner: bool) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var a := String(axis["a"])
	var b := String(axis["b"])
	var la := UiTheme.mono_label("%s %d" % [VoterGroups.title(a), int(axis["pa"])], 12, VoterGroups.color(a).darkened(0.35), true)
	la.custom_minimum_size = Vector2(98, 0)
	row.add_child(la)
	var bar := SplitBar.new()
	bar.axis = axis
	bar.by_party = partner
	bar.custom_minimum_size = Vector2(60, 14)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(bar)
	var lb := UiTheme.mono_label("%d %s" % [int(axis["pb"]), VoterGroups.title(b)], 12, VoterGroups.color(b).darkened(0.35), true)
	lb.custom_minimum_size = Vector2(98, 0)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(lb)
	row.add_child(_verdict_chip(String(axis["kind"])))
	col.add_child(row)
	if partner:
		var who: PackedStringArray = []
		var by: Dictionary = axis.get("by", {})
		for pid in by.keys():
			var parts: PackedStringArray = []
			if int(by[pid][0]) > 0:
				parts.append("%s %d" % [VoterGroups.title(a), int(by[pid][0])])
			if int(by[pid][1]) > 0:
				parts.append("%s %d" % [VoterGroups.title(b), int(by[pid][1])])
			who.append("%s: %s" % [_party_name(int(pid)), ", ".join(parts)])
		if not who.is_empty():
			col.add_child(UiTheme.body_label(" · ".join(who), 11, UiTheme.TEXT_MUTED))
	return col

static func verdict(kind: String) -> Array:
	match kind:
		CabinetRules.KIND_CLEAR:
			return [L.t("NET YÖN"), Color("D4EAD5"), UiTheme.GREEN_DARK]
		CabinetRules.KIND_MILD:
			return [L.t("AZ ZITLIK"), Color("F2E3BF"), UiTheme.GOLD_DIM]
		CabinetRules.KIND_SPLIT:
			return [L.t("KARARSIZ"), Color("F3D0CB"), UiTheme.RED_DARK]
	return [L.t("SESSİZ"), UiTheme.SLOT, UiTheme.TEXT_MUTED]

func _verdict_chip(kind: String) -> PanelContainer:
	var v := verdict(kind)
	var chip := PanelContainer.new()
	var style := UiSkin.flat(v[1], 6)
	style.content_margin_left = 6
	style.content_margin_right = 6
	UiSkin.apply_style(chip, "panel", style)
	var label := UiTheme.mono_label(String(v[0]), 10, v[2], true)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(66, 0)
	chip.add_child(label)
	return chip

# ==============================================================================
# GİRDİ
# ==============================================================================

func _gui_input(event: InputEvent) -> void:
	if _mode == "reveal" and event is InputEventMouseButton and event.pressed:
		_advance_reveal()

func _unhandled_input(event: InputEvent) -> void:
	if _mode == "reveal" and event is InputEventKey and event.pressed and event.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		_advance_reveal()

## İlk tık animasyonu sona sarar; ikinci tık (tek insanlı oyunda) kapatır.
func _advance_reveal() -> void:
	if _animating:
		_skip = true
		return
	CardManager.skip_cabinet_reveal()

# ==============================================================================
# ÇİZİM PARÇALARI
# ==============================================================================

## Parti renginde oyun jetonu.
class Token extends Control:
	var color := Color.RED
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := size.x * 0.5
		var c := Vector2(r, r)
		draw_circle(c + Vector2(0, 2), r, TOKEN_LIP)
		draw_circle(c, r, color)
		draw_circle(c, r * 0.72, color.lightened(0.18))
		draw_arc(c, r * 0.72, 0, TAU, 24, Color(1, 1, 1, 0.45), 1.5, true)

## Jeton şeridi: toplam kadar jeton, kullanılanlar soluk.
class TokenStrip extends Control:
	var color := Color.RED
	var total := 0
	var used := 0
	func _draw() -> void:
		var r := minf(11.0, size.y * 0.45)
		var step := minf(r * 2.0 + 4.0, (size.x - 4.0) / maxf(1.0, float(total)))
		for i in total:
			var c := Vector2(r + 2.0 + step * i, size.y * 0.5)
			if i < used:
				draw_circle(c, r, Color(color, 0.16))
				continue
			draw_circle(c + Vector2(0, 2), r, TOKEN_LIP)
			draw_circle(c, r, color)
			draw_arc(c, r * 0.7, 0, TAU, 20, Color(1, 1, 1, 0.45), 1.5, true)

## Dağıtım ekranındaki eksen terazisi: iki renkli çubuk ve KENDİ dağılımının ibresi.
class Meter extends Control:
	var color_a := Color.RED
	var color_b := Color.BLUE
	var pa := 0
	var pb := 0
	func _draw() -> void:
		var h := 14.0
		var y := (size.y - h) * 0.5
		var rect := Rect2(0, y, size.x, h)
		var steps := 24
		for i in steps:
			var t0 := float(i) / steps
			var col := color_a.lerp(UiTheme.SLOT, minf(1.0, t0 * 2.0)) if t0 < 0.5 else UiTheme.SLOT.lerp(color_b, (t0 - 0.5) * 2.0)
			draw_rect(Rect2(rect.position.x + rect.size.x * t0, y, rect.size.x / steps + 1.0, h), col)
		draw_rect(rect, Color(0, 0, 0, 0.18), false, 1.0)
		var total := pa + pb
		var t := 0.5 if total == 0 else 0.5 + 0.5 * float(pb - pa) / float(total)
		var x := clampf(size.x * t, 4.0, size.x - 4.0)
		draw_rect(Rect2(x - 3.0, y - 7.0, 6.0, h + 14.0), UiTheme.INK)

## Masa: yukarıdan oval ahşap kabine masası, koltuklar parti renginde; kendi
## koltuklarının önünde jeton, ortaklarınkinin önünde kapalı dosya.
class CabinetTable extends Control:
	var me := -1
	func _draw() -> void:
		var c := size * 0.5 + Vector2(0, -6)
		var rx := size.x * 0.33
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
			var r := 17.0 if big else 13.0
			var col: Color = PartyManager.data_of(pid).get("bg_color", UiTheme.PANEL_LIGHT) if pid != -1 else UiTheme.PANEL_LIGHT
			draw_circle(seat + Vector2(0, 2), r + 3.0, Color(0, 0, 0, 0.3))
			draw_circle(seat, r + 3.0, UiTheme.GOLD if pid == me else UiTheme.PANEL)
			draw_circle(seat, r, col)
			var label := _short(post_id)
			var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var ly := seat.y + r + 14.0 if dir.y >= -0.2 else seat.y - r - 6.0
			draw_string(font, Vector2(seat.x - lw * 0.5, ly), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiTheme.TEXT_MUTED)
			var front := c + Vector2(dir.x * rx * 0.78, dir.y * ry * 0.72)
			if pid == me:
				for k in 2:
					var tc := front + Vector2((k - 0.5) * 15.0, 0)
					draw_circle(tc + Vector2(0, 2), 7.0, TOKEN_LIP)
					draw_circle(tc, 7.0, col)
					draw_arc(tc, 5.0, 0, TAU, 16, Color(1, 1, 1, 0.5), 1.2, true)
			elif pid != -1:
				draw_rect(Rect2(front - Vector2(12, 8), Vector2(24, 16)), Color("E9D3A2"))
				draw_rect(Rect2(front - Vector2(12, 8), Vector2(24, 16)), Color("B99860"), false, 1.5)
	func _ellipse(center: Vector2, rx: float, ry: float, color: Color) -> void:
		var pts := PackedVector2Array()
		for i in 48:
			var a := TAU * float(i) / 48.0
			pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
		draw_colored_polygon(pts, color)
	static func _short(post_id: String) -> String:
		match post_id:
			GovernmentPresets.POST_PM:
				return L.t("Başbakan")
			GovernmentPresets.POST_DEPUTY_PM:
				return L.t("Yardımcı")
		var short := {"ministry_interior": L.t("İçişleri"), "ministry_foreign": L.t("Dışişleri"), "ministry_finance": L.t("Maliye"),
			"ministry_justice": L.t("Adalet"), "ministry_education": L.t("Eğitim"), "ministry_health": L.t("Sağlık"),
			"ministry_defense": L.t("Savunma"), "ministry_agriculture": L.t("Tarım")}
		return String(short[post_id]) if short.has(post_id) else GovernmentPresets.post_title(post_id)

## Tutanaktaki eksen çubuğu: ortaklara parti renkleri, muhalefete grup renkleri.
class SplitBar extends Control:
	var axis: Dictionary = {}
	var by_party := false
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("E7DCC2"))
		var total := float(int(axis.get("pa", 0)) + int(axis.get("pb", 0)))
		if total <= 0.0:
			return
		var by: Dictionary = axis.get("by", {})
		var x := 0.0
		if by_party:
			for pid in by.keys():
				var w := size.x * float(by[pid][0]) / total
				draw_rect(Rect2(x, 0, w, size.y), PartyManager.data_of(int(pid)).get("bg_color", Color.GRAY))
				x += w
			x = size.x
			for pid in by.keys():
				var w := size.x * float(by[pid][1]) / total
				draw_rect(Rect2(x - w, 0, w, size.y), PartyManager.data_of(int(pid)).get("bg_color", Color.GRAY))
				x -= w
		else:
			var wa := size.x * float(axis["pa"]) / total
			var wb := size.x * float(axis["pb"]) / total
			draw_rect(Rect2(0, 0, wa, size.y), VoterGroups.color(String(axis["a"])))
			draw_rect(Rect2(size.x - wb, 0, wb, size.y), VoterGroups.color(String(axis["b"])))
		draw_line(Vector2(size.x * 0.5, -2), Vector2(size.x * 0.5, size.y + 2), Color(0, 0, 0, 0.35), 1.0)

## Açılış satırı: iki uç (simge, ad, jeton yığını, puan), ortada iz (çubuk,
## kararsızlık bandı, ibre, çatlak) ve mühür.
class RevealRow extends PanelContainer:
	var axis: Dictionary = {}
	var _heaps := [[], []]
	var _heap_nodes: Array = []
	var _counts: Array = []
	var _track: RevealTrack
	var _stamp: PanelContainer
	func setup(data: Dictionary) -> void:
		axis = data
		var style := UiSkin.flat(Color(1, 0.97, 0.92, 0.96), 12)
		style.set_content_margin_all(10)
		style.shadow_color = Color(0, 0, 0, 0.25)
		style.shadow_offset = Vector2(0, 4)
		style.shadow_size = 2
		UiSkin.apply_style(self, "panel", style)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		add_child(row)
		row.add_child(_side(String(axis["a"]), 0, false))
		_track = RevealTrack.new()
		_track.color_a = VoterGroups.color(String(axis["a"]))
		_track.color_b = VoterGroups.color(String(axis["b"]))
		_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_track.custom_minimum_size = Vector2(160, 44)
		row.add_child(_track)
		row.add_child(_side(String(axis["b"]), 1, true))
		var v := CabinetMeeting.verdict(String(axis["kind"]))
		_stamp = PanelContainer.new()
		var st := UiSkin.flat(Color(1, 0.97, 0.92), 6)
		st.border_color = v[2]
		st.set_border_width_all(3)
		st.content_margin_left = 10
		st.content_margin_right = 10
		UiSkin.apply_style(_stamp, "panel", st)
		var text := String(v[0])
		if String(axis["kind"]) == CabinetRules.KIND_SPLIT:
			text = L.t("KARARSIZ · ONAY DÜŞER")
		_stamp.add_child(UiTheme.mono_label(text, 15, v[2], true))
		_stamp.visible = false
		_stamp.rotation = deg_to_rad(-5)
		_track.add_child(_stamp)
	func _side(group: String, index: int, mirror: bool) -> HBoxContainer:
		var box := HBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		box.custom_minimum_size = Vector2(170, 0)
		var icon := VoterGroupIcon.make(group, 34)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var name := UiTheme.mono_label(VoterGroups.title(group), 14, UiTheme.TEXT, true)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if mirror else HORIZONTAL_ALIGNMENT_LEFT
		col.add_child(name)
		var heap := TokenHeap.new()
		heap.mirror = mirror
		heap.custom_minimum_size = Vector2(0, 16)
		col.add_child(heap)
		_heap_nodes.append(heap)
		var count := UiTheme.mono_label("0", 24, UiTheme.TEXT, true)
		count.custom_minimum_size = Vector2(28, 0)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_counts.append(count)
		if mirror:
			box.add_child(count)
			box.add_child(col)
			box.add_child(icon)
		else:
			box.add_child(icon)
			box.add_child(col)
			box.add_child(count)
		return box
	func heap_global(side: int) -> Vector2:
		var heap: TokenHeap = _heap_nodes[side]
		return heap.global_position + heap.next_slot()
	func add_token(side: int, color: Color) -> void:
		var heap: TokenHeap = _heap_nodes[side]
		heap.colors.append(color)
		heap.queue_redraw()
		(_counts[side] as Label).text = str(heap.colors.size())
	func settle(animate: bool) -> void:
		var pa := int(axis["pa"])
		var pb := int(axis["pb"])
		var total := pa + pb
		var t := 0.5 if total == 0 else 0.5 + 0.5 * float(pb - pa) / float(total)
		# Uçmamış jeton kalmışsa (atla) yığınlar tamamlanır.
		for side in 2:
			var want := pa if side == 0 else pb
			var heap: TokenHeap = _heap_nodes[side]
			while heap.colors.size() < want:
				heap.colors.append(UiTheme.TEXT_DIM)
			heap.queue_redraw()
			(_counts[side] as Label).text = str(want)
		if animate:
			var tw := create_tween()
			tw.tween_method(_track.set_needle, 0.5, t, 0.85).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			_track.set_needle(t)
	func stamp(animate: bool) -> void:
		var split := String(axis["kind"]) == CabinetRules.KIND_SPLIT
		_track.cracked = split
		_track.queue_redraw()
		_stamp.visible = true
		_stamp.reset_size()
		_stamp.pivot_offset = _stamp.size * 0.5
		_stamp.position = Vector2(_track.size.x * 0.5 - _stamp.size.x * 0.5, -_stamp.size.y * 0.75)
		if animate:
			_stamp.scale = Vector2.ONE * 1.6
			_stamp.modulate.a = 0.0
			var tw := create_tween().set_parallel(true)
			tw.tween_property(_stamp, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(_stamp, "modulate:a", 1.0, 0.12)

class TokenHeap extends Control:
	var colors: Array = []
	var mirror := false
	const R := 6.0
	const STEP := 13.0
	func next_slot() -> Vector2:
		var i := colors.size()
		var per_row := maxi(1, int((size.x - 4.0) / STEP))
		var x := R + 2.0 + STEP * float(i % per_row)
		if mirror:
			x = size.x - x
		return Vector2(x, R + 2.0 + float(i / per_row) * 4.0)
	func _draw() -> void:
		var per_row := maxi(1, int((size.x - 4.0) / STEP))
		for i in colors.size():
			var x := R + 2.0 + STEP * float(i % per_row)
			if mirror:
				x = size.x - x
			var c := Vector2(x, R + 2.0 + float(i / per_row) * 4.0)
			draw_circle(c + Vector2(0, 1.5), R, TOKEN_LIP)
			draw_circle(c, R, colors[i])
			draw_arc(c, R * 0.65, 0, TAU, 14, Color(1, 1, 1, 0.45), 1.0, true)

class RevealTrack extends Control:
	var color_a := Color.RED
	var color_b := Color.BLUE
	var needle := 0.5
	var cracked := false
	func set_needle(value: float) -> void:
		needle = value
		queue_redraw()
	func _draw() -> void:
		var h := 14.0
		var y := (size.y - h) * 0.5
		var steps := 32
		for i in steps:
			var t0 := float(i) / steps
			var col := color_a.lerp(Color("E2D8BF"), minf(1.0, t0 * 2.0)) if t0 < 0.5 else Color("E2D8BF").lerp(color_b, (t0 - 0.5) * 2.0)
			draw_rect(Rect2(size.x * t0, y, size.x / steps + 1.0, h), col)
		# Kararsızlık bandı: ortadaki üçte bir, taralı.
		var band := Rect2(size.x / 3.0, y - 8.0, size.x / 3.0, h + 16.0)
		draw_rect(band, Color(0.24, 0.2, 0.12, 0.08))
		var x := band.position.x - band.size.y
		while x < band.end.x:
			var p0 := Vector2(maxf(x, band.position.x), band.end.y - maxf(0.0, band.position.x - x))
			var p1 := Vector2(minf(x + band.size.y, band.end.x), band.position.y + maxf(0.0, x + band.size.y - band.end.x))
			draw_line(p0, p1, Color(0.24, 0.2, 0.12, 0.22), 2.0)
			x += 10.0
		draw_rect(band, Color(0.24, 0.2, 0.12, 0.4), false, 1.5)
		if cracked:
			var pts := PackedVector2Array()
			for i in 9:
				var px := band.position.x + band.size.x * float(i) / 8.0
				pts.append(Vector2(px, size.y * 0.5 + (6.0 if i % 2 == 0 else -6.0)))
			draw_polyline(pts, UiTheme.RED, 3.0, true)
		var nx := clampf(size.x * needle, 4.0, size.x - 4.0)
		draw_rect(Rect2(nx - 4.0 + 1.0, 2.0, 8.0, size.y - 2.0), Color(0, 0, 0, 0.25))
		draw_rect(Rect2(nx - 4.0, 0.0, 8.0, size.y - 2.0), UiTheme.INK)
