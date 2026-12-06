extends SceneTree
## KONSEPT KARŞILAŞTIRMA (0.0.383): oyun ekranını konseptle aynı durumda
## çeker (gf_game.png) ve görünen her arayüz öğesinin ekran dikdörtgenini,
## yazısını ve punto değerini gf_dump.json'a yazar. DARK=1 koyu mod.
## BOTS=n bot sayısı (varsayılan 3). Konsept: konseptler/arayuz_GF.html
##   PREVIEW_SIZE=1280x720 godot --path . --script res://tools/gf_preview.gd

func _frames(n: int) -> void:
	for i in n:
		await process_frame

var _scene: Node

func _shot(name: String) -> void:
	# Afet / olay gazetesi düğmeleri örtmesin.
	if _scene != null and _scene.get("_event_fx") != null:
		for i in 4:
			_scene._event_fx.skip()
	await process_frame
	root.get_texture().get_image().save_png("%s/%s.png" % [OS.get_user_data_dir(), name])
	print("screenshot: ", name)

func _initialize() -> void:
	await process_frame
	var forced := OS.get_environment("PREVIEW_SIZE")
	if forced != "":
		var parts := forced.split("x")
		for i in 3:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_size(Vector2i(int(parts[0]), int(parts[1])))
			await process_frame
	seed(4242)
	var mm = root.get_node("MultiplayerManager")
	var pm = root.get_node("PartyManager")
	var cm = root.get_node("CardManager")
	var gm = root.get_node("GovernmentManager")
	var bm = root.get_node("BotManager")
	bm.set_process(false)
	mm.start_offline("Barış")
	var bots := int(OS.get_environment("BOTS")) if OS.get_environment("BOTS") != "" else 3
	for i in bots:
		mm.add_bot()
	mm.start_game()
	pm.set_party_and_ready("Yeni Yol", 0, Color.WHITE, Color("F20C1F"), ["isveren", "ilerici"], true)
	cm.set_rng_seed(4242)
	bm._rng.seed = 4242
	gm.result_hold_seconds = 0.2
	var now := 0.0
	while now < 4000.0 and not (gm.has_government() and cm.round_number >= 6):
		now += 0.2
		cm.tick(0.2)
		gm.tick(0.2)
		bm.step(now)
		if gm.phase == gm.Phase.VOTING and gm.eligible_voter_ids().has(mm.owner_id) and not gm.has_voted(mm.owner_id):
			gm._apply_vote(mm.owner_id, gm.VOTE_YES)
	if OS.get_environment("DARK") == "1":
		root.get_node("GameSettings").set_dark_mode(true)
	var scene: Node = (load("res://scenes/GameScreen.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	_scene = scene
	await _frames(30)
	# Kabine toplantısı ekranı oylamayı örtmesin.
	if scene.get("_cabinet_view") != null:
		scene._cabinet_view.hide()
	if DisplayServer.get_name() == "headless":
		quit()
		return
	# Bot hamlelerinin açtığı il / profil kartı kapansın: varsayılan ekran.
	if scene._province_panel != null:
		scene._province_panel.hide()
	scene._hide_profile()
	scene._on_side_tab(0)
	await _frames(5)
	await _shot("gf_game" + ("_dark" if OS.get_environment("DARK") == "1" else ""))
	var out: Array = []
	_walk(root, out)
	var parties: Array = []
	for pid in scene._ordered_party_ids():
		var d: Dictionary = pm.data_of(pid)
		parties.append({"name": d.get("name"), "color": Color(d.get("bg_color")).to_html(false), "icon": int(d.get("icon_index", 0)),
			"icon_color": Color(d.get("icon_color", Color.WHITE)).to_html(false), "seats": cm.last_seats.get(pid, 0), "me": pm.members_of(pid).has(mm.owner_id)})
	var f := FileAccess.open(OS.get_user_data_dir() + "/gf_dump.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"nodes": out, "parties": parties}, " "))
	f.close()
	quit()

func _walk(node: Node, out: Array) -> void:
	if node is CanvasItem and not (node as CanvasItem).is_visible_in_tree():
		return
	if node is Control:
		var c := node as Control
		var r := c.get_global_rect()
		if r.size.x > 0.5 and r.size.y > 0.5:
			var e := {"path": str(c.get_path()).trim_prefix("/root/"), "cls": c.get_class(), "rect": [snappedf(r.position.x, 0.1), snappedf(r.position.y, 0.1), snappedf(r.size.x, 0.1), snappedf(r.size.y, 0.1)]}
			var script: Script = c.get_script()
			if script != null:
				e["script"] = script.resource_path.get_file()
			var mod := _mod(c)
			if mod != Color.WHITE:
				e["mod"] = mod.to_html(true)
			if c.clip_contents:
				e["clip"] = true
			if c.z_index != 0:
				e["z"] = c.z_index
			if c is Label:
				var l := c as Label
				e["text"] = l.text
				e["fs"] = c.get_theme_font_size("font_size")
				e["font"] = _font(c.get_theme_font("font"))
				e["color"] = c.get_theme_color("font_color").to_html(true)
				e["ha"] = l.horizontal_alignment
				e["va"] = l.vertical_alignment
				e["upper"] = l.uppercase
				e["ls"] = c.get_theme_constant("line_spacing")
				var lsb := c.get_theme_stylebox("normal")
				if lsb != null and not (lsb is StyleBoxEmpty):
					e["sb"] = _sb(lsb)
				var oc := c.get_theme_color("font_outline_color")
				var os := c.get_theme_constant("outline_size")
				if os > 0 and oc.a > 0:
					e["outline"] = [os, oc.to_html(true)]
			elif c is RichTextLabel:
				var rt := c as RichTextLabel
				e["text"] = rt.text
				e["fs"] = c.get_theme_font_size("normal_font_size")
				e["font"] = _font(c.get_theme_font("normal_font"))
				e["bfont"] = _font(c.get_theme_font("bold_font"))
				e["color"] = c.get_theme_color("default_color").to_html(true)
			elif c is Button:
				var b := c as Button
				e["text"] = b.text
				e["fs"] = c.get_theme_font_size("font_size")
				e["font"] = _font(c.get_theme_font("font"))
				var state := "normal"
				var fc := "font_color"
				var ic := "icon_normal_color"
				if b.disabled:
					state = "disabled"; fc = "font_disabled_color"; ic = "icon_disabled_color"
				elif b.button_pressed:
					state = "pressed"; fc = "font_pressed_color"; ic = "icon_pressed_color"
				e["state"] = state
				e["color"] = c.get_theme_color(fc).to_html(true)
				e["sb"] = _sb(c.get_theme_stylebox(state))
				e["ha"] = b.alignment
				if b.icon != null:
					e["icon"] = _tex(b.icon)
					e["icon_color"] = c.get_theme_color(ic).to_html(true)
					e["icon_max"] = c.get_theme_constant("icon_max_width")
					e["hsep"] = c.get_theme_constant("h_separation")
					e["ia"] = b.icon_alignment
				e["pad"] = [c.get_theme_stylebox(state).content_margin_left, c.get_theme_stylebox(state).content_margin_right] if c.get_theme_stylebox(state) != null else [0, 0]
			elif c is TextureRect:
				var t := c as TextureRect
				if t.texture != null:
					e["tex"] = _tex(t.texture)
					e["tex_size"] = [t.texture.get_width(), t.texture.get_height()]
				e["stretch"] = t.stretch_mode
				e["flip"] = [t.flip_h, t.flip_v]
			elif c is ColorRect:
				e["color"] = (c as ColorRect).color.to_html(true)
			elif c is PanelContainer or c is Panel:
				e["sb"] = _sb(c.get_theme_stylebox("panel"))
			elif c is ProgressBar:
				e["sb"] = _sb(c.get_theme_stylebox("background"))
				e["fill"] = _sb(c.get_theme_stylebox("fill"))
				e["ratio"] = (c as ProgressBar).ratio
			out.append(e)
	for child in node.get_children():
		_walk(child, out)

func _mod(c: CanvasItem) -> Color:
	var m := c.self_modulate
	var n: Node = c
	while n != null and n is CanvasItem:
		m *= (n as CanvasItem).modulate
		n = n.get_parent()
	return m

func _font(f: Font) -> String:
	if f == null:
		return ""
	if f.resource_path != "":
		return f.resource_path.get_file()
	if f is FontVariation and (f as FontVariation).base_font != null:
		var fv := f as FontVariation
		return "%s@%s" % [fv.base_font.resource_path.get_file(), str(fv.variation_opentype)]
	return f.get_class()

func _tex(t: Texture2D) -> String:
	if t.resource_path != "":
		return t.resource_path.get_file()
	for key in SvgRaster._live:
		if SvgRaster._live[key]["tex"] == t:
			return str(key)
	return "?%dx%d" % [t.get_width(), t.get_height()]

func _sb(sb: StyleBox) -> Dictionary:
	if sb == null:
		return {}
	var d := {"cls": sb.get_class(), "m": [sb.content_margin_left, sb.content_margin_top, sb.content_margin_right, sb.content_margin_bottom]}
	if sb is StyleBoxFlat:
		var f := sb as StyleBoxFlat
		d["bg"] = f.bg_color.to_html(true)
		d["draw_center"] = f.draw_center
		d["r"] = [f.corner_radius_top_left, f.corner_radius_top_right, f.corner_radius_bottom_right, f.corner_radius_bottom_left]
		d["bw"] = [f.border_width_left, f.border_width_top, f.border_width_right, f.border_width_bottom]
		d["bc"] = f.border_color.to_html(true)
		d["exp"] = [f.expand_margin_left, f.expand_margin_top, f.expand_margin_right, f.expand_margin_bottom]
		if f.shadow_size > 0 and f.shadow_color.a > 0:
			d["shadow"] = [f.shadow_size, f.shadow_offset.x, f.shadow_offset.y, f.shadow_color.to_html(true)]
	elif sb is BoardBox:
		var b := sb as BoardBox
		d["cls"] = "BoardBox"
		d["bg"] = b.fill.to_html(true) if b.draw_fill else "00000000"
		d["r"] = [b.radius_tl, b.radius_tr, b.radius_br, b.radius_bl]
		var lips := []
		for lip in b.lips:
			lips.append([float(lip[0]), (lip[1] as Color).to_html(true)])
		d["lips"] = lips
		var rings := []
		for ring in b.rings:
			rings.append([float(ring[0]), float(ring[1]), (ring[2] as Color).to_html(true)])
		d["rings"] = rings
		d["oy"] = b.offset_y
		if b.shadow_color.a > 0 and b.shadow_size > 0:
			d["shadow"] = [b.shadow_size, b.shadow_offset.x, b.shadow_offset.y, b.shadow_color.to_html(true)]
		if b.dot_radius > 0:
			d["dot"] = [b.dot_radius, b.dot_pos.x, b.dot_pos.y, b.dot_color.to_html(true)]
	return d
