class_name PresidencyPanel
extends PanelContainer
## BAŞKANLIK PANELİ (0.0.371): hamlelerdeki BAŞKANLIK düğmesinin açtığı masa
## oyunu tarzı pano. Üstte mühür ve seçimin durumu; ortada seçenek kartları
## (KENDİ ADAYIMIZ / adayı DESTEKLE / TARAFSIZ, seçili olan altın); altta son
## sandığın sonucu ve kural özeti. Karar sıradan bağımsızdır ama yalnız seçim
## turunda (ve ikinci tur turunda) verilir; değilse kartlar kilitli ve neden
## yazılı. Durum değişince game_screen refresh() çağırır.

signal closed

const WIDTH := 468.0

var _box: VBoxContainer

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 107
	var style := UiSkin.board()
	style.set_content_margin_all(UiTheme.PAD_S + 6)
	UiSkin.apply_style(self, "panel", style)
	custom_minimum_size = Vector2(WIDTH, 0)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 8)
	add_child(_box)

func refresh() -> void:
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	var me := multiplayer.get_unique_id()
	var pid := CardManager.party_of(me)
	var ballot := CardManager.presidential_ballot()
	_box.add_child(_header(ballot))
	if not ballot:
		_box.add_child(_president_card())
		_box.add_child(_note(L.t("Bir sonraki başkanlık seçimi genel seçimle birlikte yapılır. Adaylık kararı o seçim turunda verilir.")))
	else:
		var reason := CardManager.candidate_block_reason(me)
		if reason == "":
			_box.add_child(_banner(L.t("Kararını şimdi verebilirsin: sıranı beklemen gerekmez. Sandık kurulana kadar değiştirebilirsin."), UiTheme.GREEN_DARK))
		else:
			_box.add_child(_banner(reason, UiTheme.RED if not CardManager.finalists.has(pid) else PresidentSeal.RIBBON))
		var locked := reason != ""
		var current := CardManager.endorsement(pid)
		var runoff := not CardManager.finalists.is_empty()
		if not runoff:
			_box.add_child(_option(pid, pid, L.t("KENDİ ADAYIMIZ"),
				L.t("Partin aday olur. Tabanının oyunun tamamı adayına gider."), current == pid, locked))
		for candidate in CardManager.candidates():
			if int(candidate) == pid:
				continue
			_box.add_child(_option(pid, int(candidate), L.t("DESTEKLE · %s") % CardManager._party_name(int(candidate)),
				L.t("Tabanının yarısı bu adaya, yarısı sana en yakın adaylara gider."), current == int(candidate), locked))
		_box.add_child(_option(pid, -1, L.t("TARAFSIZ"),
			L.t("Tabanının yarısı sana en yakın adaylara dağılır, yarısı sandığa gitmez."), current == -1, locked))
	var result := _result_block()
	if result != null:
		_box.add_child(result)
	_box.add_child(_note(L.t("Kazanmak için geçerli oyların yarısından fazlası gerekir. Kimse geçemezse ilk iki aday bir sonraki turun sonunda ikinci tura kalır. Başkan kabineyi doğrudan kurar.")))
	var close := Button.new()
	close.text = L.t("KAPAT")
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(0, 36)
	UiSkin.skin_button(close)
	close.add_theme_font_size_override("font_size", 13)
	close.pressed.connect(func(): closed.emit())
	_box.add_child(close)
	reset_size()

func _header(ballot: bool) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var president := CardManager.president
	var party: Dictionary = PartyManager.data_of(president) if president != -1 else {}
	var seal := PresidentSeal.make(58, "", party.get("bg_color", PresidentSeal.GOLD) if president != -1 else PresidentSeal.GOLD,
		_icon(president) if president != -1 else null)
	row.add_child(seal)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 0)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	texts.add_child(UiTheme.mono_label(L.t("BAŞKANLIK SEÇİMİ") if ballot else L.t("BAŞKANLIK MAKAMI"), 20, PresidentSeal.NAVY, true))
	var sub := ""
	if not CardManager.finalists.is_empty():
		sub = L.t("İkinci tur: %s - %s · bu turun sonunda sandık") % [CardManager._party_name(int(CardManager.finalists[0])), CardManager._party_name(int(CardManager.finalists[1]))]
	elif CardManager.nominations_reopened:
		sub = L.t("Geçen sandıkta aday çıkmadı · bu turun sonunda yeniden sandık")
	elif ballot and CardManager.election_this_round():
		sub = L.t("Genel seçimle birlikte · bu turun sonunda sandık")
	elif ballot:
		sub = L.t("Genel seçimle birlikte · %s") % GameRules.election_label(CardManager.next_election_round())
	else:
		sub = L.t("Başkan: %s") % CardManager._party_name(president)
	var sub_label := PopupKit.label(sub, 12, UiTheme.TEXT_MUTED)
	sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_label.custom_minimum_size = Vector2(WIDTH - 110, 0)
	texts.add_child(sub_label)
	return row

func _banner(text: String, color: Color) -> Control:
	var panel := PanelContainer.new()
	var style := UiSkin.flat(Color(color, 0.12), 6)
	style.border_color = color
	style.border_width_left = 4
	style.content_margin_left = 10
	style.content_margin_right = 8
	style.content_margin_top = 5
	style.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", style)
	var label := PopupKit.label(text, 12, color.darkened(0.2))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH - 50, 0)
	panel.add_child(label)
	return panel

func _note(text: String) -> Label:
	var label := PopupKit.label(text, 11, UiTheme.TEXT_MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(WIDTH - 30, 0)
	return label

## Seçenek kartı: solda piyon (adayın logosu ya da tarafsız halkası), başlık
## ve açıklama; seçili kart altın çerçeveli ve SEÇİLİ damgalı.
func _option(pid: int, choice: int, title: String, desc: String, selected: bool, locked: bool) -> Control:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 62)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not locked and not selected else Control.CURSOR_ARROW
	var color: Color = PartyManager.data_of(choice).get("bg_color", Color.GRAY) if choice != -1 else UiTheme.TEXT_DIM
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := UiSkin.card(Color("fff6dc") if selected else UiTheme.PANEL_DARK,
			UiTheme.GOLD if selected else (UiTheme.TEAL if state == "hover" and not locked else UiTheme.PANEL_LIGHT))
		button.add_theme_stylebox_override(state, sb)
	button.disabled = locked
	if not locked and not selected:
		button.pressed.connect(func(): CardManager.select_candidate(choice))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -10
	button.add_child(row)
	var pawn := Control.new()
	pawn.custom_minimum_size = Vector2(40, 40)
	pawn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pawn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := _icon(choice) if choice != -1 else null
	var own := choice == pid
	pawn.draw.connect(func():
		var c := pawn.size * 0.5
		if choice == -1:
			pawn.draw_arc(c, 17, 0, TAU, 40, UiTheme.TEXT_DIM, 4.0, true)
			pawn.draw_line(c + Vector2(-9, 0), c + Vector2(9, 0), UiTheme.TEXT_DIM, 4.0)
			return
		pawn.draw_circle(c + Vector2(0, 3), 19, color.darkened(0.35))
		pawn.draw_circle(c, 19, color)
		if icon != null:
			pawn.draw_texture_rect(icon, Rect2(c - Vector2.ONE * 12, Vector2.ONE * 24), false)
		if own:
			pawn.draw_colored_polygon(PresidentSeal.star(c + Vector2(14, -14), 9, 4), PresidentSeal.GOLD))
	row.add_child(pawn)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 1)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(texts)
	var head := UiTheme.mono_label(title, 15, UiTheme.INK if not locked or selected else UiTheme.TEXT_DIM, true)
	head.clip_text = true
	head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(head)
	var body := PopupKit.label(desc, 11, UiTheme.TEXT_MUTED)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(WIDTH - 190, 0)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(body)
	if selected:
		var tag := UiTheme.mono_label(L.t("SEÇİLİ"), 12, UiTheme.TEXT_ON_GOLD, true)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.custom_minimum_size = Vector2(66, 24)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.add_theme_stylebox_override("normal", UiSkin.flat(UiTheme.GOLD, 6))
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tag)
	# Düğmenin yüksekliği içeriğe uysun.
	button.custom_minimum_size.y = maxf(62.0, row.get_combined_minimum_size().y + 14.0)
	return button

func _president_card() -> Control:
	var president := CardManager.president
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiSkin.card(Color("fff6dc"), UiTheme.GOLD))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	if president == -1:
		row.add_child(UiTheme.mono_label(L.t("Makam boş"), 15, UiTheme.TEXT_MUTED, true))
		return panel
	row.add_child(PartyBadge.medal(PartyManager.data_of(president), 40.0))
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	texts.add_child(UiTheme.mono_label(L.t("BAŞKAN"), 11, PresidentSeal.NAVY, true))
	texts.add_child(UiTheme.mono_label(CardManager._party_name(president), 18, UiTheme.INK, true))
	return panel

## Son başkanlık sandığının sonucu (varsa): aday başına piyon, çubuk, oran.
func _result_block() -> Control:
	var result: Dictionary = CardManager.presidential_result
	if result.is_empty():
		return null
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	box.add_child(UiTheme.mono_label(L.t("SON SANDIK"), 12, UiTheme.TEAL, true))
	var ids: Array = result.keys()
	ids.sort_custom(func(a, b): return float(result[a]) > float(result[b]))
	for candidate in ids:
		var color: Color = PartyManager.data_of(candidate).get("bg_color", Color.GRAY)
		var share := float(result[candidate])
		var line := Control.new()
		line.custom_minimum_size = Vector2(0, 22)
		var name := CardManager._party_name(int(candidate))
		var icon := _icon(int(candidate))
		line.draw.connect(func():
			var font := UiTheme.mono(true)
			var h := line.size.y
			line.draw_circle(Vector2(10, h * 0.5), 9, color)
			if icon != null:
				line.draw_texture_rect(icon, Rect2(Vector2(10, h * 0.5) - Vector2.ONE * 6, Vector2.ONE * 12), false)
			line.draw_string(font, Vector2(26, h * 0.5 + 5), name, HORIZONTAL_ALIGNMENT_LEFT, 130, 13, UiTheme.INK)
			var bar := Rect2(160, h * 0.5 - 5, line.size.x - 230, 10)
			line.draw_style_box(UiSkin.flat(UiTheme.SLOT, 4), bar)
			line.draw_style_box(UiSkin.flat(color, 4), Rect2(bar.position, Vector2(maxf(8.0, bar.size.x * clampf(share / 100.0, 0, 1)), bar.size.y)))
			line.draw_line(Vector2(bar.position.x + bar.size.x * 0.5, bar.position.y - 3), Vector2(bar.position.x + bar.size.x * 0.5, bar.end.y + 3), UiTheme.RED, 2.0)
			line.draw_string(font, Vector2(line.size.x - 64, h * 0.5 + 5), L.pct(share), HORIZONTAL_ALIGNMENT_RIGHT, 62, 14, UiTheme.TEAL))
		box.add_child(line)
	return box

func _icon(pid: int) -> Texture2D:
	var party: Dictionary = PartyManager.data_of(pid)
	if not party.has("icon_index"):
		return null
	return PartyPresets.get_icon_texture(int(party["icon_index"]), 64)
