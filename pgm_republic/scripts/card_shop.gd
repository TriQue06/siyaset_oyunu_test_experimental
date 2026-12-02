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
const CARD := Vector2(78, 114)
const PACK := Vector2(92, 134)
const TILTS := [-4.0, 3.0, -2.5, 4.0, -3.0, 2.0]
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
	dim.color = Color(0.04, 0.08, 0.06, 0.6)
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
	_stall.position = ((view - _stall.size) * 0.5 + Vector2(0, 14.0 * _s)).round()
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
	# Tezgâh gövdesi (ahşap, alt kalınlık + gölge).
	var counter := Panel.new()
	var box := BoardBox.new()
	box.fill = WOOD
	box.fill_bottom = WOOD_DARK
	box.set_radius(_px(18))
	box.highlight_size = _px(4)
	box.highlight_color = Color(1, 1, 1, 0.18)
	box.lips = [[_px(10), WOOD_EDGE]]
	box.shadow_color = Color(0, 0, 0, 0.4)
	box.shadow_offset = Vector2(0, _px(20))
	box.shadow_size = _px(16)
	counter.add_theme_stylebox_override("panel", box)
	counter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counter.position = Vector2(0, _px(70))
	counter.size = Vector2(_stall.size.x, _stall.size.y - _px(70))
	_stall.add_child(counter)
	# Tente: kırmızı / krem çizgiler, altta dalgalı saçak.
	var awning := Control.new()
	awning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	awning.position = Vector2(-_px(14), 0)
	awning.size = Vector2(_stall.size.x + _px(28), _px(96))
	awning.draw.connect(func():
		var stripes := 13
		var w := awning.size.x / float(stripes)
		var h := _px(60)
		awning.draw_rect(Rect2(Vector2(0, h - _px(4)), Vector2(awning.size.x, _px(10))), Color(0, 0, 0, 0.18))
		for k in stripes:
			var c := RED if k % 2 == 0 else CREAM
			awning.draw_rect(Rect2(Vector2(k * w, 0), Vector2(w + 1.0, h)), c)
			# Saçak: basık yarım daire (tezgâhın içeriğine sarkmaz).
			awning.draw_set_transform(Vector2(k * w + w * 0.5, h), 0.0, Vector2(1.0, 0.3))
			awning.draw_circle(Vector2.ZERO, w * 0.5, c)
			awning.draw_set_transform(Vector2.ZERO)
		awning.draw_rect(Rect2(Vector2.ZERO, Vector2(awning.size.x, _px(8))), Color(1, 1, 1, 0.25)))
	_stall.add_child(awning)
	# Tabela.
	var sign := PanelContainer.new()
	var sign_box := BoardBox.new()
	sign_box.fill = Color("b5743f")
	sign_box.fill_bottom = WOOD_DARK
	sign_box.set_radius(_px(12))
	sign_box.lips = [[_px(5), WOOD_EDGE]]
	sign_box.shadow_color = Color(0, 0, 0, 0.3)
	sign_box.shadow_offset = Vector2(0, _px(6))
	sign_box.shadow_size = _px(6)
	sign_box.content_margin_left = _px(26)
	sign_box.content_margin_right = _px(26)
	sign_box.content_margin_top = _px(8)
	sign_box.content_margin_bottom = _px(12)
	sign.add_theme_stylebox_override("panel", sign_box)
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sign.add_child(_label(L.t("KART PAZARI"), 30, CREAM, true))
	_stall.add_child(sign)
	sign.reset_size()
	sign.position = Vector2((_stall.size.x - sign.get_combined_minimum_size().x) * 0.5, -_px(30))
	# Üst şerit: solda parti kasası, sağda eldeki yerler.
	var purse_box := PanelContainer.new()
	var purse_style := BoardBox.new()
	purse_style.fill = UiTheme.PANEL
	purse_style.set_radius(_px(12))
	purse_style.rings = [[0.0, _px(2), Color("e3d5b0")]]
	purse_style.lips = [[_px(4), Color("c9b689")]]
	purse_style.content_margin_left = _px(14)
	purse_style.content_margin_right = _px(16)
	purse_style.content_margin_top = _px(3)
	purse_style.content_margin_bottom = _px(5)
	purse_box.add_theme_stylebox_override("panel", purse_style)
	purse_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var purse_row := HBoxContainer.new()
	purse_row.add_theme_constant_override("separation", int(_px(10)))
	purse_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	purse_box.add_child(purse_row)
	var purse_title := _label(L.t("PARTİ KASASI"), 12, UiTheme.TEXT_MUTED, false)
	purse_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	purse_row.add_child(purse_title)
	_purse = _label("", 22, UiTheme.GREEN_DARK, true)
	purse_row.add_child(_purse)
	_stall.add_child(purse_box)
	purse_box.position = Vector2(_px(28), _px(86))
	var hand_box := HBoxContainer.new()
	hand_box.add_theme_constant_override("separation", int(_px(8)))
	hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hand_title := _label(L.t("ELİN"), 13, CREAM, true)
	hand_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hand_box.add_child(hand_title)
	_slots = HBoxContainer.new()
	_slots.add_theme_constant_override("separation", int(_px(6)))
	_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hand_box.add_child(_slots)
	_stall.add_child(hand_box)
	hand_box.position = Vector2(_px(330), _px(92))
	# Kapat.
	var close_button := Button.new()
	close_button.text = "X"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(_px(44), _px(44))
	close_button.add_theme_font_override("font", UiTheme.mono(true))
	close_button.add_theme_font_size_override("font_size", int(_px(20)))
	UiSkin.skin_color_button(close_button, RED)
	close_button.add_theme_color_override("font_color", Color.WHITE)
	close_button.pressed.connect(close)
	_stall.add_child(close_button)
	close_button.position = Vector2(_stall.size.x - _px(30), _px(52))

func _label(text: String, size_px: float, color: Color, display: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTheme.mono(true) if display else UiTheme.mono_regular())
	label.add_theme_font_size_override("font_size", int(_px(size_px)))
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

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
	# --- Kartlar: nadirlik satırları ---
	var row_h := _px(124)
	var top := _px(140)
	var left := _px(24)
	var shelf_w := _px(770)
	for tier in CardPresets.RARITY_POOLS.size():
		var y := top + tier * row_h
		var color: Color = CardPresets.RARITY_COLORS[tier]
		var shelf := Control.new()
		shelf.set_meta("ware", true)
		shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shelf.position = Vector2(left, y)
		shelf.size = Vector2(shelf_w, row_h - _px(8))
		shelf.draw.connect(func():
			var r := Rect2(Vector2.ZERO, shelf.size)
			var sb := StyleBoxFlat.new()
			sb.bg_color = SHELF
			sb.set_corner_radius_all(int(_px(12)))
			shelf.draw_style_box(sb, r)
			var edge := StyleBoxFlat.new()
			edge.bg_color = color
			edge.corner_radius_top_left = int(_px(12))
			edge.corner_radius_bottom_left = int(_px(12))
			shelf.draw_style_box(edge, Rect2(Vector2.ZERO, Vector2(_px(8), shelf.size.y)))
			# Raf tahtası: kartların oturduğu ince çizgi.
			shelf.draw_rect(Rect2(Vector2(_px(150), shelf.size.y - _px(10)), Vector2(shelf.size.x - _px(166), _px(4))), Color(0.3, 0.15, 0.05, 0.35)))
		_stall.add_child(shelf)
		# Satır başlığı: nadirlik adı ve tek kart fiyatı.
		var head := VBoxContainer.new()
		head.set_meta("ware", true)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_theme_constant_override("separation", int(_px(2)))
		head.position = Vector2(left + _px(22), y + _px(20))
		head.add_child(_label(L.t(String(CardPresets.RARITY_NAMES[tier])).to_upper(), 19, color.lightened(0.55), true))
		head.add_child(_label(Economy.money_full(float(CardPresets.RARITY_PRICES[tier])), 22, CREAM, true))
		head.add_child(_label(L.t("kart başı"), 11, Color(CREAM, 0.75), false))
		_stall.add_child(head)
		var pool: Array = CardPresets.RARITY_POOLS[tier]
		for i in pool.size():
			var card_type := String(pool[i])
			var pos := Vector2(left + _px(170) + i * _px(196), y + _px(2))
			var tilt := float(TILTS[(tier * 3 + i) % TILTS.size()])
			_ware(card_type, pos, CARD * _s, tilt, sold.has(card_type))
	# --- Paketler ---
	var pack_left := left + shelf_w + _px(20)
	var pack_w := _stall.size.x - pack_left - _px(24)
	var pack_title := _label(L.t("PAKETLER"), 20, CREAM, true)
	pack_title.set_meta("ware", true)
	pack_title.position = Vector2(pack_left + _px(6), _px(98))
	_stall.add_child(pack_title)
	var pack_h := _px(165)
	for i in CardPresets.PACK_ORDER.size():
		var pack_id := String(CardPresets.PACK_ORDER[i])
		var pack: Dictionary = CardPresets.PACKS[pack_id]
		var y := top + i * pack_h
		var bay := Control.new()
		bay.set_meta("ware", true)
		bay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bay.position = Vector2(pack_left, y)
		bay.size = Vector2(pack_w, pack_h - _px(10))
		var pack_color: Color = pack["color"]
		bay.draw.connect(func():
			var sb := StyleBoxFlat.new()
			sb.bg_color = SHELF
			sb.set_corner_radius_all(int(_px(12)))
			bay.draw_style_box(sb, Rect2(Vector2.ZERO, bay.size))
			var edge := StyleBoxFlat.new()
			edge.bg_color = pack_color
			edge.corner_radius_top_right = int(_px(12))
			edge.corner_radius_bottom_right = int(_px(12))
			bay.draw_style_box(edge, Rect2(Vector2(bay.size.x - _px(8), 0), Vector2(_px(8), bay.size.y))))
		_stall.add_child(bay)
		_ware(pack_id, Vector2(pack_left + _px(14), y + _px(8)), PACK * _s, -3.5 if i % 2 == 0 else 3.5, true)
		var info := VBoxContainer.new()
		info.set_meta("ware", true)
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_theme_constant_override("separation", int(_px(2)))
		info.position = Vector2(pack_left + _px(124), y + _px(12))
		info.custom_minimum_size = Vector2(pack_w - _px(140), 0)
		info.add_child(_label(L.t(String(pack["title"])).to_upper(), 17, pack_color.lightened(0.6), true))
		var price := _label(Economy.money_full(float(pack["price"])), 22, CREAM, true)
		info.add_child(price)
		var slots: Array = pack["slots"]
		var odds := _label(L.t("%d kart + %%50 bonus kart") % slots.size(), 12, Color(CREAM, 0.85), false)
		info.add_child(odds)
		var hint := _label(L.t("Ele kapalı girer, istediğinde aç."), 11, Color(CREAM, 0.7), false)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size = Vector2(pack_w - _px(140), 0)
		info.add_child(hint)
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
		silhouette.modulate = Color(0, 0, 0, 0.32)
		silhouette.mouse_filter = Control.MOUSE_FILTER_IGNORE
		silhouette.position = Vector2(_px(5), _px(7))
		silhouette.size = size_px
		group.add_child(silhouette)
	var shadow := Panel.new()
	shadow.visible = not CardPresets.PACKS.has(card_type)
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
	var tag_style := StyleBoxFlat.new()
	tag_style.bg_color = CREAM
	tag_style.set_corner_radius_all(int(_px(7)))
	tag_style.shadow_color = Color(0, 0, 0, 0.22)
	tag_style.shadow_offset = Vector2(0, _px(2))
	tag_style.shadow_size = int(_px(2))
	tag_style.content_margin_left = _px(8)
	tag_style.content_margin_right = _px(8)
	tag_style.content_margin_top = _px(1)
	tag_style.content_margin_bottom = _px(2)
	tag.add_theme_stylebox_override("panel", tag_style)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var price := _label("", 13, UiTheme.INK, true)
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
	tw.tween_property(card, "position:y", -_px(10) if up else 0.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(card, "scale", Vector2(1.07, 1.07) if up else Vector2.ONE, 0.12)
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
	_purse.text = Economy.money_full(CardManager.funds_of(me))
	# 0.0.356: 7 kart yeri, ardından ayrı 3 paket yeri (paketler kart yeri yemez).
	var hand := CardManager.card_count(me)
	var packs := CardManager.pack_count(me)
	var total_slots := CardManager.MAX_HAND_SIZE + CardManager.MAX_PACKS
	if _slots.get_child_count() != total_slots:
		for child in _slots.get_children():
			_slots.remove_child(child)
			child.queue_free()
		for k in total_slots:
			var slot := Panel.new()
			var is_pack_slot := k >= CardManager.MAX_HAND_SIZE
			slot.custom_minimum_size = Vector2(_px(24) if is_pack_slot else _px(20), _px(28))
			slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if k == CardManager.MAX_HAND_SIZE:
				var gap := Control.new()
				gap.custom_minimum_size = Vector2(_px(10), 0)
				gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_slots.add_child(gap)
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
		if used:
			style.bg_color = UiTheme.TEAL if is_pack_slot else UiTheme.GOLD
		else:
			style.bg_color = Color(0, 0, 0, 0.12)
			style.border_color = Color(CREAM, 0.55)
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
			price_label.text = L.t("PAKETTEN")
			card.modulate = Color(0.62, 0.6, 0.58)
		else:
			var price := CardManager.shop_price(String(card_type))
			var ok := CardManager.can_buy_card(me, String(card_type))
			var full := packs_full if CardManager.is_pack(String(card_type)) else cards_full
			price_label.text = (L.t("PAKET YERİ DOLU") if CardManager.is_pack(String(card_type)) else L.t("EL DOLU")) if full 				else L.t("AL · %s") % Economy.money_full(price)
			price_label.add_theme_color_override("font_color", UiTheme.GREEN_DARK if ok else UiTheme.TEXT_MUTED)
			card.modulate = Color.WHITE if CardManager.funds_of(me) + 0.001 >= price else Color(0.75, 0.75, 0.75)
		tag.reset_size()
		tag.position = Vector2((size_px.x - tag.size.x) * 0.5, size_px.y - tag.size.y * 0.45)
