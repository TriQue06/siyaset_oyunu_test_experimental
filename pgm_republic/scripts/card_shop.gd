class_name CardShop
extends Control
## KART PAZARI (0.0.349): tek ortak ekran. Çizgili tentenin altında ahşap
## tezgâh; solda kartlar NADİRLİK satırlarında (Yaygın, Nadir, Destansı,
## Efsanevi alt alta, her satırın fiyatı solunda), sağda paketler. Kartlar ve
## paketler hafif gölgeli, sağa / sola yatık durur; üstüne gelince doğrulup
## kalkar. Karta ya da pakete tıklamak satın alır; alınan ele uçar. Paketler
## ele kapalı girer, elden açılır (bkz. PackOpener). Yalnız paketten çıkan
## kartlar soluk ve "PAKETTEN" etiketli. Kurallar CardManager'da
## (shop_cards / shop_price / buy_card).

signal closed
signal toast_requested(text: String)

const DESIGN := Vector2(1160, 650)
const CARD := Vector2(72, 94)
const PACK := Vector2(64, 96)
## Konsept A: kartlar düz durur (yatıklık yok).
const TILTS := [0.0]
const RED := Color("d93636")
const CREAM := Color("fff6e0")
const WOOD := Color("c9905c")
const WOOD_DARK := Color("a8693a")
const WOOD_EDGE := Color("7d4a26")
const SHELF := Color(0.35, 0.18, 0.06, 0.22)

## Alınan kartın uçacağı yer (oyun ekranı verir).
var hand_rect: Callable = func() -> Rect2: return Rect2(Vector2(16, 560), Vector2(500, 130))

var _s := 1.0
var _stall: Control
var _purse: Label
var _slots: HBoxContainer
## card_type -> {"card", "tilt", "tag", "price", "sold", "group"}
var _wares: Dictionary = {}
var _key := ""
var _wait := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 120
	var dim := ColorRect.new()
	dim.color = Color(0.114, 0.169, 0.31, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			close())
	var view := get_viewport_rect().size
	_s = clampf(minf(view.x / 1280.0, view.y / 720.0), 0.55, 2.0)
	_stall = Control.new()
	_stall.size = DESIGN * _s
	_stall.position = ((view - _stall.size) * 0.5 + Vector2(0, 5.0 * _s)).round()
	_stall.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_stall)
	_build()
	_build_wares()
	# Açılış: hafifçe büyüyerek belirir (sade ve hızlı).
	_stall.pivot_offset = _stall.size * 0.5
	_stall.scale = Vector2(0.94, 0.94)
	_stall.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_stall, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_stall, "modulate:a", 1.0, 0.14)

func close() -> void:
	closed.emit()
	queue_free()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

func _px(v: float) -> float:
	return v * _s

func _build() -> void:
	# KONSEPT A PENCERE: beyaz (r26), altında 10 px düz lacivert gölge.
	var window := Panel.new()
	var box := BoardBox.new()
	box.fill = UiTheme.PANEL
	box.set_radius(_px(26))
	box.lips = [[_px(10), UiTheme.DROP]]
	window.add_theme_stylebox_override("panel", box)
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	window.size = _stall.size
	_stall.add_child(window)
	# Başlık satırı: ad · cüzdan çipi · kart yerleri · paket yerleri.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", int(_px(22)))
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.position = Vector2(_px(28), _px(22))
	_stall.add_child(head)
	var title := _label(L.t("KART PAZARI"), 26, UiTheme.INK, true)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	var purse_box := PanelContainer.new()
	var purse_style := UiSkin.flat(UiTheme.ROW, int(_px(14)))
	purse_style.content_margin_left = _px(14)
	purse_style.content_margin_right = _px(16)
	purse_style.content_margin_top = _px(8)
	purse_style.content_margin_bottom = _px(8)
	purse_box.add_theme_stylebox_override("panel", purse_style)
	purse_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var purse_row := HBoxContainer.new()
	purse_row.add_theme_constant_override("separation", int(_px(10)))
	purse_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	purse_box.add_child(purse_row)
	purse_row.add_child(UiIcons.rect("wallet", _px(20), UiTheme.INK))
	_purse = _label("", 19, UiTheme.MONEY, true)
	purse_row.add_child(_purse)
	head.add_child(purse_box)
	_slots = HBoxContainer.new()
	_slots.add_theme_constant_override("separation", int(_px(4)))
	_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_slots)
	# Kapat: kırmızı yuvarlak kare, beyaz çarpı.
	var close_button := Button.new()
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(_px(46), _px(46))
	UiSkin.skin_color_button(close_button, UiTheme.RED)
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var cb := close_button.get_theme_stylebox(state) as BoardBox
		if cb != null:
			cb.set_radius(_px(14))
			cb.set_content_margin_all(0)
	close_button.icon = UiIcons.texture("x", int(_px(48)), 3.0)
	close_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	close_button.add_theme_constant_override("icon_max_width", int(_px(24)))
	close_button.pressed.connect(close)
	_stall.add_child(close_button)
	close_button.position = Vector2(_stall.size.x - _px(72), _px(24))
	# Yenile yok (oyunda pazar sırayla yenilenir); paket sütununun altı boş kalır.

func _label(text: String, size_px: float, color: Color, display: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTheme.mono(true) if display else UiTheme.body_black())
	label.add_theme_font_size_override("font_size", int(_px(size_px)))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

## Küçük iz renkli çip (simge ve / veya yazı).
func _chip(icon_name: String, text: String) -> Control:
	var chip := PanelContainer.new()
	var st := UiSkin.flat(UiTheme.SLOT, int(_px(6)))
	st.content_margin_left = _px(6)
	st.content_margin_right = _px(6)
	st.content_margin_top = _px(2)
	st.content_margin_bottom = _px(2)
	chip.add_theme_stylebox_override("panel", st)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(_px(3)))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)
	if icon_name != "":
		row.add_child(UiIcons.rect(icon_name, _px(12), UiTheme.TEXT_MUTED))
	if text != "":
		row.add_child(_label(text, 11, UiTheme.TEXT_MUTED, false))
	return chip

## Bütün tezgâh: nadirlik satırları + paket sütunu (satılan kartlar değişince
## yeniden kurulur).
func _build_wares() -> void:
	for child in _stall.get_children():
		if child.has_meta("ware"):
			_stall.remove_child(child)
			child.queue_free()
	_wares.clear()
	var me := multiplayer.get_unique_id()
	var sold := CardManager.shop_cards(me)
	# --- Kartlar: nadirlik satırları (konsept A .srow: açık mavi, r14) ---
	var row_h := _px(118)
	var gap := _px(12)
	var top := _px(92)
	var left := _px(26)
	var shelf_w := _px(750)
	for tier in CardPresets.RARITY_POOLS.size():
		var y := top + tier * (row_h + gap)
		var color: Color = CardPresets.RARITY_COLORS[tier]
		var shelf := Panel.new()
		shelf.set_meta("ware", true)
		shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shelf.add_theme_stylebox_override("panel", UiSkin.flat(UiTheme.ROW, int(_px(14))))
		shelf.position = Vector2(left, y)
		shelf.size = Vector2(shelf_w, row_h)
		_stall.add_child(shelf)
		# Satır başlığı: nadirlik adı (renginde) ve tek kart fiyatı.
		var head := VBoxContainer.new()
		head.set_meta("ware", true)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_theme_constant_override("separation", 0)
		head.position = Vector2(left + _px(14), y + row_h * 0.5 - _px(26))
		head.add_child(_label(L.t(String(CardPresets.RARITY_NAMES[tier])).to_upper(), 15, color, true))
		head.add_child(_label(GameRules.amount(float(CardPresets.RARITY_PRICES[tier])), 20, UiTheme.INK, true))
		_stall.add_child(head)
		var pool: Array = CardPresets.RARITY_POOLS[tier]
		for i in pool.size():
			var card_type := String(pool[i])
			var pos := Vector2(left + _px(150) + i * _px(106), y + _px(8))
			_ware(card_type, pos, CARD * _s, 0.0, sold.has(card_type))
	# --- Paketler (konsept A: aynı satır tarzı; paket · ad · fiyat · çipler) ---
	var pack_left := left + shelf_w + _px(18)
	var pack_w := _stall.size.x - pack_left - _px(26)
	for i in CardPresets.PACK_ORDER.size():
		var pack_id := String(CardPresets.PACK_ORDER[i])
		var pack: Dictionary = CardPresets.PACKS[pack_id]
		var y := top + i * (row_h + gap)
		var bay := Panel.new()
		bay.set_meta("ware", true)
		bay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bay.add_theme_stylebox_override("panel", UiSkin.flat(UiTheme.ROW, int(_px(14))))
		bay.position = Vector2(pack_left, y)
		bay.size = Vector2(pack_w, row_h)
		_stall.add_child(bay)
		_ware(pack_id, Vector2(pack_left + _px(14), y + _px(10)), PACK * _s, 0.0, true)
		var info := VBoxContainer.new()
		info.set_meta("ware", true)
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_theme_constant_override("separation", int(_px(2)))
		info.position = Vector2(pack_left + _px(94), y + _px(20))
		var pack_title := L.t(String(pack["title"])).to_upper().replace(L.t("PAKET").to_upper(), "").strip_edges()
		info.add_child(_label(pack_title, 15, UiTheme.INK, true))
		info.add_child(_label(GameRules.amount(float(pack["price"])), 20, UiTheme.INK, true))
		var chips := HBoxContainer.new()
		chips.add_theme_constant_override("separation", int(_px(6)))
		chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var slots: Array = pack["slots"]
		chips.add_child(_chip("cards", str(slots.size())))
		chips.add_child(_chip("", L.t("+%50")))
		chips.add_child(_chip("lock", ""))
		info.add_child(chips)
		_stall.add_child(info)
	_key = ",".join(PackedStringArray(sold))
	_refresh()

## Tek mal: gölge + yatık kart; üstüne gelince doğrulup kalkar, tıklayınca alınır.
func _ware(card_type: String, pos: Vector2, size_px: Vector2, tilt: float, sold: bool) -> void:
	var group := Control.new()
	group.set_meta("ware", true)
	group.position = pos
	group.size = size_px
	group.mouse_filter = Control.MOUSE_FILTER_STOP
	group.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	group.pivot_offset = size_px * Vector2(0.5, 1.0)
	group.rotation_degrees = tilt
	# Hafif gölge (kartın altında kalır; kart kalkınca gölge yerinde durur).
	# Paketin gölgesi kendi silüetinden (şeffaf zeminli görsel).
	if CardPresets.PACKS.has(card_type):
		var silhouette := TextureRect.new()
		silhouette.texture = CardPresets.get_card_texture(card_type)
		silhouette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		silhouette.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		silhouette.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		silhouette.modulate = Color(0.114, 0.169, 0.31, 0.2)
		silhouette.visible = false  # vektör paket kendi gölgesini çizer
		silhouette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		silhouette.position = Vector2(0, _px(5))
		silhouette.size = size_px
		group.add_child(silhouette)
	var shadow := Panel.new()
	shadow.visible = false
	var shadow_style := StyleBoxFlat.new()
	shadow_style.bg_color = Color(0, 0, 0, 0.22)
	shadow_style.set_corner_radius_all(int(_px(9)))
	shadow_style.shadow_color = Color(0, 0, 0, 0.18)
	shadow_style.shadow_size = int(_px(7))
	shadow.add_theme_stylebox_override("panel", shadow_style)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.position = Vector2(_px(4), _px(6))
	shadow.size = size_px
	group.add_child(shadow)
	var card := CollectorCard.make(card_type, size_px)
	card.pivot_offset = size_px * Vector2(0.5, 1.0)
	group.add_child(card)
	if CardPresets.PACKS.has(card_type):
		group.tooltip_text = CardPresets.pack_details(card_type)
	else:
		group.tooltip_text = CardPresets.card_title(card_type) + "\n" + CardPresets.card_description(card_type).split(char(10))[0]
	# Fiyat / durum etiketi kartın altına asılı.
	var tag := PanelContainer.new()
	# Konsept A .pr: beyaz etiket (r7), lacivert kalın yazı.
	var tag_style := StyleBoxFlat.new()
	tag_style.bg_color = UiTheme.PANEL
	tag_style.set_corner_radius_all(int(_px(7)))
	tag_style.anti_aliasing = true
	tag_style.content_margin_left = _px(7)
	tag_style.content_margin_right = _px(7)
	tag_style.content_margin_top = _px(1)
	tag_style.content_margin_bottom = _px(2)
	tag.add_theme_stylebox_override("panel", tag_style)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var price := _label("", 11, UiTheme.INK, false)
	price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.add_child(price)
	# Kartın kendi katmanları hazır olunca en üste eklenir.
	card.ready.connect(func(): card.add_child(tag), CONNECT_ONE_SHOT)
	group.mouse_entered.connect(func(): _lift(card, group, true, tilt))
	group.mouse_exited.connect(func(): _lift(card, group, false, tilt))
	group.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_buy(card_type, card))
	_stall.add_child(group)
	_wares[card_type] = {"card": card, "group": group, "tag": tag, "price": price, "sold": sold, "size": size_px}

func _lift(card: Control, group: Control, up: bool, tilt: float) -> void:
	var tw := card.create_tween().set_parallel(true)
	tw.tween_property(card, "position:y", -_px(6) if up else 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", Vector2(1.04, 1.04) if up else Vector2.ONE, 0.12)
	tw.tween_property(group, "rotation_degrees", 0.0 if up else tilt, 0.12)
	group.z_index = 3 if up else 0

func _buy(card_type: String, card: Control) -> void:
	var me := multiplayer.get_unique_id()
	if not CardPresets.PACKS.has(card_type) and not CardManager.shop_cards(me).has(card_type):
		toast_requested.emit(L.t("Bu kart pazarda tek satılmaz; paketlerden çıkar."))
		return
	var reason := CardManager.buy_block_reason(me, card_type)
	if reason != "":
		toast_requested.emit(reason)
		return
	_fly(card)
	CardManager.buy_card(card_type)
	_refresh()

## Alınan kartın / paketin kopyası küçülerek ele uçar (0,3 sn).
func _fly(card: Control) -> void:
	var ghost := CollectorCard.make(String(card.get("card_type")), card.size)
	ghost.z_index = 5
	add_child(ghost)
	ghost.global_position = card.global_position
	ghost.pivot_offset = Vector2.ZERO
	var target := hand_rect.call() as Rect2
	var dest := target.position + target.size * 0.5 - card.size * 0.25
	var tw := ghost.create_tween().set_parallel(true)
	tw.tween_property(ghost, "global_position", dest, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(ghost, "scale", Vector2(0.5, 0.5), 0.3)
	tw.tween_property(ghost, "modulate:a", 0.0, 0.3).set_delay(0.12)
	tw.chain().tween_callback(ghost.queue_free)

func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.2
	var key := ",".join(PackedStringArray(CardManager.shop_cards(multiplayer.get_unique_id())))
	if key != _key:
		_build_wares()
	else:
		_refresh()

func _refresh() -> void:
	var me := multiplayer.get_unique_id()
	_purse.text = GameRules.amount(CardManager.funds_of(me))
	# 0.0.356: 7 kart yeri, ardından ayrı 3 paket yeri (paketler kart yeri yemez).
	# Konsept A: kart simgesi + altın dolu / beyaz boş yerler; paket simgesi + lacivert.
	var hand := CardManager.card_count(me)
	var packs := CardManager.pack_count(me)
	var total_slots := CardManager.MAX_HAND_SIZE + CardManager.MAX_PACKS
	if _slots.get_meta("built", -1) != total_slots:
		_slots.set_meta("built", total_slots)
		for child in _slots.get_children():
			_slots.remove_child(child)
			child.queue_free()
		for k in total_slots:
			if k == 0 or k == CardManager.MAX_HAND_SIZE:
				if k > 0:
					var gap := Control.new()
					gap.custom_minimum_size = Vector2(_px(14), 0)
					gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
					_slots.add_child(gap)
				_slots.add_child(UiIcons.rect("pack" if k > 0 else "cards", _px(18), UiTheme.INK))
			var slot := Panel.new()
			slot.custom_minimum_size = Vector2(_px(20), _px(26))
			slot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			slot.mouse_filter = Control.MOUSE_FILTER_PASS
			_slots.add_child(slot)
	var k := 0
	for child in _slots.get_children():
		var slot := child as Panel
		if slot == null:
			continue
		var is_pack_slot := k >= CardManager.MAX_HAND_SIZE
		var used := (k - CardManager.MAX_HAND_SIZE < packs) if is_pack_slot else (k < hand)
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(int(_px(5)))
		style.anti_aliasing = true
		if used:
			style.bg_color = UiTheme.INK if is_pack_slot else UiTheme.GOLD
		else:
			style.bg_color = UiTheme.PANEL
			style.border_color = UiTheme.EDGE
			style.set_border_width_all(int(maxf(1.0, _px(2))))
		slot.add_theme_stylebox_override("panel", style)
		slot.tooltip_text = L.t("Paket yeri") if is_pack_slot else L.t("Kart yeri")
		k += 1
	var cards_full := hand >= CardManager.MAX_HAND_SIZE
	var packs_full := packs >= CardManager.MAX_PACKS
	for card_type in _wares.keys():
		var ware: Dictionary = _wares[card_type]
		var card := ware["card"] as Control
		var tag := ware["tag"] as PanelContainer
		var price_label := ware["price"] as Label
		var size_px: Vector2 = ware["size"]
		if not bool(ware["sold"]):
			price_label.text = L.t("PAKET")
			card.modulate = Color.WHITE
		else:
			var price := CardManager.shop_price(String(card_type))
			var ok := CardManager.can_buy_card(me, String(card_type))
			var full := packs_full if CardManager.is_pack(String(card_type)) else cards_full
			price_label.text = (L.t("PAKET YERİ DOLU") if CardManager.is_pack(String(card_type)) else L.t("EL DOLU")) if full 				else L.t("AL · %s") % GameRules.amount(price)
			price_label.add_theme_color_override("font_color", UiTheme.INK if ok else UiTheme.TEXT_MUTED)
			card.modulate = Color.WHITE if CardManager.funds_of(me) + 0.001 >= price else Color(0.75, 0.75, 0.75)
		tag.reset_size()
		tag.position = Vector2((size_px.x - tag.size.x) * 0.5, size_px.y - 2.0)
