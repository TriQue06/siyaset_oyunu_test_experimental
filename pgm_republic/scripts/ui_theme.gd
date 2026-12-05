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
const BG := Color("CFE9FF")
const FELT_LIGHT := Color("CFE9FF")
const FELT_DARK := Color("CFE9FF")
## Mürekkep: koyu yazı, dış çizgi, koyu yazı zemini.
const INK := Color("1D2B4F")
## Karton: panel dolgusu ve tonları.
const PANEL := Color("FFFFFF")
## Pasif sekme / ikincil düğme / çip zemini.
const PANEL_LIGHT := Color("E8F0FB")
## Panel içindeki kart/satır zemini.
const PANEL_DARK := Color("F1F7FF")
## Oyuk (ilerleme çubuğu zemini, yazı kutusu).
const SLOT := Color("E2EBF8")
## Karton kalınlığı (panellerin altındaki kenar).
const EDGE := Color("C9D6EA")
const EDGE_DARK := Color("9FB0CC")
## Panel çerçevesi (çift ince çizgi).
const TEAL := Color("1D2B4F")
const TEAL_DARK := Color("16223F")
const TEAL_DEEP := Color("0F1830")
## İç kartların kalınlığı.
const CARD_LIP := Color("D8E3F3")
## Ahşap üstündeki yazının gölgesi.
const WOOD_SHADOW := Color("00000000")
## Kasa yeşili.
const MONEY := Color("1FAE64")
## Kriz kırmızısı.
const CRISIS := Color("F04B55")
const CRISIS_DARK := Color("B3262F")
## Ahşap (üst bant, alt masa).
const WOOD := Color("CFE9FF")
const WOOD_LIGHT := Color("CFE9FF")
const WOOD_DARK := Color("CFE9FF")
const WOOD_TEXT := Color("1D2B4F")
const WOOD_TEXT_MUTED := Color("6F7FA3")

## Yazı (karton üstünde).
const TEXT := Color("1D2B4F")
const TEXT_MUTED := Color("6F7FA3")
const TEXT_MUTED2 := Color("5D6D92")
## Pasif sekme yazısı.
const TAB_TEXT := Color("6F7FA3")
const TEXT_DIM := Color("A3B0C9")
const TEXT_ON_GOLD := Color("5A3D00")
## Renkli düğme / koyu zemin üstündeki yazı.
const ON_COLOR := Color("FFFFFF")
## Başlık ve vurgu yazısı (karton üstünde okunur).
const HEAD := Color("1D2B4F")
## Panel bölüm başlığı (konsept .sh: küçük, soluk, büyük harf).
const MUTED_HEAD := Color("6F7FA3")
## Düğme altı düz gölge (konsept: 0 5px 0 rgba(29,43,79,.25)).
const DROP := Color(0.114, 0.169, 0.31, 0.25)
## Açık mavi satır / ikincil yüzey.
const ROW := Color("F1F7FF")
## Pasif düğme gövdesi ve yazısı.
const OFF := Color("D6DEEA")
const OFF_TEXT := Color("8A97B5")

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
const NEUTRAL := TEXT_MUTED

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
