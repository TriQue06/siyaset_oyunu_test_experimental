class_name UiTheme
extends RefCounted
## ARAYÜZÜN TEK KAYNAĞI (0.0.381 · KONSEPT A "ŞEKER", konseptler/arayuz_2d_konseptleri_2.html).
##
## Renk, yazı boyutu, boşluk, kenar kalınlığı: hepsi burada. Hiçbir ekran kendi
## rengini ya da punto değerini uydurmaz; hepsi buradan okur. Tarzı değiştirmek
## için TEK dosya düzenlenir.
##
## TARZ: tamamen düz (2D). Gök mavisi zemin, beyaz yuvarlak paneller, açık
## mavi satırlar, lacivert mürekkep; düğmeler tombul ve altlarında düz, yarı
## saydam lacivert gölge şeridi. Ahşap, çuha, kabartma, parlama yok. Yazı
## Baloo 2. Ölçüler konseptte 1280x720 = tasarım birimi; eski d(px) çağrıları
## 1920 px'lik eski konsepte göredir.

# --- RENKLER ---------------------------------------------------------------
## Ekran zemini: yeşil çuha masa.
static var BG := Color("CFE9FF")
static var FELT_LIGHT := Color("CFE9FF")
static var FELT_DARK := Color("CFE9FF")
## Mürekkep: koyu yazı, dış çizgi, koyu yazı zemini.
static var INK := Color("1D2B4F")
## Karton: panel dolgusu ve tonları.
static var PANEL := Color("FFFFFF")
## Pasif sekme / ikincil düğme / çip zemini.
static var PANEL_LIGHT := Color("E8F0FB")
## Panel içindeki kart/satır zemini.
static var PANEL_DARK := Color("F1F7FF")
## Oyuk (ilerleme çubuğu zemini, yazı kutusu).
static var SLOT := Color("E2EBF8")
## Karton kalınlığı (panellerin altındaki kenar).
static var EDGE := Color("C9D6EA")
static var EDGE_DARK := Color("9FB0CC")
## Panel çerçevesi (çift ince çizgi).
static var TEAL := Color("1D2B4F")
static var TEAL_DARK := Color("16223F")
static var TEAL_DEEP := Color("0F1830")
## İç kartların kalınlığı.
static var CARD_LIP := Color("D8E3F3")
## Ahşap üstündeki yazının gölgesi.
static var WOOD_SHADOW := Color("00000000")
## Kasa yeşili.
static var MONEY := Color("1FAE64")
## Kriz kırmızısı.
const CRISIS := Color("F04B55")
const CRISIS_DARK := Color("B3262F")
## Ahşap (üst bant, alt masa).
static var WOOD := Color("CFE9FF")
static var WOOD_LIGHT := Color("CFE9FF")
static var WOOD_DARK := Color("CFE9FF")
static var WOOD_TEXT := Color("1D2B4F")
static var WOOD_TEXT_MUTED := Color("6F7FA3")

## Yazı (karton üstünde).
static var TEXT := Color("1D2B4F")
static var TEXT_MUTED := Color("6F7FA3")
static var TEXT_MUTED2 := Color("5D6D92")
## Pasif sekme yazısı.
static var TAB_TEXT := Color("6F7FA3")
static var TEXT_DIM := Color("A3B0C9")
const TEXT_ON_GOLD := Color("5A3D00")
## Renkli düğme / koyu zemin üstündeki yazı.
const ON_COLOR := Color("FFFFFF")
## Başlık ve vurgu yazısı (karton üstünde okunur).
static var HEAD := Color("1D2B4F")
## Panel bölüm başlığı (konsept .sh: küçük, soluk, büyük harf).
static var MUTED_HEAD := Color("6F7FA3")
## Düğme altı düz gölge (konsept: 0 5px 0 rgba(29,43,79,.25)).
static var DROP := Color(0.114, 0.169, 0.31, 0.25)
## Açık mavi satır / ikincil yüzey.
static var ROW := Color("F1F7FF")
## Pasif düğme gövdesi ve yazısı.
static var OFF := Color("D6DEEA")
static var OFF_TEXT := Color("8A97B5")


## Harita ve özel tonlar (koyu modda değişir).
static var SEA := Color("9FD3FF")
static var LAND := Color("C9D9EE")
static var LAND_SIDE := Color("6FA9DA")
## İller arası sınır / kıyı çizgisi.
static var MAP_LINE := Color("FFFFFF")
## Lacivert (INK) dolgunun üstündeki yazı (koyu modda INK açık renk olur).
static var INK_TEXT := Color("FFFFFF")
## Çekimser / pasif gri-mavi.
static var ABSTAIN := Color("C9D3E6")
## Yumuşak altın (HÜK etiketi, kabine sekmesi).
static var SOFT_GOLD := Color("FFE7A6")
static var SOFT_GOLD_TEXT := Color("5A3D00")
## Isı haritasında boş (renksiz) il tonu.
static var MAP_BLANK := Color("F7F7F2")

# --- KOYU MOD ---------------------------------------------------------------
## Konsept C "Gece" tonları, A'nın her nötr rengine birebir karşılık. Vurgu
## renkleri (parti, altın, yeşil, kırmızı...) iki modda aynıdır.
static var DARK := false
const _LIGHT := {"BG": "CFE9FF", "FELT_LIGHT": "CFE9FF", "FELT_DARK": "CFE9FF", "INK": "1D2B4F", "PANEL": "FFFFFF", "PANEL_LIGHT": "E8F0FB", "PANEL_DARK": "F1F7FF", "SLOT": "E2EBF8", "EDGE": "C9D6EA", "EDGE_DARK": "9FB0CC", "TEAL": "1D2B4F", "TEAL_DARK": "16223F", "TEAL_DEEP": "0F1830", "CARD_LIP": "D8E3F3", "MONEY": "1FAE64", "WOOD": "CFE9FF", "WOOD_LIGHT": "CFE9FF", "WOOD_DARK": "CFE9FF", "WOOD_TEXT": "1D2B4F", "WOOD_TEXT_MUTED": "6F7FA3", "TEXT": "1D2B4F", "TEXT_MUTED": "6F7FA3", "TEXT_MUTED2": "5D6D92", "TAB_TEXT": "6F7FA3", "TEXT_DIM": "A3B0C9", "HEAD": "1D2B4F", "MUTED_HEAD": "6F7FA3", "ROW": "F1F7FF", "OFF": "D6DEEA", "OFF_TEXT": "8A97B5", "NEUTRAL": "6F7FA3", "SEA": "9FD3FF", "LAND": "C9D9EE", "LAND_SIDE": "6FA9DA", "MAP_LINE": "FFFFFF", "INK_TEXT": "FFFFFF", "ABSTAIN": "C9D3E6", "SOFT_GOLD": "FFE7A6", "SOFT_GOLD_TEXT": "5A3D00", "MAP_BLANK": "F7F7F2"}
const _DARK := {"BG": "10142E", "FELT_LIGHT": "10142E", "FELT_DARK": "10142E", "INK": "E8ECFF", "PANEL": "1B2148", "PANEL_LIGHT": "232A57", "PANEL_DARK": "232A57", "SLOT": "2D3567", "EDGE": "3A4380", "EDGE_DARK": "4A5394", "TEAL": "E8ECFF", "TEAL_DARK": "C9D0F5", "TEAL_DEEP": "FFFFFF", "CARD_LIP": "2D3567", "MONEY": "3EE08F", "WOOD": "10142E", "WOOD_LIGHT": "10142E", "WOOD_DARK": "10142E", "WOOD_TEXT": "E8ECFF", "WOOD_TEXT_MUTED": "8D96C9", "TEXT": "E8ECFF", "TEXT_MUTED": "8D96C9", "TEXT_MUTED2": "A3ABD6", "TAB_TEXT": "8D96C9", "TEXT_DIM": "5A6399", "HEAD": "E8ECFF", "MUTED_HEAD": "8D96C9", "ROW": "232A57", "OFF": "2D3567", "OFF_TEXT": "5A6399", "NEUTRAL": "8D96C9", "SEA": "141A3D", "LAND": "2D3567", "LAND_SIDE": "0B0E24", "MAP_LINE": "10142E", "INK_TEXT": "10142E", "ABSTAIN": "4A5394", "SOFT_GOLD": "5A4A1E", "SOFT_GOLD_TEXT": "FFE7A6", "MAP_BLANK": "2D3567"}

static func set_dark(on: bool) -> void:
	DARK = on
	var palette: Dictionary = _DARK if on else _LIGHT
	for key in palette:
		set_color(String(key), Color(String(palette[key])))
	DROP = Color(0, 0, 0, 0.35) if on else Color(0.114, 0.169, 0.31, 0.25)

## Statik değişkene adla yazar (GDScript'te sınıf değişkenine dinamik erişim).
static func set_color(key: String, value: Color) -> void:
	match key:
		"BG": BG = value
		"FELT_LIGHT": FELT_LIGHT = value
		"FELT_DARK": FELT_DARK = value
		"INK": INK = value
		"PANEL": PANEL = value
		"PANEL_LIGHT": PANEL_LIGHT = value
		"PANEL_DARK": PANEL_DARK = value
		"SLOT": SLOT = value
		"EDGE": EDGE = value
		"EDGE_DARK": EDGE_DARK = value
		"TEAL": TEAL = value
		"TEAL_DARK": TEAL_DARK = value
		"TEAL_DEEP": TEAL_DEEP = value
		"CARD_LIP": CARD_LIP = value
		"MONEY": MONEY = value
		"WOOD": WOOD = value
		"WOOD_LIGHT": WOOD_LIGHT = value
		"WOOD_DARK": WOOD_DARK = value
		"WOOD_TEXT": WOOD_TEXT = value
		"WOOD_TEXT_MUTED": WOOD_TEXT_MUTED = value
		"TEXT": TEXT = value
		"TEXT_MUTED": TEXT_MUTED = value
		"TEXT_MUTED2": TEXT_MUTED2 = value
		"TAB_TEXT": TAB_TEXT = value
		"TEXT_DIM": TEXT_DIM = value
		"HEAD": HEAD = value
		"MUTED_HEAD": MUTED_HEAD = value
		"ROW": ROW = value
		"OFF": OFF = value
		"OFF_TEXT": OFF_TEXT = value
		"NEUTRAL": NEUTRAL = value
		"SEA": SEA = value
		"LAND": LAND = value
		"LAND_SIDE": LAND_SIDE = value
		"MAP_LINE": MAP_LINE = value
		"INK_TEXT": INK_TEXT = value
		"ABSTAIN": ABSTAIN = value
		"SOFT_GOLD": SOFT_GOLD = value
		"SOFT_GOLD_TEXT": SOFT_GOLD_TEXT = value
		"MAP_BLANK": MAP_BLANK = value

## Vurgular (dolgular).
const GOLD := Color("FFC53D")
const GOLD_DIM := Color("E0A10F")
const GREEN := Color("21B36B")
const GREEN_DARK := Color("1A9A5A")
const RED := Color("FF5D5D")
const RED_DARK := Color("E04444")
const BLUE := Color("4C8DFF")
const PURPLE := Color("A46BFF")

## Anlam renkleri (puan, oy, uyarı).
const POSITIVE := GREEN_DARK
const NEGATIVE := RED
static var NEUTRAL := TEXT_MUTED

# --- ÖLÇÜLER ---------------------------------------------------------------
## Çerçeve çizgisi kalınlığı.
const BORDER := 2
## Köşe yuvarlaklığı: panel / düğme / küçük parça.
const RADIUS_PANEL := 26
const RADIUS := 14
const RADIUS_S := 10
## Karton kalınlığı: panel ve düğmelerin altındaki koyu şerit.
const THICK_PANEL := 7
const THICK := 6
const THICK_S := 3

## Boşluk basamakları — aralara elle sayı yazılmaz, bunlar kullanılır.
const GAP_XS := 4
const GAP_S := 8
const GAP_M := 14
const GAP_L := 20
const GAP_XL := 28

## İç kenar boşlukları.
const PAD_S := 8
const PAD_M := 14
const PAD_L := 18

## Dokunma hedefi alt sınırı (tablet).
const TOUCH_MIN := 44

# --- YAZI ------------------------------------------------------------------
## Başlık yazısı (Nunito, çok kalın): başlıklar, rakamlar, düğmeler. Gövde (Nunito):
## varsayılan yazı tipi. İkisi de Türkçe harflerin tamamını içerir.
const FONT_MONO := "res://assets/fonts/display.tres"
const FONT_MONO_BOLD := "res://assets/fonts/display_bold.tres"
const FONT_MONO_REGULAR := "res://assets/fonts/body_bold.tres"
const FONT_BODY := "res://assets/fonts/body.tres"

## Punto basamakları.
const FS_HUGE := 42   # seçim gecesi rakamı, yıl
const FS_TITLE := 28  # ekran başlığı
const FS_HEAD := 20   # panel başlığı, buton
const FS_BODY := 16   # normal metin
const FS_SMALL := 14  # ikincil metin
const FS_TINY := 12   # etiket, ipucu

## Başlık yazı tipi (adı eski: önceden monospace idi).
static func mono(bold: bool = false) -> Font:
	return load(FONT_MONO_BOLD if bold else FONT_MONO) as Font

static func mono_regular() -> Font:
	return load(FONT_MONO_REGULAR) as Font

static func body() -> Font:
	return load(FONT_BODY) as Font

## Nunito 900 (konseptteki en kalın gövde yazısı: süre, kasa etiketi).
static func body_black() -> Font:
	return load("res://assets/fonts/body_black.tres") as Font

# --- YARDIMCILAR -----------------------------------------------------------

## Konseptin HTML pikselini (1920 genişlik) tasarım birimine çevirir.
static func d(html_px: float) -> float:
	return html_px / 1.5

## Konsept puntosu (HTML px) -> oyun puntosu.
static func fs(html_px: float) -> int:
	return int(round(html_px / 1.5))

## Panel başlığı: başlık yazısı, deniz yeşili, büyük harf.
## Başlık paneli ZORLA GENİŞLETMEZ: sığmazsa satır kaydırır.
static func section_label(text: String, color: Color = TEXT_MUTED) -> Label:
	var label := Label.new()
	label.text = text.to_upper()
	label.add_theme_font_override("font", mono(true))
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", MUTED_HEAD if color.is_equal_approx(HEAD) else color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 1.0
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label

## Başlık yazısıyla etiket (rakamlar, başlıklar).
static func mono_label(text: String, size: int = FS_HEAD, color: Color = TEXT, bold: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", mono(bold))
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

## Gövde metni (varsayılan yazı tipi, okunaklı).
static func body_label(text: String, size: int = FS_BODY, color: Color = TEXT) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label

## Kartın solunda parti renginde dikey şerit (yuvarlak uçlu). PanelContainer
## çocuklarını kendi alanına yaydığı için şerit KUTUNUN İÇİNE eklenir.
static func stripe(color: Color, width: int = 6) -> Control:
	var bar := UiSkin.color_surface(color)
	bar.custom_minimum_size.x = width
	bar.size_flags_vertical = Control.SIZE_FILL
	return bar

## İki bölümü ayıran ince, yuvarlak uçlu çizgi (HSeparator yerine).
static func rule(color: Color = PANEL_LIGHT) -> Control:
	var line := UiSkin.color_surface(color)
	line.custom_minimum_size.y = BORDER
	return line
