extends Control
## Oyun ekranı: harita + sağdaki oyuncu paneli + kart destesi/el sistemi.
##
## Tur akışı: CardManager.turn_order'daki (oyun başında rastgele belirlenmiş)
## sıradaki oyuncu deste butonuna basıp kart çeker (fade animasyonuyla ekran
## ortasından elinin ortasına yerleşir), sonra elindeki kartlardan birini
## seçip oynar (HERKESİN ekranında görünen, ortada "puf" olup kaybolan bir
## animasyon), sıra bir sonraki oyuncuya geçer. Üstte geçici bir tur
## göstergesi var (kalıcı görseli kullanıcı sonra ekleyecek).

## Ekranın üst kısmı (harita + oyuncu şeridi + deste); geri kalanı BottomArea
## (parlamento diyagramı + oy oranı paneli) — bkz. GameScreen.tscn'deki
## BottomArea.anchor_top = 0.62 ile birebir eşleşmeli.
const TOP_AREA_HEIGHT_RATIO := 0.54
const MAP_FILL_RATIO := 0.98
## Sağ sütun: üstte parti logoları, altta deste + Pas Geç + sıra göstergesi.
## GameScreen.tscn'deki PlayerPanel/DeckButton/PassButton/TurnIndicator
## offset'leri bu genişliğe göre ayarlı.
## YENİ DÜZEN (üst parti şeridi): üstte bütün partilerin plaketleri, solda
## meclis, sağda oyun bilgisi/hükümet/log, altta benim bandım (kartlar,
## hamleler, para, Turu Bitir), ortada harita.
const RIGHT_COLUMN_WIDTH := 320.0
const TOP_STRIP_HEIGHT := 64.0
## "MECLİS SALONU" DÜZENİ (1280x720 tasarım ızgarası; ekran boyutuna ölçeklenir):
##   üst parti şeridi · ortada harita (sol altında meclis rozeti) · sağda
##   sekmeli inceleme sütunu · altta "benim masam" (kartlar, hamleler, para, bitir).
const DESIGN := Vector2(1280, 720)
## "HABER STÜDYOSU" (0.0.153): üstte canlı yayın bandı · solda skor tablosu
## (VEKİL / PUAN) · ortada harita · sağda sekmeli stüdyo masası (HÜKÜMET
## sekmesinde meclis diyagramı) · altta Meclis Salonu'nun masası.
const R_BAND := Rect2(0, 0, 1280, 64)
## SİMETRİ (0.0.250): bütün boşluklar 16 (kenarlar, sütunlar arası, bant ile
## paneller arası, paneller ile masa arası, masanın alt kenarı). Ekranda da
## eşit kalırlar: bkz. _r (boşluklar tek ölçekle, paneller kalan yeri doldurur).
const GAP := 16.0
## Boşluğun ekrandaki boyu (tasarım birimi): 0.0.251'de 16'dan 12'ye; kazanılan
## yeri paneller (en çok harita) alır.
const GAP_SCREEN := 16.0
## 0.0.265: paneller karton kalınlığı kadar (≈6) kısa; görünen boşluk bandın
## altında ve masanın üstünde eşit kalır.
## 0.0.382 (konsept A + D "Sade Harita" sentezi): deniz bütün ekranı kaplar,
## harita ortada çerçevesiz; solda yalnız parti pulları (pul + vekil sayısı),
## sağda yüzen beyaz sütun, sağ altta yuvarlak simge düğmeleri ve büyük
## Turu Bitir dairesi, kasanın hapı sütunun altında.
## 0.0.383 (konsept G "Yüzen Ada" + F'nin sol paneli, konseptler/
## arayuz_ortalama_konseptleri.html ?solo=GF): solda beyaz parti paneli
## (pul · ad · vekil), ortada bütün ekran deniz üstünde harita ve yüzen
## sekme hapı, sağda beyaz sütun, altta tek beyaz rıhtım (el, onay · meclis ·
## hazine şeridi, kasa, etiketli yuvarlak hamleler, büyük Turu Bitir).
## Ölçüler konseptle birebir (1280x720 = tasarım birimi).
const R_BOARD := Rect2(16, 72, 236, 432)
const R_BOARD_WIDE := Rect2(16, 72, 236, 432)
const R_MAP := Rect2(264, 72, 716, 432)
const R_SIDE := Rect2(992, 72, 272, 432)
const R_DESK := Rect2(16, 520, 1248, 184)
const R_HAND := Rect2(36, 558, 410, 128)
const R_ACTIONS := Rect2(560, 532, 680, 168)
const R_FUNDS := Rect2(460, 548, 360, 112)
## Panellerin iç boşluğu (konsept .pnl padding 12).
const PANEL_PAD := 12.0
## Stüdyo masasındaki meclis yuvasının yüksekliği (oylamada büyür).
const PARL_SLOT_HEIGHT := 144.0
## Sağ üstte Menü düğmesi: şerit oraya kadar uzanmaz.
const MENU_RESERVE := 140.0
## Alt bantta kartların, hamlelerin ve sağdaki kontrollerin payı.
const BAND_HAND_RATIO := 0.40
const BAND_ACTIONS_RATIO := 0.33
## EVRENSEL PARTİ TABLOSU: üstteki üç sekme ve her sekmenin sayı sütunları.
## Sütun başlıkları tablonun ilk satırında görünür, satırlarda tekrar etmez.
const PLAYER_TAB_TITLES := ["VEKİL", "PUAN"]
const PLAYER_TAB_TOOLTIPS := [
	"Partilerin vekil sayısı ve son seçimdeki oy oranı",
	"Siyasetçilerin puanı ve partilerinin vekil sayısı",
]
## Her sekme için [başlık, genişlik] sütunları (soldan sağa, sağa yaslı).
const PLAYER_TAB_COLUMNS := [
	[["KASA", 58.0]],
	[["OY", 56.0], ["VEKİL", 50.0]],
	[["VEKİL", 46.0], ["PUAN", 44.0]],
]
## Sekme yüksekliği (konsept: 44 px).
const PLAYER_TAB_HEIGHT := 32.0
## Sütun başlığı satırının yüksekliği ve iki satırlık kartın alt sınırı.
const PLAYER_HEADER_HEIGHT := 20.0
## Alt haznede meclisin (sol) aldığı pay; kalan sağ kısım el kartlarına.
## Alt haznenin (parlamento + hamleler) kullandığı genişlik payı. Kalanı
## el kartlarına gider. Hazne içeriğinden dar kalırsa HBox taşar; bu yüzden
## ChamberSplit yalnızca sağa büyüyecek şekilde ayarlıdır (bkz. sahne).
## KART BARI: ekranın en altında, TAM GENİŞLİKTE duran kart şeridi. Kartlar
## burada yan yana (bitişik değil) dizilir. Diğer her şey bunun üstünde kalır.
const CARD_BAR_HEIGHT := 192.0
const CARD_BAR_PADDING := 8.0
## Kartın barda görünen ÜST kısmı. Kalanı ekranın altında bekler; fare
## üstüne gelince (ya da dokunulup seçilince) kart bu kadar yukarı kalkıp
## tamamen görünür.
## Haritanın altındaki katman düğmelerine (Vekiller/Teşkilat/Güç) ayrılan yer.
const LAYER_BAR_RESERVE := 40.0
const AVATAR_SEPARATION := 6.0
const AVATAR_SIZE := 56.0
## Parti logoları (çerçeve dahil) party_badge.gd'de; sol paneller government_hud.gd'de.
const AVATAR_ICON_PIXEL_SIZE := 144
## Soldaki tam boy bilgi panelinin genişliği — GameScreen.tscn'deki
## LeftPanel.offset_right ile birebir eşleşmeli.
const LEFT_PANEL_WIDTH := 16.0
const BADGE_ICON_PIXEL_SIZE := 64

# Kartlar 72x96 piksel native boyutta; Nearest filtre ile piksel-sanat
# görünümü bozulmasın diye tam sayı katıyla büyütülüyor.
## Kartlar kart barında TAMAMEN görünür: eskiden 2 kat büyüktüler ve yarıları
## ekranın altından taşıyordu.
const CARD_DISPLAY_SCALE := 4.0 / 3.0
const CARD_DISPLAY_SIZE := Vector2(72, 96) * CARD_DISPLAY_SCALE
const CARD_LIFT := -14.0
const CARD_HOVER_LIFT_SPEED := 12.0
const HAND_CARD_SEPARATION := 8
## Fare bu kadar kaydırılırsa tık değil SÜRÜKLEME başlar.
const TAP_MAX_MOVE_PX := 10.0
## Oylamada parlamento koltuklarının ve profil etiketlerinin rengi.
const VOTE_COLORS := {1: UiTheme.GREEN, 0: Color("C9D3E6"), -1: UiTheme.RED}

## HARİTA KATMANLARI: ülkenin dört ayrı görünümü; butonlarla
## geçilir, harita yan yana dizilmiş sayfalar gibi yana kayar.
##   SEATS        : son seçim (il kazananları + vekil daireleri)
##   ORGANIZATION : teşkilat seviyem (0 beyaz → en üst seviyede parti rengi)
##   STRENGTH     : tüm faktörlerle (ilin seçmen profili, bütün partilerin gücü) şimdi
##                  seçim olsa bu ilde durumum; her ilde, ilk turdan itibaren
##   GROUPS       : seçilen SEÇMEN GRUBUNUN illerdeki yoğunluğu (soluk = az,
##                  grubun renginde koyu = çok); 8 grup simgesiyle seçilir.
const MAP_UNKNOWN_COLOR := Color(0.62, 0.62, 0.64)
const MAP_LAYER_FADE_DURATION := 0.16
## Olay logundan odaklanma: yakınlaşma, bekleme (parıltı) ve dönüş süreleri.
const FOCUS_MOVE := 0.3
const FOCUS_HOLD := 0.9
const FOCUS_ZOOM := 2.2
## Güç haritasında bu kadar il puanı en koyu renge denk gelir.
const STRENGTH_STOPS := [Color(0.42, 0.04, 0.05), Color(0.88, 0.2, 0.14), Color(0.96, 0.84, 0.24), Color(0.36, 0.76, 0.3), Color(0.04, 0.36, 0.13)]
const MAP_BLANK_COLOR := Color(0.97, 0.97, 0.95)
## Teşkilat hamlesinden sonra haritanın teşkilat katmanında kaldığı süre.
const SHADOW_OFFSET := Vector2(4, 5)
static var SHADOW_COLOR := Color(UiTheme.INK.r, UiTheme.INK.g, UiTheme.INK.b, 0.6)

const DRAW_FLY_DURATION := 0.16   # deste -> ekran ortası (hızlı)
const DRAW_SETTLE_DURATION := 0.16  # ekran ortası -> el'deki yeni yeri
const DRAW_HOLD_DURATION := 0.10
const PLAY_FLY_DURATION := 0.22   # el/avatar -> ekran ortası
const PLAY_POP_DURATION := 0.18   # ortada küçülüp "puf" kaybolma

@onready var map_holder: Node2D = %MapHolder
## Kartı sürükleyip bırakınca atmaya yarayan çöp kutusu.
## Anayasa paketi: oyuncunun seçtiği baraj ve seçim aralığı.
var _constitution_threshold: float = 0.0
var _constitution_interval: float = GameRules.DEFAULT_ELECTION_INTERVAL
var _constitution_threshold_label: Label
var _constitution_province_seats := 0
var _constitution_national_seats := 0
var _constitution_province_label: Label
var _constitution_national_label: Label
var _constitution_interval_label: Label
var _constitution_button: Button
var _constitution_method: String = "dhondt"
var _constitution_method_label: Label

var _constitution_info: Label
@onready var pass_button: Button = %PassButton
@onready var player_panel_list: GridContainer = %PlayerPanelList
@onready var player_tabs: HBoxContainer = %PlayerTabs
@onready var actions_vbox: VBoxContainer = %ActionsVBox
@onready var hand_container: HBoxContainer = %HandContainer
@onready var hand_area: Control = %HandArea
@onready var turn_indicator: PanelContainer = %TurnIndicator
@onready var turn_indicator_label: Label = %TurnIndicatorLabel
@onready var turn_indicator_badge_slot: Control = %TurnIndicatorBadgeSlot
@onready var hover_tooltip: Control = %HoverTooltip
@onready var hover_tooltip_image: TextureRect = %HoverTooltipImage
@onready var parliament_diagram: ParliamentDiagram = %ParliamentDiagram
@onready var game_settings_label: Label = %GameSettingsLabel
@onready var bottom_area: Control = %BottomArea
@onready var vote_yes_button: Button = %VoteYesButton
@onready var vote_no_button: Button = %VoteNoButton
@onready var proposal_label: Label = %ProposalLabel
## DÜZ Panel (PanelContainer değil): içeriği ne kadar büyürse büyüsün
## genişliği 260'ta SABİT kalsın, parlamento diyagramının üstüne binmesin.
@onready var left_panel: Panel = %LeftPanel
@onready var government_vbox: VBoxContainer = %GovernmentVBox

## Hedef seçmeyi bekleyen "vekil çalma" kartının el içindeki sırası (-1 = yok).
var _pending_target_hand_index: int = -1
## Seçim sonucu animasyonuna geçilirken true olur; hükümet kurma ekranına
## erken atlamayı engeller (bkz. _on_election_completed).
var _leaving_for_results: bool = false
var _waiting_overlay: Control
var _waiting_label: Label
var _waiting_badge_slot: CenterContainer
var _waiting_badge_holder: int = -2

## Profil kartı açık olan parti (-1 = kapalı). Dokununca açılır/kapanır.
var _profile_peer_id: int = -1
## Seçili (kalkmış, açıklaması görünen) el kartı; -1 = yok.
var _selected_hand_index: int = -1
## Hedef seçerken ilk dokunuşla seçilen il (ikinci dokunuş onaylar).
var _selected_province: String = ""
var _hand_holders: Array = [] # Array[Control], hover-kaldirma animasyonu icin (her biri bir kartin "holder"i)
var _hovered_province_id: String = ""
# province_id -> Color (kazanan partinin rengi) — hover'dan çıkınca buna dönülür.
var _province_base_colors: Dictionary = {}
## Son seçimde illeri kazanan partilerin renkleri (Vekiller katmanı).
var _seat_layer_colors: Dictionary = {}
## Harita renk geçişi (bkz. HARİTA GÖRÜNÜMÜ).
var _map_clip: Control
var _map_layer_tween: Tween
## HEDEF YARDIMCISI (0.0.334): harita köşesindeki düğme, pencere, şeritler.
var _target_button: Button
var _target_panel: PanelContainer
var _target_backdrop: ColorRect
var _target_rev := -1
var _game_over_overlay: Control
## Sol paneldeki canlı olay logu ve harita odak animasyonu.
var _event_log: EventLogPanel
var _focus_tween: Tween
var _map_fit_scale: float = 1.0
## Sayaç yazıları sadece gösterilen saniye değişince yenilensin diye.
var _last_countdown_key: int = -1
## Sağ sütundaki oyuncu kartlarının o anki yüksekliği (sütuna sığacak kadar).
var _avatar_height: float = 64.0
## Açık olan parti tablosu sekmesi (0 sıra/para, 1 seçim, 2 durum).
var _player_tab: int = 0
var _player_tab_buttons: Array = []
## İl seçmeyi bekleyen kartın (miting/yatırım) el içindeki sırası (-1 = yok).
var _pending_province_hand_index: int = -1
var _province_panel: ProvincePanel
## SOL PANEL DİNAMİK: il menüsü ve oyuncu profili, hükümet/log bölümünün
## yerine sol panelde açılır; ✕ ile kapanınca hükümet ve log geri gelir.
var _left_dock: Panel
var _profile_scroll: ScrollContainer
## Profil panelinde gösterilen parti (aynı parti tazelenirken kaydırma korunur).
var _profile_scroll_peer: int = -1
## Hedef seçme modundayken üstte görünen yönerge ("... sağ tık: iptal").
var _target_hint: Label
## Eldeki bir kartın üstüne gelince çıkan açıklama kutusu.
var _abstain_button: Button
## Sürüklenen kart (el içindeki sırası; -1 = sürükleme yok) ve imleci izleyen kopyası.
## Sürükleme sırasında el yeniden kurulmak istendi mi (bırakınca kurulur).
## Para levhasının ilk konumu (yerleşimde R_FUNDS'a oturtulur).
const FUNDS_PLATE_LEFT := -(RIGHT_COLUMN_WIDTH - 16.0)
const FUNDS_PLATE_HEIGHT := 44.0
const FUNDS_PLATE_TOP := -(CARD_BAR_HEIGHT + 12.0) - FUNDS_PLATE_HEIGHT
const FUNDS_ICON_SIZE := 34.0
## Parlamento diyagramının köşesinde duran "teklifi veren parti" rozeti.
var _proposer_chip: PanelContainer
var _proposer_row: HBoxContainer
## Kart barının zemini (ekranın altındaki tam genişlik şeridi).
var _card_bar_panel: Control
var _funds_plate: PanelContainer
var _funds_box: HBoxContainer
var _funds_label: Label
## Hamle ızgarası: artık parlamento diyagramının SAĞINDAKİ panelde, iki
## sütunlu. Butonlar paneli paylaşır, bu yüzden asgari ölçü küçük tutulur.
## 5 sütun (0.0.181, YARDIM eklendi): (392 - 4 × 8) / 5.
const ACTION_BUTTON_WIDTH := 72.0
## HAMLE VE MECLİS DÜĞMESİ RENKLERİ (0.0.215): parti kurma ekranındaki paletten.
const ACTION_COLOR_MITING := Color("F2132A")    # kırmızı
const ACTION_COLOR_AID := Color("FF5D8F")       # pembe-kırmızı (konsept A kalp)
const ACTION_COLOR_ORG := Color("2569CF")       # koyu mavi
const ACTION_COLOR_INVEST := Color("31C440")    # yeşil
const ACTION_COLOR_LAW := Color("A46BFF")       # mor (konsept A MECLİS)
const ACTION_COLOR_CENSURE := Color("A6325A")   # bordo
const ACTION_COLOR_EARLY := Color("F0A824")     # sarı-turuncu
const ACTION_COLOR_DRAW := Color("FFAA22")      # turuncu (konsept A KART PAZARI)
const ACTION_COLOR_PASS := UiTheme.GREEN        # yeşil (konsept A TURU BİTİR)
## Konsept A .vb: EVET yeşil, ÇEKİMSER gri-mavi (lacivert yazı), HAYIR kırmızı.
const VOTE_COLOR_YES := UiTheme.GREEN
const VOTE_COLOR_ABSTAIN := Color("C9D3E6")
const VOTE_COLOR_NO := UiTheme.RED
const ACTION_BUTTON_HEIGHT := 76.0
const ACTION_BUTTON_GAP := 12
var _action_grid: GridContainer
## Hamle alanındaki düğmeler (İTTİFAK, YARDIM; testler ortak görünümü sınar).
var _action_tab_of: Dictionary = {}
## MECLİS akışının tek giriş düğmesi (0.0.231) ve tur akışı sunumları.
var _parl_button: Button
var _parl_pulse: Tween
var _turn_intro: TurnIntro
## BAŞKANLIK hamlesi (0.0.371): adaylık panelini açar (sıradan bağımsız).
var _pres_button: Button
var _pres_panel: ProtocolScreen
var _parliament_flow: ParliamentFlow
var _province_actions: ProvinceActions
## Miting hamlesi için il seçme modu.
var _pending_miting: bool = false
## MİTİNG ODAĞI (0.0.213): ildeki teşkilat seviyesi kadar grup seçilir.
var _miting_focus: Array = []
var _focus_panel: PanelContainer
var _focus_box: VBoxContainer
var _focus_province := ""
var _pending_early: bool = false
## YARDIM (0.0.260, kongrenin yerinde): afet sürerken tur içinde istendiği kadar.
var _aid_button: Button
## Yatırım hamlesi için il seçme modu.
var _pending_invest: bool = false
## Gensoru: ilk dokunuş onay ister, ikincisi verir.
var _pending_censure: bool = false
var _last_turn_peer: int = -2
## Yasa tasarlama paneli (6 daire) ve karalama hedef menüsü.
var _law_designer: PanelContainer
## YASA SEKMELERİ (0.0.190): GRUP YASASI · VERGİ · ANAYASA; her sekme ayrı sayfa.
enum LawTab { GROUP, TAX, CONSTITUTION }
const LAW_TAB_TITLES := ["GRUP YASASI", "VERGİ", "ANAYASA"]
var _law_tab := LawTab.GROUP
var _law_tab_buttons: Array = []
var _law_pages: Array = []
var _law_tax_box: VBoxContainer
var _law_tax_selected := -1
var _propaganda_menu: PanelContainer
## Teşkilatlanma için il seçme modu (harita teşkilat katmanına geçer).
var _pending_org: bool = false
var _circle_textures: Dictionary = {}
## Para göstergesine dokununca gösterilen kural özeti.
var _funds_rules: String = ""
## Yasa panelinde seçilen dairenin açıklaması (dokununca güncellenir).
var _law_rows: GridContainer
## Yasa panelinde seçili seçmen grubu ("" = seçim yok) ve ayrıntı kutusu.
var _law_group: String = ""
var _law_detail: VBoxContainer
var _law_points_label: Label
## Haritanın sağ üstünde gündem bandı.
var _agenda_banner: PanelContainer
var _agenda_label: Label
## EKONOMİ: sağ sütundaki özet (Hükümet sekmesi) ve Vergi Politikası paneli.
var _economy_panel: EconomyPanel
## HÜKÜMET ONAYI ibresi: meclis diyagramının altında (hükümet varken).
var _approval_gauge: ApprovalGauge
## Kabine toplantısı ekranı (0.0.360; yalnız toplantı sürerken var).
var _cabinet_view: CabinetMeeting
## AFET YARDIMI paneli (YARDIM hamlesi).
var _aid_panel: AidPanel
## EVRENSEL PARTİ LİSTESİ (karalama hedefi...).
var _party_picker: PanelContainer

func _ready() -> void:
	var felt := TableSurface.cover(self)
	felt.set("color", UiTheme.SEA)
	AudioManager.play_game_music()
	map_holder.province_clicked.connect(_on_province_clicked)
	# Parti kurulurken seçilen iki çekirdek grup hedefli başlar. Ekran seçimden /
	# hükümet kurulumundan sonra yeniden açılır: aynı oyunda hedefler korunur.
	var my_party := PartyManager.data_of(multiplayer.get_unique_id())
	TargetHelper.start_game(str([my_party.get("name", ""), my_party.get("core", []), CardManager._province_ids.hash()]),
		my_party.get("core", []))
	_refresh_game_settings_label()
	MultiplayerManager.settings_updated.connect(_refresh_game_settings_label)
	# Anayasa il vekil sayısını değiştirince harita yeniden kurulur ve vekil
	# noktaları silinir (bkz. ProvinceMap._rebuild): yeniden çizilsin.
	GameMap.map_changed.connect(func(): _refresh_map_seat_markers.call_deferred())

	_place_right_column_controls()
	pass_button.pressed.connect(_on_pass_pressed)

	await get_tree().process_frame
	_apply_layout()
	# Tam ekrana geçip çıkınca / pencere yeniden boyutlanınca yerleşimi TEKRAR
	# hesapla. Aksi hâlde anchor'a bağlı elemanlar (oyuncu paneli, deste, kart
	# eli) yeni boyuta göre kendiliğinden kayarken, aşağıda mutlak piksel
	# olarak hesaplanan harita ölçeği/konumu ve alt hazne kenarları ESKİ
	# viewport boyutunda kalıyordu — ikisi birbirinden kopup "UI elemanları
	# bazen birbirine yaklaşıyor/uzaklaşıyor" şikayetine yol açıyordu.
	get_viewport().size_changed.connect(_apply_layout)

	# YATIRIM İSTEKLERİ: vekil pullarının üstünde, ilin ortasında pasta zamanlayıcı.
	var request_markers := InvestRequestMarkers.new()
	request_markers.name = "InvestRequestMarkers"
	map_holder.add_child(request_markers)
	hover_tooltip.hide()
	# Profil, harita katman düğmelerinin (z 5) ve il menüsünün üstünde.
	hover_tooltip.z_index = 120
	PartyManager.parties_updated.connect(_on_parties_updated)
	CardManager.turn_order_updated.connect(_rebuild_player_panel)
	CardManager.turn_changed.connect(_on_turn_changed)
	CardManager.inventories_updated.connect(_rebuild_hand)
	CardManager.pack_opened.connect(_on_pack_opened)
	CardManager.card_drawn.connect(_on_card_drawn)
	CardManager.card_played.connect(_on_card_played)
	_build_event_fx()
	CardManager.event_logged.connect(_pulse_logged_province)
	CardManager.election_completed.connect(_on_election_completed)
	CardManager.runoff_completed.connect(_on_runoff_completed)
	CardManager.round_advanced.connect(_on_round_advanced)
	CardManager.cabinet_changed.connect(_on_cabinet_changed)
	_on_cabinet_changed.call_deferred()
	CardManager.game_over.connect(_on_game_over)
	CardManager.seats_changed.connect(_on_seats_changed)
	GovernmentManager.proposal_resolved.connect(_on_proposal_resolved)
	CardManager.opinion_changed.connect(_on_opinion_changed)
	CardManager.economy_event.connect(_on_economy_event)

	UiSkin.skin_panel(left_panel)
	# Yıl / sonraki seçim / baraj kendi levhasında dursun (ek UI katmanı).
	var info_plate := get_node_or_null("%InfoPlate") as PanelContainer
	if info_plate != null:
		var plate_style := UiSkin.groove()
		plate_style.set_content_margin_all(UiTheme.PAD_S)
		UiSkin.apply_style(info_plate, "panel", plate_style)
	game_settings_label.add_theme_font_override("font", UiTheme.mono())
	game_settings_label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	# Sıra göstergesi de aynı monospace ailede.
	turn_indicator_label.add_theme_font_override("font", UiTheme.mono())
	# Parlamento "tahtası": diyagram ekranın bir iki piksel üstünde duruyormuş
	# gibi kendi zemini ve sert gölgesi olan bir panelin içinde.
	var board := get_node_or_null("%ParliamentBoard") as PanelContainer
	if board != null:
		# Rozetin içinde ayrı bir çerçeve olmasın: diyagram rozet zeminine oturur.
		UiSkin.apply_style(board, "panel", StyleBoxEmpty.new())
	var actions_panel := get_node_or_null("%ActionsPanel") as PanelContainer
	if actions_panel != null:
		UiSkin.skin_panel(actions_panel)
	# Monospace yazı geniş: panelin kendi genişliğini aşmasını engelle.
	# Kalınlık ve gölge panelin dışına taşar: kırpılmasın (içerik kendi kaydırıcısında).
	left_panel.clip_contents = false
	# custom_minimum_size ASGARİ ölçüdür, azami değil: eskiden panel içeriği
	# 260'ı aşınca sağa doğru büyüyüp diyagramın üstüne biniyordu. Artık düz
	# Panel olduğu için genişlik çapalarla sabit; burada bir şey zorlamıyoruz.
	left_panel.custom_minimum_size.x = 0.0
	_build_waiting_overlay()
	_build_event_log()
	_build_target_hint()
	_build_action_buttons()
	_build_player_tabs()
	# Çöp kutusu destenin yanına otursun (yerleşim butonlar kurulduktan sonra).
	_place_right_column_controls()
	_build_law_designer()
	_build_funding_ui()
	_build_agenda_banner()
	_build_propaganda_menu()
	_build_turn_flow_ui()
	vote_yes_button.pressed.connect(_on_vote_pressed.bind(GovernmentManager.VOTE_YES))
	vote_no_button.pressed.connect(_on_vote_pressed.bind(GovernmentManager.VOTE_NO))
	_abstain_button = Button.new()
	# OY DÜĞMELERİ: simge üstte, ad altta; EVET yeşil, ÇEKİMSER sarı, HAYIR
	# kırmızı. DAR SÜTUNDA DA SIĞSIN: üçü satırı eşit paylaşır.
	_style_vote_button(vote_yes_button, L.t("EVET"), "", VOTE_COLOR_YES, "check")
	_style_vote_button(_abstain_button, L.t("ÇEKİMSER"), "", VOTE_COLOR_ABSTAIN, "dash")
	_style_vote_button(vote_no_button, L.t("HAYIR"), "", VOTE_COLOR_NO, "x")
	_abstain_button.pressed.connect(_on_vote_pressed.bind(GovernmentManager.VOTE_ABSTAIN))
	vote_yes_button.get_parent().add_child(_abstain_button)
	vote_yes_button.get_parent().move_child(_abstain_button, vote_yes_button.get_index() + 1)
	GovernmentManager.phase_changed.connect(_on_government_phase_changed)
	GovernmentManager.government_changed.connect(_refresh_government_panel)
	GovernmentManager.proposal_changed.connect(_refresh_vote_ui)
	GovernmentManager.proposal_changed.connect(_on_proposal_changed)
	GovernmentManager.scores_changed.connect(_refresh_score_panel)

	_rebuild_player_panel()
	_rebuild_hand()
	_on_turn_changed(CardManager.current_turn_peer_id())
	_refresh_results_panels()
	_refresh_government_panel()
	_refresh_score_panel()
	_refresh_vote_ui()
	_on_government_phase_changed()
	if CardManager.game_finished:
		_on_game_over()
	_build_tutorial()

# --- İlk oyun rehberi -------------------------------------------------------------

var _tutorial: TutorialGuide

## Rehberin adımları: koşul (ne zaman anlamlı) ve hedef (ekranda hangi alan).
## Oyun akışını durdurmaz; görülenler cihazda saklanır (TutorialGuide).
func _build_tutorial() -> void:
	# Test / önizleme betiklerinde rehber açılmaz (ekran görüntülerini kapatmasın).
	if get_tree().get_script() != null and not TutorialGuide.allow_in_scripts:
		return
	_tutorial = TutorialGuide.new()
	add_child(_tutorial)
	var mine := func() -> bool: return CardManager.can_act() and not CardManager.game_finished
	var me := multiplayer.get_unique_id()
	_tutorial.add_step("ekran", L.t("Siyaset stüdyosuna hoş geldin"),
		L.t("Solda partiler ve vekilleri, ortada ülke haritası, sağda hükümet, haber akışı (LOG) ve seçtiğin il. Altta elindeki kartlar, hamleler ve parti kasan. Sıran gelince hamlelerini yap, sonra Turu Bitir'e bas."),
		func() -> Rect2: return _r(R_MAP), func() -> bool: return true)
	_tutorial.add_step("kasa", L.t("Parti kasası ve devlet hazinesi"),
		L.t("Bu senin partinin parası: sıran geldikçe dolar, hamleler buradan ödenir. Sağdaki EKONOMİ'de görünen DEVLET HAZİNESİ ayrıdır; onu sadece hükümet, yatırım için kullanır."),
		func() -> Rect2: return _r(R_FUNDS), mine)
	_tutorial.add_step("hamleler", L.t("Hamleler"),
		L.t("Sıran gelince önce kartını çekersin. Teşkilat, miting ve yatırım için haritada bir ile dokun. MECLİS düğmesi gensoru ve yasayı açar; istersen hiç girmeden turu bitirebilirsin."),
		func() -> Rect2: return _r(R_ACTIONS), mine)
	_tutorial.add_step("secmen", L.t("Seçmen grupları"),
		L.t("Oylar 8 seçmen grubundan gelir. Haritanın yanındaki panelden bir seçmen spektrumu (ör. EMEK) seçersen, teşkilatlı illerde hangi grubun %50'yi aştığını görürsün; partin hangi gruplara yakınsa o illerde güçlüdür. Bir ile tıkla: oradaki durumunu görürsün."),
		func() -> Rect2: return _view_box.get_global_rect() if _view_box != null else _r(R_MAP),
		func() -> bool: return mine.call() and _tutorial.seen_count() >= 3)
	_tutorial.add_step("teskilat", L.t("Teşkilat"),
		L.t("Bir ile dokun, TEŞKİLAT'ı seç: ilde kalıcı oy, anket ve yerel bağış getirir; mitingte gruplara hitap etmeni sağlar. Beş ilden sonra her yeni teşkilat biraz daha pahalıdır: nerede kuracağını seç."),
		func() -> Rect2: return _r(R_MAP), func() -> bool: return mine.call() and _tutorial.seen_count() >= 4)
	_tutorial.add_step("kartlar", L.t("Kartlar"),
		L.t("Elindeki kartlar saklanabilir kartlardır: karta dokun, ne yaptığını oku; hedef isterse bir parti seç. Karalama kartı miting hazırlarken kullanılır. Kartların fiyatı yok."),
		func() -> Rect2: return _r(R_HAND),
		func() -> bool: return mine.call() and not CardManager.my_inventory().is_empty() and _tutorial.seen_count() >= 5)
	_tutorial.add_step("secim", L.t("Seçim yapıldı"),
		L.t("Vekil sayıları solda. En çok vekili olan parti hükümeti kurmaya çalışır; güvenoyu için meclisin çoğunluğu (251) gerekir. Gerekirse ortak bulunur."),
		func() -> Rect2: return _r(R_BOARD), func() -> bool: return CardManager.last_election_round > 0 and not CardManager.is_turn_blocked())
	_tutorial.add_step("hukumet", L.t("Hükümet ve koalisyon"),
		L.t("Hükümet kuruldu. Makamlar (başbakanlık, bakanlıklar) puan yazar; küçük ortak olmak da değerlidir. Muhalefet gensoruyla hükümeti düşürmeye, ortaklar koalisyondan çekilmeye karar verebilir."),
		func() -> Rect2: return _r(R_SIDE), func() -> bool: return GovernmentManager.has_government() and not CardManager.is_turn_blocked())
	_tutorial.add_step("ekonomi", L.t("Vergi ve yatırım"),
		L.t("Hükümettesin: vergi kademesini meclise sunabilir, devlet hazinesinden il yatırımı yapabilirsin. Vergi indirimi seçmene yavaş yansır, seçimden birkaç dönem önce yap. Hazineden payın bakanlıklarına göredir; miting ve yardım parti kasasından ödenir."),
		func() -> Rect2: return _economy_panel.get_global_rect() if _economy_panel != null and _economy_panel.is_visible_in_tree() else _r(R_SIDE),
		func() -> bool: return mine.call() and CardManager.is_government_party(me))
	_tutorial.add_step("puan", L.t("Nasıl kazanılır?"),
		L.t("Kazanan oy oranıyla değil PUANLA belirlenir: hükümette makam, geçen yasa ve başarılı gensoru puan yazar. Sıralamayı PUAN sekmesinden izle."),
		func() -> Rect2: return (_player_tab_buttons[1] as Control).get_global_rect() if _player_tab_buttons.size() > 1 else _r(R_BOARD),
		func() -> bool: return GovernmentManager.has_government() and not CardManager.is_turn_blocked() and _tutorial.seen_count() >= 7)

## Ekranın kart barı DIŞINDA kalan yüksekliği. Harita, alt hazne ve sağ
## sütun hep bunun içinde yerleşir.
func _usable_height() -> float:
	return maxf(120.0, get_viewport_rect().size.y - CARD_BAR_HEIGHT)

## Üst bölgenin (harita + katman düğmeleri) yüksekliği.
func _top_area_height() -> float:
	return _usable_height()

## KART BARI: ekranın en altında tam genişlikte bir şerit. Kendi zemini var,
## kartlar içinde yan yana durur.
func _place_card_bar() -> void:
	if _card_bar_panel == null:
		# Konsept G rıhtımı: beyaz, köşe 30.
		_card_bar_panel = Panel.new()
		_card_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_card_bar_panel.add_theme_stylebox_override("panel", UiSkin.flat(UiTheme.PANEL, 30))
		# Ekranı boydan boya kaplayan masa: diğer paneller gibi konturlu, ama
		# kontur yalnız üst ve alt kenarda (0.0.260).
		add_child(_card_bar_panel)
		move_child(_card_bar_panel, 1)
	_set_rect(_card_bar_panel, _r(R_DESK))
	var hand := _r(R_HAND)
	var viewport_size := get_viewport_rect().size
	hand_area.offset_left = hand.position.x
	hand_area.offset_right = -(viewport_size.x - hand.end.x)
	hand_area.offset_top = hand.position.y
	hand_area.offset_bottom = -(viewport_size.y - hand.end.y)
	# Kartlar masada TAM görünür (ekranın altına taşmaz).
	hand_container.anchor_left = 0.0
	hand_container.anchor_right = 1.0
	hand_container.offset_left = 0.0
	hand_container.offset_right = 0.0
	hand_container.alignment = BoxContainer.ALIGNMENT_BEGIN
	hand_container.grow_horizontal = Control.GROW_DIRECTION_END
	hand_area.clip_contents = false
	# Kartların üst kenarı hamle düğmeleri ve kasa levhasıyla aynı hizada.
	hand_container.anchor_top = 0.0
	hand_container.anchor_bottom = 0.0
	hand_container.offset_top = 0.0
	hand_container.offset_bottom = CARD_DISPLAY_SIZE.y
	_fit_hand_width(CardManager.my_inventory().size())
	_place_desk_labels()

var _desk_labels: Dictionary = {}
var _hand_counts: HBoxContainer
var _date_chip: PanelContainer
var _date_label: Label
var _map_bg: Panel
var _parl_bg: Panel
var _parl_title: Label
var _parl_summary: Label
var _parl_chips: HBoxContainer
## Oylama sürerken diyagramın altında EVET / HAYIR halat çubuğu (özet satırının yerine).
var _vote_bar: VoteTugBar
var _side_tabs: HBoxContainer
var _side_tab := 0
var _strip_bg: Control

## Tasarım ızgarasındaki bir dikdörtgeni ekran boyutuna ölçekler.
## Tasarım (1280x720) dikdörtgenini ekrana taşır. Eskiden x ve y ayrı
## oranlarla esniyordu: geniş ya da kısa pencerede yatay boşluklar dikeyden
## farklı çıkıyordu. Artık parçalı: tasarımdaki her 16'lık BOŞLUK ekranda aynı
## boyda (GAP × min ölçek); paneller ve masa kalan yeri orantılı doldurur.
const _X_MAIN := [0.0, 16.0, 288.0, 304.0, 976.0, 992.0, 1264.0, 1280.0]
const _X_DESK := [0.0, 16.0, 520.0, 536.0, 1096.0, 1112.0, 1264.0, 1280.0]
const _Y_ROWS := [0.0, 64.0, 80.0, 520.0, 536.0, 568.0, 704.0, 720.0]

func _r(rect: Rect2) -> Rect2:
	var view := get_viewport_rect().size
	var k := view / DESIGN
	var gap := GAP_SCREEN * minf(k.x, k.y)
	var xs: Array = _X_DESK if rect.position.y >= 536.0 - 0.5 else _X_MAIN
	var x0 := _remap(rect.position.x, xs, view.x, gap)
	var y0 := _remap(rect.position.y, _Y_ROWS, view.y, gap)
	var x1 := _remap(rect.end.x, xs, view.x, gap)
	var y1 := _remap(rect.end.y, _Y_ROWS, view.y, gap)
	return Rect2(x0, y0, x1 - x0, y1 - y0)

## Parçalı eşleme: 16'lık parçalar "gap" piksel, diğerleri kalan alanı tasarım
## oranında paylaşır; parça içinde doğrusal.
static func _remap(v: float, stops: Array, total: float, gap: float) -> float:
	var gaps := 0
	var other := 0.0
	for i in range(1, stops.size()):
		var len := float(stops[i]) - float(stops[i - 1])
		if is_equal_approx(len, GAP):
			gaps += 1
		else:
			other += len
	var scale := maxf(0.0, total - gaps * gap) / maxf(1.0, other)
	var out := 0.0
	for i in range(1, stops.size()):
		var a := float(stops[i - 1])
		var b := float(stops[i])
		var seg := gap if is_equal_approx(b - a, GAP) else (b - a) * scale
		if v <= b or i == stops.size() - 1:
			return out + (v - a) / (b - a) * seg
		out += seg
	return out

## Boydan boya AHŞAP şerit (üst bant, alt masa): açık üst kenar çıtası ve
## koyu alt kenar; yanlar ekranın dışına taşar.
static func _edge_band_style(color: Color) -> StyleBox:
	var box := UiSkin.flat(color, 0)
	box.border_color = UiTheme.WOOD_DARK
	box.border_width_bottom = 4
	box.border_width_top = 3
	box.expand_margin_left = 16.0
	box.expand_margin_right = 16.0
	return box

## Bant kutusu: Menü düğmesinin boyunu aşmasın diye dikey boşluğu az.
static func _band_plate() -> BoardBox:
	# Konsept A .turn: beyaz hap (tam yuvarlak), iç boşluk 6 / 14 / 6 / 6.
	var b := UiSkin.plate()
	b.set_radius(99.0)
	b.content_margin_left = 6.0
	b.content_margin_right = 14.0
	b.content_margin_top = 4.0
	b.content_margin_bottom = 4.0
	return b

## Ahşap üstündeki yazının sert gölgesi (konsept: 0 Npx 0 #6a3b18).
static func _wood_text_shadow(label: Control, px: float) -> void:
	label.add_theme_color_override("font_shadow_color", UiTheme.WOOD_SHADOW)
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", maxi(1, int(round(UiTheme.d(px)))))

## Panoların iç alanı (konsept: yanlarda 22, üstte 20, altta 22 px).
static func _panel_inner(rect: Rect2) -> Rect2:
	return Rect2(rect.position + Vector2(UiTheme.d(22), UiTheme.d(20)),
		rect.size - Vector2(UiTheme.d(44), UiTheme.d(42)))

func _board_rect() -> Rect2:
	return _r(R_BOARD_WIDE if _player_tab == 1 else R_BOARD)

func _board_inner() -> Rect2:
	return _board_rect().grow(-PANEL_PAD)

## HARİTA ALANI: orta panonun içinde, sekmelerin altında (konsept .mapwrap).
## 0.0.357: klasör sekmeleri haritanın üst kenarına oturur, harita altında.
func _map_area() -> Rect2:
	return _r(Rect2(R_MAP.position + Vector2(0, MAP_PILL_H + 10.0), R_MAP.size - Vector2(0, MAP_PILL_H + 10.0)))

func _set_rect(control: Control, rect: Rect2) -> void:
	control.set_anchors_preset(Control.PRESET_TOP_LEFT)
	control.position = rect.position
	control.size = rect.size

static func _section_label(text: String) -> Label:
	# Konsept A .sh: 12 px kalın, soluk mavi-gri.
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTheme.body_black())
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

## KART PAZARI (0.0.328, "bir kart daha çek"in yerine): hamle alanında,
## MECLİS'in solunda yarım genişlik düğme; basınca pazar (CardShop) açılır.
## 0.0.366: pazar sıra olsun olmasın açılır; alınamayan kartın nedenini
## satın alırken yazar (sıra sende değil, el dolu...).
var _shop_button: Button
var _shop: CardShop

func _build_shop_button() -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, ACTION_BUTTON_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.set_meta("action_color", ACTION_COLOR_DRAW)
	button.set_meta("action_icon", "cards")
	button.add_theme_font_override("font", UiTheme.mono(true))
	button.add_theme_font_size_override("font_size", ACTION_FONT_SIZE)
	button.pressed.connect(_open_shop)
	return button

func _open_shop() -> void:
	if is_instance_valid(_shop):
		return
	_deselect_hand_card()
	_shop = CardShop.new()
	_shop.hand_rect = func() -> Rect2: return hand_container.get_global_rect()
	_shop.toast_requested.connect(_show_toast)
	add_child(_shop)

func _refresh_shop_button() -> void:
	if _shop_button == null:
		return
	var me := multiplayer.get_unique_id()
	_set_action_available(_shop_button, true)
	var reason := CardManager.buy_block_reason(me)
	_set_action_text(_shop_button, L.t("KART PAZARI"), L.t("%d kart") % CardManager.shop_cards(me).size()
		if reason == "" else (L.t("sıra sende değil") if reason == L.t("Sıra sende değil.") else L.t("bakmak serbest")))
	_set_action_badge(_shop_button, str(CardManager.shop_cards(me).size()) if reason == "" else "")

## Masanın bölüm başlıkları: ELİM · HAMLELER · SIRA.
func _place_desk_labels() -> void:
	for key in ["hand", "actions", "turn"]:
		if not _desk_labels.has(key) or not _desk_labels[key] is Label:
			var label := _section_label("")
			add_child(label)
			_desk_labels[key] = label
	# Masa başlıkları masanın üst kenarıyla içeriğin arasında, sütunlara hizalı.
	for key in ["hand", "actions"]:
		var label := _desk_labels[key] as Label
		label.add_theme_color_override("font_color", UiTheme.WOOD_TEXT)
		label.add_theme_font_size_override("font_size", UiTheme.fs(19))
		_wood_text_shadow(label, 2.0)
	if not _desk_labels.has("hint"):
		var hint := Label.new()
		hint.add_theme_font_override("font", UiTheme.mono_regular())
		hint.add_theme_font_size_override("font_size", UiTheme.fs(16))
		hint.add_theme_color_override("font_color", UiTheme.WOOD_TEXT_MUTED)
		hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(hint)
		_desk_labels["hint"] = hint
	(_desk_labels["hand"] as Label).position = _r(Rect2(16, 546, 0, 0)).position
	# Konsept A .hh: başlık yazısı yok; kart ve paket simgeleriyle sayaçlar.
	(_desk_labels["hand"] as Label).visible = false
	(_desk_labels["actions"] as Label).visible = false
	(_desk_labels["hint"] as Label).visible = false
	if _hand_counts == null:
		_hand_counts = HBoxContainer.new()
		_hand_counts.add_theme_constant_override("separation", 16)
		_hand_counts.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(_hand_counts)
	_hand_counts.position = _r(Rect2(36, 530, 0, 0)).position
	(_desk_labels["actions"] as Label).position = _r(Rect2(536, 546, 0, 0)).position
	(_desk_labels["turn"] as Label).position = _r(Rect2(1112, 546, 0, 0)).position
	# 0.0.260: sıra göstergesi yalnız üst bantta (para levhasının üstünde yok).
	(_desk_labels["turn"] as Label).visible = false
	# İpucu başlığın yanında (masanın alt kenarına taşmasın).
	(_desk_labels["actions"] as Label).text = L.t("HAMLELER")
	var hint := _desk_labels["hint"] as Label
	hint.text = "·  " + L.t("teşkilat, miting, yatırım: haritada bir ile dokun")
	var actions_label := _desk_labels["actions"] as Label
	actions_label.reset_size()
	hint.reset_size()
	hint.position = actions_label.position + Vector2(actions_label.size.x + UiTheme.d(10),
		(actions_label.size.y - hint.size.y) * 0.5)
	_refresh_desk_labels()

func _refresh_desk_labels() -> void:
	if _desk_labels.is_empty():
		return
	var me_id := multiplayer.get_unique_id()
	(_desk_labels["hand"] as Label).text = L.t("ELİM · %d/%d KART · %d/%d PAKET") % [CardManager.card_count(me_id),
		CardManager.MAX_HAND_SIZE, CardManager.pack_count(me_id), CardManager.MAX_PACKS]
	if _hand_counts != null:
		var counts := [["cards", "%d/%d" % [CardManager.card_count(me_id), CardManager.MAX_HAND_SIZE], L.t("Elindeki kartlar")],
			["pack", "%d/%d" % [CardManager.pack_count(me_id), CardManager.MAX_PACKS], L.t("Açılmamış paketler")]]
		var key := str(counts)
		if _hand_counts.get_meta("key", "") != key:
			_hand_counts.set_meta("key", key)
			for child in _hand_counts.get_children():
				_hand_counts.remove_child(child)
				child.queue_free()
			for item in counts:
				var pair := HBoxContainer.new()
				pair.add_theme_constant_override("separation", 5)
				pair.mouse_filter = Control.MOUSE_FILTER_PASS
				pair.tooltip_text = String(item[2])
				pair.add_child(UiIcons.rect(String(item[0]), 18.0, UiTheme.INK))
				var label := Label.new()
				label.text = String(item[1])
				label.add_theme_font_override("font", UiTheme.body_black())
				label.add_theme_font_size_override("font_size", 15)
				label.add_theme_color_override("font_color", UiTheme.INK)
				label.mouse_filter = Control.MOUSE_FILTER_IGNORE
				pair.add_child(label)
				_hand_counts.add_child(pair)
	_refresh_shop_button()
	var peer_id := CardManager.current_turn_peer_id()
	var turn_text := ""
	if peer_id == multiplayer.get_unique_id():
		turn_text = L.t("SIRA SENDE")
	elif peer_id != -1:
		turn_text = L.t("SIRA: %s") % (L.t("Bağımsız") if PartyManager.is_independent(peer_id) else String(PartyManager.data_of(peer_id).get("name", "?")))
	if peer_id != -1 and not CardManager.is_turn_blocked():
		turn_text += "  ·  %s" % GameRules.format_seconds(CardManager.turn_seconds_left())
	(_desk_labels["turn"] as Label).text = turn_text
	_refresh_band_turn()

## Viewport boyutuna bağlı TÜM mutlak-piksel yerleşim hesapları burada — hem
## açılışta hem her yeniden boyutlanmada (tam ekran vb.) çağrılır.
func _apply_layout() -> void:
	if map_holder == null or GameMap.map_size().x <= 0:
		return
	var viewport_size := get_viewport_rect().size
	# Harita SADECE üst bölgeye (TOP_AREA_HEIGHT_RATIO) ve sağdaki deste/
	# oyuncu şeridi hariç kalan genişliğe sığacak şekilde ölçekleniyor —
	# geniş, dikdörtgen bir alanı doldurması hedefleniyor.
	var map_rect := _map_area()
	_ensure_center_board()
	if _swap_engaged:
		_place_map(_swap_map_rect)
	else:
		_place_map(map_rect)
	_place_layer_bar()

	# CANLI YAYIN BANDI: CANLI · başlık + tarih · sıra kimde (Menü sağda).
	if _strip_bg == null:
		_strip_bg = TableSurface.wood("band")
		# Boydan boya bant: kontur üst ve alt kenarda, yanlarda yok (0.0.260).
		add_child(_strip_bg)
		move_child(_strip_bg, 1)
	# 0.0.255: bant sayaç şeridinin ALTINDAN başlar (ikisi üst üste binmez).
	_set_rect(_strip_bg, _r(Rect2(0, 0, 1280, R_BAND.size.y)))
	_place_date_chip(map_rect)

	# SKOR TABLOSU (sol): VEKİL ve PUAN sekmeleri.
	_ensure_board()
	_set_rect(_board_bg, _board_rect())
	_board_bg.visible = true
	var strip := get_node_or_null("PlayerPanel") as Control
	if strip != null:
		_set_rect(strip, _board_inner())
		strip.grow_horizontal = Control.GROW_DIRECTION_END

	_detach_actions_panel()

	# STÜDYO MASASI (sağ): Hükümet (meclis diyagramıyla) · Log · Seçili.
	_set_rect(left_panel, _r(R_SIDE))
	_setup_side_column()
	_place_parliament_badge()

	# BENİM MASAM: kartlar, hamleler (Turu Bitir dahil), para.
	_place_card_bar()

	# Harita ölçeği değişti => vekil kareleri yeni ölçeğe göre yeniden piksel
	# hizalanmalı (bkz. seat_markers.gd _draw).
	var seat_markers := map_holder.get_node_or_null("SeatMarkers")
	if seat_markers != null:
		seat_markers.queue_redraw()
	_place_right_column_controls()
	_rebuild_player_panel()

## Haritayı (zemin + kırpma kutusu + ölçek) verilen dikdörtgene sığdırır.
func _place_map(map_rect: Rect2) -> void:
	_ensure_map_bg(map_rect)
	var map_native_size: Vector2 = GameMap.map_size()
	var fit_scale: float = minf(map_rect.size.x / map_native_size.x, map_rect.size.y / map_native_size.y) * MAP_FILL_RATIO
	_map_fit_scale = fit_scale
	if _focus_tween == null or not _focus_tween.is_running():
		map_holder.scale = Vector2(fit_scale, fit_scale)
	var map_position := map_rect.position + (map_rect.size - map_native_size * fit_scale) * 0.5
	_ensure_map_clip()
	_map_clip.position = map_position
	_map_clip.size = map_native_size * fit_scale
	if _focus_tween == null or not _focus_tween.is_running():
		map_holder.position = Vector2.ZERO
	var seat_markers := map_holder.get_node_or_null("SeatMarkers")
	if seat_markers != null:
		seat_markers.queue_redraw()
	if map_holder.isolated_id != "":
		_fit_isolated_province(map_rect)
	_place_map_overlay(map_rect)

## Bölünmüş görünüm: sol yarıyı yalnız tıklanan il doldurur (il tamamen görünür).
func _fit_isolated_province(map_rect: Rect2) -> void:
	_map_clip.position = map_rect.position
	_map_clip.size = map_rect.size
	var box: Rect2 = map_holder.region_bounds(map_holder.isolated_id)
	var fit := minf(map_rect.size.x / maxf(box.size.x, 1.0), map_rect.size.y / maxf(box.size.y, 1.0)) * 0.8
	map_holder.scale = Vector2(fit, fit)
	map_holder.position = map_rect.size * 0.5 - box.get_center() * fit

## Hamle paneli alt banda, kartların sağına taşınır (sahnede meclisin yanındaydı).
func _detach_actions_panel() -> void:
	var panel := bottom_area.get_node_or_null("ChamberSplit/ActionsPanel") as Control
	if panel == null:
		panel = get_node_or_null("ActionsPanel") as Control
	else:
		panel.get_parent().remove_child(panel)
		add_child(panel)
		move_child(panel, hand_area.get_index())
		var title := panel.get_node_or_null("ActionsMargin/ActionsVBox/ActionsTitle")
		if title != null:
			title.hide()
		var margin := panel.get_node_or_null("ActionsMargin") as MarginContainer
		if margin != null:
			for side in ["left", "right", "top", "bottom"]:
				margin.add_theme_constant_override("margin_" + side, 6)
	if panel == null:
		return
	UiSkin.apply_style(panel, "panel", StyleBoxEmpty.new())
	var margin2 := panel.get_node_or_null("ActionsMargin") as MarginContainer
	if margin2 != null:
		for side in ["left", "right", "top", "bottom"]:
			margin2.add_theme_constant_override("margin_" + side, 0)
	_set_rect(panel, _r(R_ACTIONS))

## Harita alanının zemini (harita bunun ortasına oturur).
func _ensure_map_bg(rect: Rect2) -> void:
	if _map_bg == null:
		# Deniz (dalgalı) haritanın arkasında; haritanın kendi denizi çizilmez.
		_map_bg = TableSurface.sea()
		add_child(_map_bg)
		move_child(_map_bg, _center_bg.get_index() + 1 if _center_bg != null else 1)
		map_holder.set("draw_sea", false)
	_set_rect(_map_bg, rect)
	# Deniz zaten bütün ekranda: harita kendi yerindeyken zemini görünmez;
	# oylamada sağ sütundaki küçük haritanın denizi olur.
	_map_bg.self_modulate.a = 1.0 if _swap_engaged else 0.0

## ORTA PANO: harita sekmeleri ve haritanın oturduğu karton pano.
var _center_bg: Panel

func _ensure_center_board() -> void:
	if _center_bg == null:
		_center_bg = Panel.new()
		_center_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_center_bg.add_theme_stylebox_override("panel", UiSkin.board())
		add_child(_center_bg)
		move_child(_center_bg, 1)
	_set_rect(_center_bg, _r(R_MAP))
	# Yalnız oylamada (meclis ortaya gelince) beyaz pano görünür.
	_center_bg.visible = _swap_engaged

## YAYIN BANDI: kırmızı CANLI rozeti, "SİYASET GÜNDEMİ" ve altında tarih /
## baraj / sonraki seçim; ortada sıranın kimde olduğu ve kalan süre.
var _band_live: Label
var _band_title: Label
var _band_turn: PanelContainer
var _band_turn_row: HBoxContainer
var _band_turn_key := ""
var _band_turn_time: Label

var _band_period: Label
var _band_half: Control
var _band_sub: HBoxContainer
var _band_crisis: PanelContainer
var _band_crisis_title: RichTextLabel
var _band_crisis_text: Label
## Krizin seçmen grubu simgesi (kutunun solunda).
var _band_crisis_icon: VoterGroupIcon
## Afetin resmi (afet turunda simgenin yerine).
var _band_disaster_art: TextureRect
var _timer_bar_bg: ColorRect
var _timer_bar: ColorRect

func _place_date_chip(_map_rect: Rect2) -> void:
	if _date_label == null:
		_band_period = Label.new()
		_band_period.add_theme_font_override("font", UiTheme.mono(true))
		# Konsept: dönem 34 px, ahşap üstünde açık krem ve sert koyu gölge.
		_band_period.add_theme_font_size_override("font_size", 30)
		_band_period.add_theme_color_override("font_color", UiTheme.INK)
		_band_period.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_band_period)
		# Konsept A .half: yılın iki yarısı iki halka; içinde bulunulan dolu.
		_band_half = Control.new()
		_band_half.custom_minimum_size = Vector2(26, 11)
		_band_half.size = Vector2(26, 11)
		_band_half.mouse_filter = Control.MOUSE_FILTER_PASS
		_band_half.draw.connect(func():
			var half := GameRules.half_of_round(mini(CardManager.round_number, GameRules.MAX_ROUNDS))
			for i in 2:
				var c := Vector2(5.5 + i * 15.0, 5.5)
				if i <= half:
					_band_half.draw_circle(c, 5.5, UiTheme.INK, true, -1.0, true)
				else:
					_band_half.draw_arc(c, 4.25, 0.0, TAU, 24, UiTheme.INK, 2.5, true))
		add_child(_band_half)
		# Konsept A .sub: kalkan %baraj · sandık sonraki seçim (simge + kısa sayı).
		_band_sub = HBoxContainer.new()
		_band_sub.add_theme_constant_override("separation", 4)
		_band_sub.mouse_filter = Control.MOUSE_FILTER_PASS
		add_child(_band_sub)
		_date_label = Label.new()
		_date_label.add_theme_font_override("font", UiTheme.mono_regular())
		_date_label.add_theme_font_size_override("font_size", UiTheme.fs(16))
		_date_label.add_theme_color_override("font_color", UiTheme.WOOD_TEXT_MUTED)
		_date_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_date_label)
		_date_label.hide()  # Konsept A: yerine _band_sub (simgeli kısa satır).
		# KRİZ / GÜNDEM kutusu.
		# KRİZ kutusu (konsept .box.crisis): koyu pul + hardal simge, başlıkta
		# kırmızı "KRİZ", altında tek satır etki.
		_band_crisis = PanelContainer.new()
		_band_crisis.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_band_crisis.add_theme_stylebox_override("panel", _band_plate())
		var crisis_row := HBoxContainer.new()
		crisis_row.add_theme_constant_override("separation", int(UiTheme.d(14)))
		crisis_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_band_crisis.add_child(crisis_row)
		_band_crisis_icon = VoterGroupIcon.make("isci", UiTheme.d(44))
		# 0.0.268: sıra kutusundaki parti logosu gibi grubun renginde 3B pul.
		_band_crisis_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		crisis_row.add_child(_band_crisis_icon)
		# 0.0.321: afet turunda aynı kutu afetin resmini gösterir.
		_band_disaster_art = TextureRect.new()
		_band_disaster_art.custom_minimum_size = Vector2(UiTheme.d(44), UiTheme.d(44))
		_band_disaster_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_band_disaster_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_band_disaster_art.clip_contents = true
		_band_disaster_art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_band_disaster_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_band_disaster_art.hide()
		crisis_row.add_child(_band_disaster_art)
		var crisis_texts := VBoxContainer.new()
		crisis_texts.alignment = BoxContainer.ALIGNMENT_CENTER
		crisis_texts.add_theme_constant_override("separation", int(UiTheme.d(4)))
		crisis_texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		crisis_texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crisis_row.add_child(crisis_texts)
		_band_crisis_title = RichTextLabel.new()
		_band_crisis_title.bbcode_enabled = true
		_band_crisis_title.fit_content = true
		_band_crisis_title.autowrap_mode = TextServer.AUTOWRAP_OFF
		_band_crisis_title.scroll_active = false
		_band_crisis_title.clip_contents = false
		_band_crisis_title.add_theme_font_override("normal_font", UiTheme.mono(true))
		_band_crisis_title.add_theme_font_size_override("normal_font_size", UiTheme.fs(22))
		_band_crisis_title.add_theme_color_override("default_color", UiTheme.TEXT)
		_band_crisis_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crisis_texts.add_child(_band_crisis_title)
		_band_crisis_text = Label.new()
		_band_crisis_text.add_theme_font_size_override("font_size", UiTheme.fs(15))
		_band_crisis_text.add_theme_color_override("font_color", UiTheme.TEXT_MUTED2)
		_band_crisis_text.clip_text = true
		_band_crisis_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crisis_texts.add_child(_band_crisis_text)
		add_child(_band_crisis)
		_band_turn = PanelContainer.new()
		_band_turn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_band_turn.add_theme_stylebox_override("panel", _band_plate())
		_band_turn_row = HBoxContainer.new()
		_band_turn_row.add_theme_constant_override("separation", int(UiTheme.d(14)))
		_band_turn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_band_turn.add_child(_band_turn_row)
		add_child(_band_turn)
		# SÜRE ŞERİDİ: ekranın en üstünde, sırası gelenin renginde, süre
		# azaldıkça soldan sağa uzar (dolunca süre biter).
		_timer_bar_bg = ColorRect.new()
		# Konsept A: süre şeridi yok (süre sıra hapındaki saatte).
		_timer_bar_bg.visible = false
		_timer_bar_bg.color = Color(0, 0, 0, 0.22)
		_timer_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_timer_bar_bg.z_index = 7
		add_child(_timer_bar_bg)
		_timer_bar = ColorRect.new()
		_timer_bar.visible = false
		_timer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_timer_bar.z_index = 8
		add_child(_timer_bar)
	_band_period.position = _r(Rect2(16, 6, 0, 0)).position
	_date_label.position = _r(Rect2(16, 42, 0, 0)).position
	_band_sub.position = _r(Rect2(16, 41, 0, 0)).position
	# Üst banttaki kutular (kriz, sıra) sağdaki Menü düğmesiyle AYNI üst ve
	# alt kenarda durur (Menü SettingsOverlay'de, ölçeklenmeyen piksellerle).
	# 0.0.260: aralarındaki boşluk Menü'nün bantla üst/alt boşluğu kadar;
	# kutular Menü'den sola doğru dizilir.
	var menu := _menu_button_rect()
	var band := _r(Rect2(0, 0, 1280, R_BAND.size.y))
	var gap := maxf(2.0, ((menu.position.y - band.position.y) + (band.end.y - menu.end.y)) * 0.5)
	var turn_w := _r(Rect2(760, 0, 380, 0)).size.x
	var crisis_w := _r(Rect2(300, 0, 444, 0)).size.x
	var turn_x := menu.position.x - gap - turn_w
	var crisis_x := turn_x - gap - crisis_w
	_set_rect(_band_crisis, Rect2(crisis_x, menu.position.y, crisis_w, menu.size.y))
	_set_rect(_band_turn, Rect2(turn_x, menu.position.y, turn_w, menu.size.y))
	_set_rect(_timer_bar_bg, _r(Rect2(0, 0, 1280, TIMER_BAR_HEIGHT)))
	_refresh_band_date()
	_refresh_band_crisis()
	_band_turn_key = ""
	_refresh_band_turn()
	_refresh_timer_bar()

## Sayaç şeridi ekranın en üstünde kendi satırında (bant 8–64 arası).
const TIMER_BAR_HEIGHT := 8.0

## Sağ üstteki Menü düğmesinin ekrandaki dikdörtgeni (yoksa tasarım değeri).
func _menu_button_rect() -> Rect2:
	var overlay := get_node_or_null("/root/SettingsOverlay")
	var button: Control = overlay.get_node_or_null("%OpenSettingsButton") if overlay != null else null
	if button != null and button.size.y > 0.0:
		return button.get_global_rect()
	return Rect2(get_viewport_rect().size.x - 124.0, 14.0, 108.0, 44.0)

func _refresh_band_date() -> void:
	if _band_period == null:
		return
	var next_election := CardManager.next_election_round()
	_band_period.text = GameRules.period_label(mini(CardManager.round_number, GameRules.MAX_ROUNDS))
	var parts := [L.t("Baraj %%%s") % _format_threshold(MultiplayerManager.election_threshold),
		_next_election_text(next_election, false)]
	if MultiplayerManager.seat_method != MultiplayerManager.DEFAULT_SEAT_METHOD:
		parts.append(ElectionModel.method_title(MultiplayerManager.seat_method))
	_date_label.text = "  ·  ".join(PackedStringArray(parts))
	_band_period.text = str(GameRules.year_of_round(mini(CardManager.round_number, GameRules.MAX_ROUNDS)))
	_band_period.reset_size()
	_band_half.position = _band_period.position + Vector2(_band_period.size.x + 8.0, (_band_period.size.y - 11.0) * 0.5 + 1.0)
	_band_half.tooltip_text = GameRules.period_label(mini(CardManager.round_number, GameRules.MAX_ROUNDS))
	_band_half.queue_redraw()
	var sub_key := "%s|%s|%s|%s" % [parts, next_election, TranslationServer.get_locale(), UiTheme.DARK]
	if _band_sub.get_meta("key", "") == sub_key:
		return
	_band_sub.set_meta("key", sub_key)
	for child in _band_sub.get_children():
		_band_sub.remove_child(child)
		child.queue_free()
	var next_text := "—"
	if next_election != -1:
		next_text = "%d · %d" % [GameRules.year_of_round(next_election), GameRules.half_of_round(next_election) + 1]
	for item in [["shield", "%%%s" % _format_threshold(MultiplayerManager.election_threshold), parts[0]],
			["ballot", next_text, _next_election_text(next_election, false)]]:
		var icon := UiIcons.rect(String(item[0]), 15.0, UiTheme.TEXT_MUTED)
		icon.mouse_filter = Control.MOUSE_FILTER_PASS
		icon.tooltip_text = String(item[2])
		_band_sub.add_child(icon)
		var label := Label.new()
		label.text = String(item[1])
		label.add_theme_font_override("font", UiTheme.body_black())
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		label.tooltip_text = String(item[2])
		_band_sub.add_child(label)
		var gap := Control.new()
		gap.custom_minimum_size.x = 6
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_band_sub.add_child(gap)

## KRİZ (kırmızı) ya da sadece GÜNDEM (altın) bantta; ikisi de yoksa gizli.
## SİYASİ KRİZ KUTUSU (0.0.259): kırmızı çerçeve, solda krizin seçmen grubu
## simgesi, başlık "KRİZ · ..." ve tek satır etki. Kriz yoksa gizli.
## 0.0.321: AFET de aynı kutuda (bir turda ya kriz ya afet ya da hiçbiri).
func _refresh_band_crisis() -> void:
	if _band_crisis == null:
		return
	var agenda := CardManager.agenda_type()
	var active := CardManager.active_disaster()
	_band_crisis.visible = agenda != "" or not active.is_empty()
	if not _band_crisis.visible:
		return
	_band_disaster_art.visible = agenda == ""
	_band_crisis_icon.visible = agenda != ""
	if agenda == "":
		var kind := String(active.get("kind", ""))
		_band_disaster_art.texture = Disaster.art(kind)
		var names: Array = []
		for province_id in active.get("provinces", []):
			names.append(ElectionNightSim.province_name(String(province_id)))
		_band_crisis_title.text = "[color=#%s]%s[/color] · %s" % [UiTheme.CRISIS.to_html(false), L.t("AFET"), Disaster.title(kind)]
		_band_crisis_text.text = ", ".join(PackedStringArray(names))
		return
	var data := CardPresets.agenda_data(agenda)
	_band_crisis_icon.set_group(String(data.get("group", "")))
	_band_crisis_title.text = "[color=#%s]%s[/color] · %s" % [UiTheme.CRISIS.to_html(false), L.t("KRİZ"), data["title"]]
	_band_crisis_text.text = L.t("%s için yasa çok daha etkili") % data["group_title"]

func _refresh_timer_bar() -> void:
	if _timer_bar == null:
		return
	var peer_id := CardManager.current_turn_peer_id()
	var full := _r(Rect2(0, 0, 1280, TIMER_BAR_HEIGHT))
	if peer_id == -1 or CardManager.is_turn_blocked() or CardManager.game_finished:
		_timer_bar.size = Vector2(0, full.size.y)
		return
	var elapsed := clampf(1.0 - CardManager.turn_seconds_left() / GameRules.TURN_TIMEOUT, 0.0, 1.0)
	_timer_bar.position = full.position
	_timer_bar.size = Vector2(full.size.x * elapsed, full.size.y)
	_timer_bar.color = PartyManager.data_of(CardManager.party_of(peer_id)).get("bg_color", UiTheme.GOLD)
	# Konsept A: üst süre şeridi yok (süre sıra hapındaki saatte).
	_timer_bar.visible = false
	_timer_bar_bg.visible = false

## SIRA KUTUSU (0.0.260, kriz kutusuyla aynı tarz): sırası gelen partinin
## renginde zemin, solda logosu, başlık "SIRA · PARTİ" ve altında siyasetçi ·
## kalan süre.
func _refresh_band_turn() -> void:
	if _band_turn_row == null:
		return
	var peer_id := CardManager.current_turn_peer_id()
	var timer := "" if peer_id == -1 or CardManager.is_turn_blocked() else GameRules.format_seconds(CardManager.turn_seconds_left())
	# 0.0.385: süre her saniye değişir; hap baştan kurulmaz, sadece saat yazısı
	# güncellenir (eskiden her saniye logo + etiketler yeniden yaratılıyordu).
	var key := "%d|%s|%s|%.0f" % [peer_id, timer != "", PartyManager.data_of(peer_id).get("name", ""), _band_turn.size.y]
	if key == _band_turn_key:
		if _band_turn_time != null and is_instance_valid(_band_turn_time) and _band_turn_time.text != timer:
			_band_turn_time.text = timer
			_fit_band_turn.call_deferred()
		return
	_band_turn_key = key
	_band_turn_time = null
	for child in _band_turn_row.get_children():
		_band_turn_row.remove_child(child)
		child.queue_free()
	_band_turn.visible = peer_id != -1
	if peer_id == -1:
		return
	# KONSEPT A .turn: logo · (SIRA SENDE kırmızı etiket) · parti adı · kim ·
	# saat simgesi + kalan süre; tek satır beyaz hap, içeriği kadar geniş.
	var data := PartyManager.data_of(CardManager.party_of(peer_id))
	var mine := peer_id == multiplayer.get_unique_id()
	_band_turn_row.add_theme_constant_override("separation", 10)
	_band_turn_row.add_child(PartyBadge.medal(data, 36.0))
	if mine:
		var pill := Label.new()
		pill.text = L.t("SIRA SENDE")
		pill.add_theme_font_override("font", UiTheme.body_black())
		pill.add_theme_font_size_override("font_size", 13)
		pill.add_theme_color_override("font_color", Color.WHITE)
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var pill_box := UiSkin.flat(UiTheme.RED, 7)
		pill_box.content_margin_left = 9
		pill_box.content_margin_right = 9
		pill_box.content_margin_top = 1
		pill_box.content_margin_bottom = 1
		pill.add_theme_stylebox_override("normal", pill_box)
		_band_turn_row.add_child(pill)
	var party_text := L.t("Bağımsız") if PartyManager.is_independent(peer_id) else String(PartyManager.data_of(peer_id).get("name", "?"))
	var title := _avatar_label(party_text, 17, UiTheme.TEXT)
	title.add_theme_font_override("font", UiTheme.mono(true))
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.custom_minimum_size.x = minf(160.0, UiTheme.mono(true).get_string_size(party_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 2.0)
	_band_turn_row.add_child(title)
	var who := _avatar_label(L.t("Sen") if mine else PoliticianPresets.display_name(peer_id), 13, UiTheme.TEXT_MUTED)
	who.add_theme_font_override("font", UiTheme.body_black())
	who.clip_text = false
	_band_turn_row.add_child(who)
	if timer != "":
		var clock := HBoxContainer.new()
		clock.add_theme_constant_override("separation", 4)
		clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clock.add_child(UiIcons.rect("clock", 17.0, UiTheme.INK))
		var time := _avatar_label(timer, 14, UiTheme.INK)
		time.add_theme_font_override("font", UiTheme.body_black())
		time.clip_text = false
		# Rakamlar eşit genişlikte: saniye akarken hap titremesin.
		time.custom_minimum_size.x = UiTheme.body_black().get_string_size("00:00", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 1.0
		clock.add_child(time)
		_band_turn_time = time
		_band_turn_row.add_child(clock)
	_fit_band_turn.call_deferred()

## Sıra hapı içeriği kadar geniş, sağ kenarı Menü düğmesinin solunda.
func _fit_band_turn() -> void:
	if _band_turn == null:
		return
	var menu := _menu_button_rect()
	var w := _band_turn.get_combined_minimum_size().x
	var right := menu.position.x - 14.0
	_band_turn.size = Vector2(w, _band_turn.size.y)
	_band_turn.position.x = right - w
	if _band_crisis != null:
		_band_crisis.position.x = _band_turn.position.x - 14.0 - _band_crisis.size.x

## MECLİS: stüdyo masasının HÜKÜMET sekmesinde, sekmelerin hemen altındaki
## yuvada; oylama sürerken büyür, teklif metni ve EVET/ÇEKİMSER/HAYIR görünür (bkz. _parl_slot). Oylama başlayınca Hükümet sekmesi kendiliğinden açılır.
var _parl_slot: Control
var _was_voting := false
## 0.0.300: meclis (zemin + diyagram) bu kırpıcının içinde. Hükümet sekmesi
## kaydırılınca meclis sol kaydırma alanının dışına (üstteki panele) taşmaz.
var _parl_clip: Control

## OYLAMA KAMERASI (0.0.213): meclis oylaması sürerken harita ile meclis
## diyagramı yer değiştirir (seçim gecesi kamerası gibi: pencereler üstel
## yumuşamayla kayar, geçişte TV flaşı, büyük pencerede altın çerçeve).
## Oylama bittikten VOTE_SWAP_RETURN_DELAY saniye sonra eski yerlerine döner.
const VOTE_SWAP_RETURN_DELAY := 0.5
const VOTE_SWAP_SPEED := 9.0
var _vote_swapped := false
var _vote_end_wait := 0.0
var _swap_engaged := false
var _swap_map_rect := Rect2()
var _swap_parl_rect := Rect2()
var _swap_home_parl := Rect2()
var _swap_flash: ColorRect
var _swap_frame: Panel

func _place_parliament_badge() -> void:
	var voting := GovernmentManager.is_voting()
	var just_started := voting and not _was_voting
	_was_voting = voting
	if _parl_bg == null:
		_parl_bg = Panel.new()
		_parl_bg.add_theme_stylebox_override("panel", UiSkin.card())
		_parl_bg.mouse_filter = Control.MOUSE_FILTER_STOP
		_parl_clip = Control.new()
		_parl_clip.name = "ParliamentClip"
		_parl_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_parl_clip.clip_contents = true
		add_child(_parl_clip)
		move_child(_parl_clip, bottom_area.get_index())
		_parl_clip.add_child(_parl_bg)
		bottom_area.reparent(_parl_clip, false)
		var vbox := bottom_area.get_node_or_null("ChamberSplit/ParliamentChamber/ParliamentVBox") as VBoxContainer
		if vbox != null:
			_parl_title = _section_label(L.t("MECLİS · %d") % CardManager.TOTAL_SEATS)
			_parl_title.mouse_filter = Control.MOUSE_FILTER_PASS
			var title_row := HBoxContainer.new()
			title_row.add_theme_constant_override("separation", 6)
			title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			title_row.add_child(UiIcons.rect("parl", 14.0, UiTheme.TEXT_MUTED))
			title_row.add_child(_parl_title)
			vbox.add_child(title_row)
			vbox.move_child(title_row, 0)
			_parl_summary = Label.new()
			_parl_summary.add_theme_font_override("font", UiTheme.mono_regular())
			_parl_summary.add_theme_font_size_override("font_size", UiTheme.fs(15))
			_parl_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_parl_summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vbox.add_child(_parl_summary)
			vbox.move_child(_parl_summary, 2)
			# Konsept A .hchips: HÜK / ÇOĞ / MUH küçük çipler.
			_parl_chips = HBoxContainer.new()
			_parl_chips.alignment = BoxContainer.ALIGNMENT_CENTER
			_parl_chips.add_theme_constant_override("separation", 6)
			_parl_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
			vbox.add_child(_parl_chips)
			vbox.move_child(_parl_chips, 3)
			_vote_bar = VoteTugBar.new()
			_vote_bar.diagram = parliament_diagram
			_vote_bar.hide()
			vbox.add_child(_vote_bar)
			vbox.move_child(_vote_bar, 3)
			vbox.add_theme_constant_override("separation", 4)
		var chamber := bottom_area.get_node_or_null("ChamberSplit/ParliamentChamber") as MarginContainer
		if chamber != null:
			for side in ["left", "right", "top", "bottom"]:
				chamber.add_theme_constant_override("margin_" + side, 5)
		var split := bottom_area.get_node_or_null("ChamberSplit") as Control
		if split != null:
			split.offset_top = 0
			split.offset_bottom = 0
	# Meclis sağ panelin ÜSTÜNDE olmalı (sahne ağacında sonra gelmeli): yoksa
	# panel tıklamaları yutuyor, EVET/HAYIR düğmelerine basılamıyordu.
	if _parl_clip.get_index() < left_panel.get_index():
		move_child(_parl_clip, left_panel.get_index())
	bottom_area.set_anchors_preset(Control.PRESET_TOP_LEFT)
	bottom_area.z_index = 4
	_parl_bg.z_index = 3
	if just_started and _side_tabs != null:
		# Oylama herkesin önüne gelsin: Seçili/Log açıksa Hükümet'e dön.
		_side_tab = 0
		if _left_dock != null and _left_dock.visible:
			_hide_profile()
			if _province_panel != null and _province_panel.embedded_mode:
				_province_panel.hide()
		_refresh_side_tabs()
	if _parl_slot != null:
		# 0.0.258: oylamada meclis ortaya, harita bu yuvaya geçer; yuva büyümez
		# (eskiden 286'ya çıkıp haritayı uzatıyor, altındaki ekonomiyi itiyordu).
		_parl_slot.custom_minimum_size.y = PARL_SLOT_HEIGHT * _r(R_SIDE).size.y / R_SIDE.size.y
	var vote_row := bottom_area.get_node_or_null("ChamberSplit/ParliamentChamber/ParliamentVBox/VoteButtonRow") as Control
	if vote_row != null:
		vote_row.visible = voting
	# 0.0.268: yasa oylamasında alt metin yok (getiren ve grup diyagramın köşesinde).
	proposal_label.visible = voting and GovernmentManager.proposal_kind != GovernmentManager.KIND_LAW
	_refresh_parliament_summary()
	_sync_parliament_to_slot()

## Meclis (zemin + diyagram) her kare yuvanın ekrandaki yerine oturur; yuva
## görünmüyorsa (Log / Seçili sekmesi) meclis de gizlenir.
func _sync_parliament_to_slot() -> void:
	if _parl_bg == null:
		return
	var shown := _swap_engaged or (_parl_slot != null and _parl_slot.is_visible_in_tree())
	_parl_bg.visible = shown
	bottom_area.visible = shown
	if not shown:
		return
	# Yuvadayken kaydırma alanına kırpılır; oylama kamerasında ekranın tamamı.
	var clip_rect := Rect2(Vector2.ZERO, get_viewport_rect().size)
	var scroll := _parl_slot.get_parent().get_parent() as Control if _parl_slot != null else null
	if not _swap_engaged and scroll is ScrollContainer:
		clip_rect = scroll.get_global_rect()
	if _parl_clip.position != clip_rect.position or _parl_clip.size != clip_rect.size:
		_set_rect(_parl_clip, clip_rect)
	var rect := _swap_parl_rect if _swap_engaged else _parl_slot.get_global_rect()
	rect.position -= clip_rect.position
	if _parl_bg.position != rect.position or _parl_bg.size != rect.size:
		_set_rect(_parl_bg, rect)
		bottom_area.position = rect.position
		bottom_area.size = rect.size

## Her kare: oylama varsa harita meclisin yuvasına, meclis haritanın yerine
## kayar; bitince (gecikmeyle) geri döner.
func _update_vote_swap(delta: float) -> void:
	if _parl_bg == null or _parl_slot == null or map_holder == null or GameMap.map_size().x <= 0:
		return
	# Meclisin yuvası: sekme açıkken gerçek yeri; Log / Seçili açıkken son bilinen yeri
	# (fareyle parti incelemek oylama kamerasını bozmasın).
	if _parl_slot.is_visible_in_tree() and _parl_slot.size.y > 0.0:
		_swap_home_parl = _parl_slot.get_global_rect()
	elif not _swap_home_parl.has_area():
		var side := _r(R_SIDE)
		_swap_home_parl = Rect2(side.position + Vector2(0.0, PANEL_PAD + PLAYER_TAB_HEIGHT + 8.0), Vector2(side.size.x, PARL_SLOT_HEIGHT * side.size.y / R_SIDE.size.y))
	var voting := GovernmentManager.is_voting()
	if voting:
		_vote_end_wait = VOTE_SWAP_RETURN_DELAY
	else:
		_vote_end_wait = maxf(0.0, _vote_end_wait - delta)
	var want := voting or _vote_end_wait > 0.0
	var home_map := _map_area()
	if not _swap_engaged:
		_swap_map_rect = home_map
		_swap_parl_rect = _swap_home_parl
	if want != _vote_swapped:
		_vote_swapped = want
		if parliament_diagram != null:
			_refresh_change_stack()
		_ensure_swap_fx()
		_swap_flash.color.a = 0.6
	if _swap_flash != null:
		_swap_flash.color.a = move_toward(_swap_flash.color.a, 0.0, delta * 2.4)
	var map_to: Rect2 = _swap_home_parl if _vote_swapped else home_map
	var parl_to: Rect2 = home_map if _vote_swapped else _swap_home_parl
	var k := 1.0 - exp(-VOTE_SWAP_SPEED * delta)
	var arrived := true
	for which in 2:
		var now: Rect2 = _swap_map_rect if which == 0 else _swap_parl_rect
		var to: Rect2 = map_to if which == 0 else parl_to
		if now.position.distance_to(to.position) + now.size.distance_to(to.size) < 0.6:
			now = to
		else:
			now = Rect2(now.position.lerp(to.position, k), now.size.lerp(to.size, k))
			arrived = false
		if which == 0:
			_swap_map_rect = now
		else:
			_swap_parl_rect = now
	var engaged := _vote_swapped or not arrived
	if not engaged and not _swap_engaged:
		return
	_swap_engaged = engaged
	if _center_bg != null:
		_center_bg.visible = engaged
	_place_map(_swap_map_rect if engaged else home_map)
	# Küçük harita sağ sütunun üstünde çizilsin; katman düğmeleri geçişte gizli.
	var z := 5 if engaged else 0
	_map_bg.z_index = z
	_map_clip.z_index = z
	if _map_overlay != null:
		_map_overlay.visible = not engaged
	_ensure_swap_fx()
	_swap_frame.visible = engaged
	var big: Rect2 = _swap_parl_rect if _vote_swapped else _swap_map_rect
	_swap_frame.position = big.position
	_swap_frame.size = big.size
	_sync_parliament_to_slot()

## Flaş (harita + sağ sütun alanı) ve büyük pencerenin altın çerçevesi.
func _ensure_swap_fx() -> void:
	if _swap_flash == null:
		_swap_flash = ColorRect.new()
		_swap_flash.color = Color(1, 1, 1, 0)
		_swap_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_swap_flash.z_index = 8
		add_child(_swap_flash)
		_swap_frame = Panel.new()
		var box := StyleBoxFlat.new()
		box.bg_color = Color(0, 0, 0, 0)
		box.set_border_width_all(3)
		box.border_color = UiTheme.GOLD
		# 0.0.300: ana haritanın kenarı gibi yuvarlak köşe.
		box.set_corner_radius_all(int(UiTheme.d(14)))
		box.anti_aliasing = true
		_swap_frame.add_theme_stylebox_override("panel", box)
		_swap_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_swap_frame.z_index = 7
		_swap_frame.visible = false
		add_child(_swap_frame)
	var area := _r(R_MAP).merge(_r(R_SIDE))
	_swap_flash.position = area.position
	_swap_flash.size = area.size

func _refresh_parliament_summary() -> void:
	if _parl_summary == null:
		return
	var gov := 0
	for pid in GovernmentManager.government_party_ids():
		gov += int(CardManager.last_seats.get(pid, 0))
	var total := 0
	for k in CardManager.last_seats.keys():
		total += int(CardManager.last_seats[k])
	_parl_title.text = L.t("MECLİS")
	_parl_title.tooltip_text = L.t("MECLİS · %d") % maxi(total, CardManager.TOTAL_SEATS)
	for child in _parl_chips.get_children():
		_parl_chips.remove_child(child)
		child.queue_free()
	if total <= 0:
		_parl_summary.text = L.t("İlk seçimden önce meclis boş")
		_parl_summary.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
		_parl_summary.add_theme_font_size_override("font_size", 11)
		_parl_summary.show()
		_parl_chips.hide()
		return
	var majority := total / 2 + 1
	var has_gov := GovernmentManager.has_government()
	_parl_summary.text = (L.t("Hük %d · çoğ %d · Muh %d") % [gov, majority, total - gov]) if has_gov else L.t("Hükümet yok · çoğunluk %d") % majority
	_parl_summary.hide()
	_parl_chips.visible = not GovernmentManager.is_voting()
	var gov_color: Color = PartyManager.data_of(GovernmentManager.main_gov_peer_id).get("bg_color", UiTheme.INK) if has_gov else UiTheme.INK
	var chips: Array = []
	if has_gov:
		chips.append([L.t("HÜK %d") % gov, gov_color, L.t("Hükümetin vekilleri")])
	chips.append([L.t("ÇOĞ %d") % majority, UiTheme.INK, L.t("Çoğunluk için gereken")])
	if has_gov:
		chips.append([L.t("MUH %d") % (total - gov), UiTheme.INK, L.t("Muhalefetin vekilleri")])
	for chip in chips:
		var label := Label.new()
		label.text = String(chip[0])
		label.tooltip_text = String(chip[2])
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		label.add_theme_font_override("font", UiTheme.body_black())
		label.add_theme_font_size_override("font_size", 11)
		label.add_theme_color_override("font_color", chip[1])
		var box := UiSkin.flat(UiTheme.SLOT, 6)
		box.content_margin_left = 7
		box.content_margin_right = 7
		label.add_theme_stylebox_override("normal", box)
		_parl_chips.add_child(label)

## SAĞ SÜTUN: üstte sekmeler; Hükümet (hükümet + son olaylar), Log (sadece
## log), Seçili (dokunulan il / parti). Eski bilgi kutusu ve sıra göstergesi
## buradan kalktı (tarih haritada, sıra masada).
func _setup_side_column() -> void:
	var vbox := left_panel.get_node_or_null("LeftMargin/LeftScroll/LeftVBox") as VBoxContainer
	if vbox == null:
		return
	var margin := left_panel.get_node_or_null("LeftMargin") as MarginContainer
	if margin != null:
		for side in ["left", "right", "top", "bottom"]:
			margin.add_theme_constant_override("margin_" + side, int(PANEL_PAD))
	# Konsept G: sekmeler, meclis, onay ve bütçe arası 8.
	vbox.add_theme_constant_override("separation", 8)
	for node_name in ["InfoPlate", L.t("Separator1"), L.t("TurnIndicator"), L.t("TurnSpacer")]:
		var node := vbox.get_node_or_null(node_name) as Control
		if node != null:
			node.hide()
	if _side_tabs == null:
		_side_tabs = HBoxContainer.new()
		_side_tabs.add_theme_constant_override("separation", 4)
		for i in SIDE_TAB_TITLES.size():
			var tab := Button.new()
			# Konsept G: sekmeler yalnız simge (ad ipucunda).
			tab.text = ""
			tab.tooltip_text = SIDE_TAB_TITLES[i]
			tab.icon = UiIcons.texture(SIDE_TAB_ICONS[i], 40)
			tab.expand_icon = true
			tab.add_theme_constant_override("icon_max_width", 16)
			tab.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tab.focus_mode = Control.FOCUS_NONE
			tab.add_theme_font_size_override("font_size", 11)
			tab.add_theme_font_override("font", UiTheme.mono(true))
			tab.custom_minimum_size = Vector2(0, PLAYER_TAB_HEIGHT)
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tab.pressed.connect(_on_side_tab.bind(i))
			_side_tabs.add_child(tab)
		_side_tabs.add_theme_constant_override("separation", 6)
		vbox.add_child(_side_tabs)
		vbox.move_child(_side_tabs, 0)
		# Meclis diyagramının yeri (sadece Hükümet sekmesinde görünür).
		_parl_slot = Control.new()
		_parl_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(_parl_slot)
		vbox.move_child(_parl_slot, 1)
		# HÜKÜMET ONAYI: meclisin hemen altında.
		_approval_gauge = ApprovalGauge.new()
		vbox.add_child(_approval_gauge)
		vbox.move_child(_approval_gauge, 2)
		# EKONOMİ ÖZETİ: onayın altında (sadece Hükümet sekmesinde).
		_economy_panel = EconomyPanel.new()
		vbox.add_child(_economy_panel)
		vbox.move_child(_economy_panel, 3)
		_economy_panel.refresh()
	_refresh_side_tabs()

var _score_scroll: ScrollContainer
var _score_box: VBoxContainer
const SIDE_TAB_TITLES := ["HÜKÜMET", "LOG", "SEÇİLİ"]
const SIDE_TAB_ICONS := ["bank", "menu", "target"]
const SIDE_TAB_SELECTED := 2

## SKOR TABLOSU (sol sütun): zemin, sekmeler, VEKİL listesi (kaydırılabilir)
## ve PUAN tablosu.
var _board_bg: Panel
var _board_scroll: ScrollContainer

func _ensure_board() -> void:
	if _board_bg != null:
		return
	_board_bg = Panel.new()
	_board_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiSkin.skin_panel(_board_bg)
	add_child(_board_bg)
	move_child(_board_bg, 1)
	var box := player_panel_list.get_parent() as VBoxContainer
	_board_scroll = SmoothScrollContainer.new()
	_board_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_board_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_board_scroll)
	box.move_child(_board_scroll, player_panel_list.get_index())
	box.remove_child(player_panel_list)
	player_panel_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_board_scroll.add_child(player_panel_list)
	_score_scroll = SmoothScrollContainer.new()
	_score_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_score_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_score_scroll.hide()
	_score_box = VBoxContainer.new()
	_score_box.add_theme_constant_override("separation", 4)
	_score_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_score_scroll.add_child(_score_box)
	box.add_child(_score_scroll)

## Puan tablosu: siyasetçiler puana göre sıralı; satırda sıra, parti rengi,
## siyasetçi ve partisi, puan. (0.0.313: ulusal puan oyuncuya gösterilmez.)
## Bir durum güncellemesinde birkaç sinyal aynı paneli yeniden kuruyordu
## (kare başına 20-35 ms); artık kare sonunda BİR kez kurulur (performans).
func _refresh_score_table() -> void:
	if _deferred_ui.has("_refresh_score_table"):
		return
	_deferred_ui["_refresh_score_table"] = true
	_run_deferred_ui.call_deferred("_refresh_score_table")

func _refresh_score_table_now() -> void:
	if _score_box == null or not _score_scroll.visible:
		return
	for child in _score_box.get_children():
		child.queue_free()
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	var title := _section_label(L.t("SİYASETÇİ"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var score_head := _section_label("PUAN")
	score_head.custom_minimum_size = Vector2(46, 0)
	score_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	header.add_child(score_head)
	_score_box.add_child(header)
	var ids: Array = _ordered_peer_ids().duplicate()
	ids.sort_custom(func(a, b): return GovernmentManager.score_of(int(a)) > GovernmentManager.score_of(int(b)))
	var me := multiplayer.get_unique_id()
	for i in ids.size():
		var peer_id := int(ids[i])
		var pid := CardManager.party_of(peer_id)
		var party: Dictionary = PartyManager.data_of(pid)
		var row := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color("FFF1CC") if peer_id == me else UiTheme.PANEL_DARK
		style.border_color = party.get("bg_color", Color.GRAY)
		style.border_width_left = 4
		style.content_margin_left = 6
		style.content_margin_right = 6
		style.content_margin_top = 3
		style.content_margin_bottom = 3
		UiSkin.apply_style(row, "panel", style)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		row.add_child(line)
		var rank := _table_value(str(i + 1), 16.0, UiTheme.TEXT_DIM, 11)
		line.add_child(rank)
		line.add_child(PartyBadge.medal(party, 26.0))
		var names := VBoxContainer.new()
		names.add_theme_constant_override("separation", -3)
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(names)
		var person := PoliticianPresets.display_name(peer_id)
		var name_label := _avatar_label(person, _fit_font_size(person, 150.0, 12, 8), UiTheme.HEAD if peer_id == me else UiTheme.TEXT)
		name_label.clip_text = false
		name_label.add_theme_font_override("font", UiTheme.mono(true))
		names.add_child(name_label)
		var party_text := L.t("Bağımsız") if PartyManager.is_independent(pid) else String(party.get("name", "?"))
		if CardManager.is_party_member(peer_id):
			party_text += L.t(" · üye")
		names.add_child(_avatar_label(party_text, 10, UiTheme.TEXT_MUTED))
		line.add_child(_table_value(str(GovernmentManager.score_of(peer_id)), 46.0, UiTheme.HEAD, 13))
		_score_box.add_child(row)

func _on_side_tab(index: int) -> void:
	if index == SIDE_TAB_SELECTED:
		return  # "Seçili" bir il ya da partiye dokununca açılır
	var changed := _side_tab != index
	_side_tab = index
	_hide_profile()
	if _province_panel != null and _province_panel.embedded_mode:
		_province_panel.hide()
	_refresh_side_tabs()
	# 0.0.386: yeni sekmenin içeriği yumuşakça belirir.
	if changed:
		for node in [government_vbox, _event_log]:
			if node != null and node.visible:
				UiMotion.fade_in(node, 0.18, 6.0)

func _refresh_side_tabs() -> void:
	if _side_tabs == null:
		return
	var selected_open := _left_dock != null and _left_dock.visible
	var active := SIDE_TAB_SELECTED if selected_open else _side_tab
	for i in _side_tabs.get_child_count():
		var tab := _side_tabs.get_child(i) as Button
		_style_tab_button(tab, i == active, true)
		tab.disabled = i == SIDE_TAB_SELECTED and not selected_open
		_tint_tab_icon(tab, i == active)
	if not selected_open:
		government_vbox.visible = _side_tab == 0
		# Log ayrı sekmede: Hükümet sekmesinde yok.
		if _event_log != null:
			_event_log.visible = _side_tab == 1
	if _parl_slot != null:
		_parl_slot.visible = not selected_open and _side_tab == 0
	if _economy_panel != null:
		# Oylamada meclis yuvası büyür: ekonomi kutusu yer açar (hükümet bilgisi
		# 720p'de de görünür kalsın), oylama bitince geri gelir.
		_economy_panel.visible = not selected_open and _side_tab == 0 			and GovernmentManager.phase != GovernmentManager.Phase.VOTING
	_refresh_approval()
	_sync_parliament_to_slot()


## Seçim yapılınca HERKESİN ekranında tetiklenir: ekran kararıp seçim
## sonuçları animasyon ekranına geçilir, oradan otomatik olarak buraya (yeni
## bir GameScreen örneğine) geri dönülür — dönüşte _ready() en güncel
## sonuçları _refresh_results_panels ile gösterir.
func _on_election_completed() -> void:
	# Seçim sonucu animasyonuna geçiyoruz. Hükümet kurma görevi aynı anda
	# atandığı için (bkz. CardManager._finish_round_if_needed), aşağıdaki
	# bayrak olmadan _on_government_phase_changed hemen devreye girip görevli
	# oyuncuyu DOĞRUDAN hükümet kurma ekranına atıyordu — o oyuncu seçim
	# sonuçlarını hiç görmüyordu. Bayrak sayesinde önce sonuçlar oynuyor,
	# GameScreen'e dönüldüğünde _ready() içindeki kontrol görevi devralıyor.
	_leaving_for_results = true
	# Ekran donar: kararma sürerken paneller yeni meclisi / hükümet görevini
	# gösterse de görünmez (seçimden önce sonucu ele veriyordu).
	if _event_fx != null and _event_fx.is_playing():
		await _event_fx.drained
	# 0.0.359: seçim gecesinden önce dönemin büyük olayları tek ekranda.
	var briefing_items := ElectionBriefing.collect()
	if is_inside_tree() and not briefing_items.is_empty():
		var briefing := ElectionBriefing.new()
		add_child(briefing)
		briefing.present(briefing_items)
		await briefing.finished
	if is_inside_tree():
		SceneTransition.freeze_and_fade_to_scene("res://scenes/ElectionResults.tscn")

## 0.0.371: başkanlık ikinci turu (ya da yeniden aday gösterme sandığı) da
## kendi seçim gecesinde sayılır: yalnız başkanlık ekranı, brifing yok.
func _on_runoff_completed() -> void:
	_leaving_for_results = true
	_close_pres_panel()
	if _event_fx != null and _event_fx.is_playing():
		await _event_fx.drained
	if is_inside_tree():
		SceneTransition.freeze_and_fade_to_scene("res://scenes/ElectionResults.tscn")

## Seçimsiz bir tur bitti: hükümet puanlarını aldı, yeni tur başladı.
func _on_round_advanced() -> void:
	_refresh_game_settings_label()
	_refresh_score_panel()
	_refresh_government_panel()

func _on_game_over() -> void:
	_refresh_score_panel()
	if _game_over_overlay != null and is_instance_valid(_game_over_overlay):
		return
	# 0.0.305: oyun bittiği an jenerik müziği başlar ve oyun sonu sahneleri
	# (ünvanlar, siyasi yolculuk, perde arkası, seçim grafiği, kürsü) oynar.
	_game_over_overlay = EndgameSequence.new()
	add_child(_game_over_overlay)
	AudioManager.play_music("credits")

func _on_proposal_resolved(accepted: bool, kind: String, proposer_id: int) -> void:
	# Sonuç metni olay loguna CardManager üzerinden düşer; büyük sonuçlar ayrıca
	# gazete manşeti olur.
	_headline_for_proposal(accepted, kind, proposer_id)
	if accepted and kind == GovernmentManager.KIND_CONSTITUTION:
		_refresh_constitution_section()

# --- OLAY GAZETESİ (EventFx, 0.0.179) -------------------------------------------
## Büyük olaylar gazete manşeti olarak sunulur. Sadece GÖSTERİM: veriler oyun
## durumundan okunur (olay zaten uygulanmıştır), hiçbir şey değiştirilmez.
var _event_fx: EventFx

func _build_event_fx() -> void:
	_event_fx = EventFx.new()
	add_child(_event_fx)
	CardManager.event_presented.connect(_headline_for_event)
	GovernmentManager.coalition_changed.connect(_headline_for_coalition)
	tree_exiting.connect(_event_fx.skip_all)
	# Afet seçim gecesinde başladıysa gazetesi oyun ekranına dönünce oynar.
	if CardManager.has_disaster():
		get_tree().create_timer(0.8).timeout.connect(func(): _headline_for_disaster(CardManager.active_disaster()))
	_refresh_disaster.call_deferred()

func _fx_party_name(peer_id: int) -> String:
	return String(PartyManager.data_of(peer_id).get("name", "?"))

## Kart ve parti olayları (CardManager.event_presented).
func _headline_for_event(event: Dictionary, version: int) -> void:
	if event.has("disaster"):
		_headline_for_disaster(event["disaster"])
	var type := String(event.get("type", ""))
	var message := String(event.get("message", ""))
	var key := "cm|%s|%s" % [str(event.get("news_id", version)), type]
	match type:
		"played":
			var card := String(event.get("card", ""))
			var target := int(event.get("target", -1))
			var actor := int(event.get("peer_id", -1))
			match card:
				CardPresets.REPUTATION_CARD_TYPE:
					_event_fx.present(key, {"headline": L.t("SİYASETİ SARSAN KASET!"), "subtitle": message,
						"art": CardPresets.get_card_texture(card), "party": target, "accent": UiTheme.RED,
						"style": "scandal", "status": L.t("İTİBAR SUİKASTI")})
				CardPresets.REBELLION_CARD_TYPE:
					_event_fx.present(key, {"headline": L.t("PARTİDE ÇATLAK BÜYÜYOR!"), "subtitle": message,
						"art": CardPresets.get_card_texture(card), "party": target,
						"accent": PartyManager.data_of(target).get("bg_color", UiTheme.GREEN_DARK),
						"style": "conflict", "status": L.t("İÇ KARIŞIKLIK")})
				CardPresets.STEAL_STRONG_CARD_TYPE:
					if bool(event.get("seats_changed", false)):
						_event_fx.present(key, {"headline": L.t("MECLİSTE DENGELER DEĞİŞTİ!"), "subtitle": message,
							"art": CardPresets.get_card_texture(card), "party": actor, "accent": UiTheme.GOLD,
							"status": L.t("VEKİL TRANSFERİ")})

## Meclis oylamalarının büyük sonuçları (gensoru, erken seçim, güvenoyu, anayasa).
func _headline_for_proposal(accepted: bool, kind: String, proposer_id: int) -> void:
	var reason := GovernmentManager.last_resolution_reason
	var key := "gm|%s|%d|%d|%d|%d" % [kind, proposer_id, int(accepted), CardManager.round_number, reason.hash()]
	match kind:
		GovernmentManager.KIND_CENSURE:
			if accepted:
				_event_fx.present(key, {"headline": L.t("HÜKÜMET GENSORUYLA DÜŞTÜ!"), "subtitle": reason,
					"party": proposer_id, "accent": UiTheme.RED, "stamp": L.t("DÜŞTÜ"), "sound": "vote_no",
					"status": L.t("GENSORU KABUL")})
			else:
				_event_fx.present(key, {"headline": L.t("HÜKÜMET GENSORUYU ATLATTI"), "subtitle": reason,
					"party": GovernmentManager.main_gov_peer_id, "accent": UiTheme.GREEN_DARK,
					"stamp": L.t("AYAKTA"), "sound": "vote_yes", "status": L.t("GENSORU REDDEDİLDİ")})
		GovernmentManager.KIND_EARLY:
			if accepted:
				_event_fx.present(key, {"headline": L.t("ÜLKE YENİDEN SANDIĞA GİDİYOR!"), "subtitle": reason,
					"art": CardPresets.get_card_texture(CardPresets.EARLY_ELECTION_CARD_TYPE), "party": proposer_id,
					"accent": UiTheme.GOLD_DIM, "stamp": L.t("ERKEN SEÇİM")})
		GovernmentManager.KIND_GOVERNMENT:
			if accepted:
				_event_fx.present(key, {"headline": L.t("YENİ HÜKÜMET GÜVENOYU ALDI!"), "subtitle": reason,
					"party": proposer_id, "accent": UiTheme.GREEN_DARK, "stamp": L.t("GÜVENOYU"),
					"sound": "law_passed"})
		GovernmentManager.KIND_CONSTITUTION:
			if accepted:
				_event_fx.present(key, {"headline": L.t("ANAYASA DEĞİŞTİ!"), "subtitle": reason,
					"party": proposer_id, "accent": UiTheme.PURPLE, "stamp": L.t("KABUL"), "sound": "law_passed"})

## Koalisyondan çekilme (GovernmentManager.coalition_changed). Aynı sinyal
## "ortaklar anlaştı" için de gelir; sadece çekilme manşet olur.
func _headline_for_coalition(text: String) -> void:
	if not _is_withdrawal_text(text):
		return
	_event_fx.present("co|%d|%d" % [CardManager.round_number, text.hash()], {
		"headline": L.t("KOALİSYONDA YOLUN SONU!"), "subtitle": text,
		"party": GovernmentManager.main_gov_peer_id, "accent": UiTheme.RED_DARK, "style": "conflict",
		"status": L.t("KOALİSYON")})

## Çekilme metni host'un dilinde gelir: bütün dillerdeki kalıpla karşılaştırılır.
static func _is_withdrawal_text(text: String) -> bool:
	var template := "%s koalisyondan çekildi: %s.%s%s%s"
	var fragments: Array = [template.split("%s")[1]]
	for locale in L.LOCALES:
		var translation := TranslationServer.get_translation_object(locale)
		if translation != null:
			var translated := String(translation.get_message(template))
			if translated != "" and translated.split("%s").size() > 1:
				fragments.append(translated.split("%s")[1])
	for fragment in fragments:
		if String(fragment).strip_edges() != "" and text.contains(String(fragment)):
			return true
	return false

## Seçim gecesinden dönünce: kesin sonuç manşeti (birinci parti, vekil, oy).
## OLAY LOGU: sol panelde hükümet bilgisi ile sıra göstergesi arasındaki boşluk.
## (Eski üst bant yazısı kaldırıldı; her olay ve uyarı buraya düşer.)
func _build_event_log() -> void:
	_event_log = EventLogPanel.new()
	_event_log.name = L.t("EventLog")
	_event_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var spacer := left_panel.get_node_or_null("LeftMargin/LeftScroll/LeftVBox/TurnSpacer")
	if spacer != null:
		spacer.get_parent().add_child(_event_log)
		spacer.get_parent().move_child(_event_log, spacer.get_index())
		spacer.hide()
	else:
		add_child(_event_log)
	_event_log.focus_requested.connect(_focus_log_entry)

## Oyuncuya kişisel uyarı/ipucu: log'a sistem satırı olarak düşer.
func _show_toast(text: String) -> void:
	CardManager.log_event(text, -1, "", "hint")

## Log satırındaki odak düğmesi: harita ile yakınlaşır (FOCUS_MOVE), bölge
## hamleyi yapanın renginde parlar (FOCUS_HOLD), sonra harita eski yerine döner.
func _focus_log_entry(entry: Dictionary) -> void:
	var province_id := String(entry.get("province", ""))
	if province_id == "" or _map_clip == null:
		return
	if _focus_tween != null and _focus_tween.is_running():
		_focus_tween.kill()
	var base_scale := _map_fit_scale
	var zoom := base_scale * FOCUS_ZOOM
	var target := _map_clip.size * 0.5 - GameMap.center_of(province_id) * zoom
	# Harita kutusunun dışına fazla taşmasın.
	var min_pos := _map_clip.size - GameMap.map_size() * zoom
	target = Vector2(clampf(target.x, min_pos.x, 0.0), clampf(target.y, min_pos.y, 0.0))
	var hold := maxf(FOCUS_HOLD, _map_fx_duration(entry))
	_focus_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_focus_tween.set_parallel(true)
	_focus_tween.tween_property(map_holder, "scale", Vector2(zoom, zoom), FOCUS_MOVE)
	_focus_tween.tween_property(map_holder, "position", target, FOCUS_MOVE)
	_focus_tween.chain().tween_callback(_pulse_logged_province.bind(entry))
	_focus_tween.chain().tween_interval(hold)
	_focus_tween.chain().tween_property(map_holder, "scale", Vector2(base_scale, base_scale), FOCUS_MOVE)
	_focus_tween.parallel().tween_property(map_holder, "position", Vector2.ZERO, FOCUS_MOVE)

## Açık kongre gecesi (tur başı sunumu onun bitmesini bekler).

## KONGRE GECESİ: herkesin ekranında, seçim gecesi tarzında.
## Haritada bir hamle olunca (ili olan her log kaydı) ilin üstünde, log
## kaydına dokununca oynayan animasyonun YAKINLAŞTIRMASIZ hâli oynar.
func _pulse_logged_province(entry: Dictionary) -> void:
	var province_id := String(entry.get("province", ""))
	if province_id == "" or map_holder == null:
		return
	var color: Color = PartyManager.data_of(int(entry.get("peer_id", -1))).get("bg_color", UiTheme.GOLD)
	# 0.0.353: hamlenin kendi animasyonu (miting, yatırım, teşkilat, yardım);
	# türü olmayan kayıtlarda eski parıltı.
	if _ensure_map_fx().play(String(entry.get("kind", "")), province_id, color, entry.get("fx", {})):
		return
	map_holder.pulse_province(province_id, color, _focus_icon(String(entry.get("kind", ""))), FOCUS_HOLD)

var _map_fx: MapFx

func _ensure_map_fx() -> MapFx:
	if _map_fx == null:
		_map_fx = MapFx.new()
		_map_fx.name = "MapFx"
		map_holder.add_child(_map_fx)
	return _map_fx

## Odak yakınlaşmasında harita, animasyon bitene kadar yakın kalır.
func _map_fx_duration(entry: Dictionary) -> float:
	match String(entry.get("kind", "")):
		"miting":
			return 2.3
		"invest":
			return 2.6
		"organization", CardPresets.EPIC_ORGANIZATION:
			return 2.8 if int((entry.get("fx", {}) as Dictionary).get("level", 1)) >= 3 else 1.8
		"aid":
			return 2.4
	return 0.0

static func _focus_icon(kind: String) -> String:
	match kind:
		"miting":
			return "mic"
		CardPresets.EPIC_ORGANIZATION:
			return "flag"
		"karalama":
			return "megaphone"
		"kaset":
			return "tape"
		"invest":
			return "factory"
		"organization":
			return "flag"
	return "pin"

## Tur / kurma / oylama sayaçları. Yazılar sadece gösterilen saniye değişince
## yenilenir (her karede label yeniden yazılmasın).
func _refresh_countdowns() -> void:
	var key := int(ceil(CardManager.turn_seconds_left())) * 1000 + int(ceil(GovernmentManager.phase_seconds_left()))
	if key == _last_countdown_key:
		return
	_last_countdown_key = key
	_update_turn_indicator_text()
	proposal_label.text = GovernmentHud.proposal_status_text(multiplayer.get_unique_id())
	if _waiting_overlay != null and _waiting_overlay.visible:
		_refresh_waiting_overlay()

## Seçim sonuçları artık sağdaki EVRENSEL PARTİ TABLOSUNDA (sekmeler) —
## ayrı bir "son seçim" paneli yok.
func _refresh_results_panels() -> void:
	if _leaving_for_results:
		return
	_rebuild_player_panel()
	_refresh_parliament_diagram()
	_refresh_map_seat_markers()
	_refresh_province_winner_colors()

## Parlamento diyagramı: koltuklar parti renginde; oylama sırasında oy vermiş
## partilerin koltukları verdikleri oyun rengine (EVET/ÇEKİMSER/HAYIR) bürünür.
## Parti sırası sabit kalır, koltuklar yer değiştirmez.
## Bir durum güncellemesinde birkaç sinyal aynı paneli yeniden kuruyordu
## (kare başına 20-35 ms); artık kare sonunda BİR kez kurulur (performans).
func _refresh_parliament_diagram() -> void:
	if _deferred_ui.has("_refresh_parliament_diagram"):
		return
	_deferred_ui["_refresh_parliament_diagram"] = true
	_run_deferred_ui.call_deferred("_refresh_parliament_diagram")

func _refresh_parliament_diagram_now() -> void:
	var ids: Array = CardManager.last_seats.keys()
	ids.sort_custom(func(a, b):
		return float(CardManager.last_vote_shares.get(a, 0.0)) > float(CardManager.last_vote_shares.get(b, 0.0)))
	var voting := GovernmentManager.is_voting()
	var entries: Array = []
	for peer_id in ids:
		var color: Color = PartyManager.data_of(peer_id).get("bg_color", Color(0.5, 0.5, 0.5))
		var seats := int(CardManager.last_seats[peer_id])
		# İki kişilik partide genel başkan 2/3'ünü, yardımcı 1/3'ünü yönetir:
		# her parça kendi verdiği oyun rengine bürünür.
		var deputy := PartyManager.deputy_of(int(peer_id))
		var parts: Array = [[int(peer_id), seats]]
		if voting and deputy != -1:
			var leader_part := GovernmentManager.vote_weight(int(peer_id))
			parts = [[int(peer_id), leader_part], [deputy, seats - leader_part]]
		for part in parts:
			var part_color := color
			if voting and GovernmentManager.votes.has(part[0]):
				part_color = VOTE_COLORS[int(GovernmentManager.votes[part[0]])]
			entries.append({"seats": int(part[1]), "color": part_color})
	if entries.is_empty():
		# İlk seçimden önce: bembeyaz, boş bir meclis (yasa dairesi buraya sürüklenir).
		entries.append({"seats": CardManager.TOTAL_SEATS, "color": UiTheme.TEXT})
	parliament_diagram.set_results(entries)

## Oylar değişti: diyagram renkleri, profillerdeki oy etiketleri ve (oylanan
## hükümet için) sol panel güncellenir.
func _on_proposal_changed() -> void:
	_place_parliament_badge()
	_refresh_parliament_diagram()
	_rebuild_player_panel()
	_refresh_government_panel()

## Her ili, o ildeki milletvekili SAYISINDA (eşitlikte oy oranında) birinci
## olan partinin rengiyle boyar — eksen_projeksiyon/index.html'deki
## updateMapColors() kazanan-parti mantığının birebir portu: parti "baskın"
## (o ildeki koltukların yarısından fazlasını almışsa) daha doygun (alfa
## 0.8), sadece "çoğunluk" (yarıdan az ama en yüksek) ise daha soluk (alfa
## 0.6) boyanır.
func _refresh_province_winner_colors() -> void:
	_seat_layer_colors.clear()
	for province_id in CardManager.last_province_results.keys():
		var entry: Dictionary = CardManager.last_province_results[province_id]
		if entry.is_empty():
			continue
		var winner_id := -1
		var winner_seats := -1
		var winner_percent := -1.0
		var total_seats_here := 0
		for peer_id in entry.keys():
			var seats: int = entry[peer_id]["seats"]
			var percent: float = entry[peer_id]["percent"]
			total_seats_here += seats
			if seats > winner_seats or (seats == winner_seats and percent > winner_percent):
				winner_seats = seats
				winner_percent = percent
				winner_id = peer_id
		if winner_id == -1:
			continue
		# İlin rengi, salt çoğunluk olsun olmasın, DOĞRUDAN o ilde en çok
		# koltuğu alan partinin kendi rengi, tam opak.
		var party_color: Color = PartyManager.data_of(winner_id).get("bg_color", Color(0.5, 0.5, 0.5))
		party_color.a = 1.0
		# Konsept: il dolgusu parti renginin %82'si + beyaz (basılı tahta tonu).
		_seat_layer_colors[province_id] = party_color
	_apply_map_layer_colors()

## Harita üzerindeki il başına milletvekili noktalarını (SeatMarkers, bkz.
## Map.tscn/seat_markers.gd) son il bazlı sonuçlara göre günceller.
func _refresh_map_seat_markers() -> void:
	var seat_markers := map_holder.get_node_or_null("SeatMarkers")
	if seat_markers == null:
		return
	seat_markers.clear_all()
	# İlk seçimden önce de her ilin çıkaracağı vekiller sayılabilmeli.
	if CardManager.last_province_results.is_empty():
		var neutral := {}
		for province_id in GameMap.province_ids():
			var colors: Array = []
			colors.resize(GameMap.seat_counts().get(province_id, 0))
			colors.fill(Color.WHITE)
			neutral[province_id] = colors
		seat_markers.set_all(neutral)
		return
	for province_id in CardManager.last_province_results.keys():
		var entry: Dictionary = CardManager.last_province_results[province_id]
		var colors: Array = []
		for peer_id in entry.keys():
			var seats: int = entry[peer_id]["seats"]
			if seats <= 0:
				continue
			var color: Color = PartyManager.data_of(peer_id).get("bg_color", Color(0.5, 0.5, 0.5))
			for i in seats:
				colors.append(color)
		if not colors.is_empty():
			seat_markers.set_seats(province_id, colors)

## "Sonraki seçim" yazısı. Seçim BU turun sonundaysa bunu açıkça söyler:
## erken seçim takvimi 1. yarı sonlarına kaydırınca "2010 1. yarı · Sonraki
## seçim 2010" seçimin bitmiş bir yılda olduğu gibi okunuyordu (0.0.224).
func _next_election_text(next_election: int, colon: bool) -> String:
	if next_election == -1:
		return L.t("Başka seçim yok")
	# 0.0.371: başkanlık ikinci turu / yeniden aday gösterme turu genel seçim değildir.
	if not CardManager.finalists.is_empty() and not CardManager.early_election_pending:
		return L.t("Başkanlık ikinci turu bu dönemin sonunda")
	if CardManager.nominations_reopened and not CardManager.early_election_pending:
		return L.t("Başkanlık sandığı bu dönemin sonunda")
	if next_election <= CardManager.round_number:
		return L.t("Seçim bu dönemin sonunda")
	return (L.t("Sonraki seçim: %s") if colon else L.t("Sonraki seçim %s")) % GameRules.election_label(next_election)

func _refresh_game_settings_label() -> void:
	var next_election := CardManager.next_election_round()
	game_settings_label.text = L.t("%s  ·  Baraj %%%s\n%s") % [
		GameRules.period_label(mini(CardManager.round_number, GameRules.MAX_ROUNDS)),
		_format_threshold(MultiplayerManager.election_threshold),
		_next_election_text(next_election, true),
	]
	if MultiplayerManager.seat_method != MultiplayerManager.DEFAULT_SEAT_METHOD:
		game_settings_label.text += L.t("\nSayım: ") + ElectionModel.method_title(MultiplayerManager.seat_method)
	_refresh_band_date()

func _format_threshold(value: float) -> String:
	if is_equal_approx(value, round(value)):
		return str(int(round(value)))
	return "%.1f" % value

## Anayasa paketi meclise sunulur (2/3 gerekir).
func _on_constitution_pressed() -> void:
	CardManager.propose_constitution({"threshold": _constitution_threshold, "interval": _constitution_interval,
		"seat_method": _constitution_method, "province_seats": _constitution_province_seats,
		"national_seats": _constitution_national_seats})
	_close_law_page()

func _on_pass_pressed() -> void:
	CardManager.pass_turn()

## Seçilen (ya da sürüklenen kartın altındaki) ili koyulaştırır; "" önceki
## vurguyu kaldırır. İlin taban rengi (_province_base_colors) geri yüklenir.
func _highlight_province(province_id: String) -> void:
	if _hovered_province_id != "":
		map_holder.set_province_color(_hovered_province_id, _province_base_colors.get(_hovered_province_id, Color(0, 0, 0, 0)))
	_hovered_province_id = province_id
	if province_id != "":
		var base: Color = _province_base_colors.get(province_id, Color(0, 0, 0, 0))
		# Dokunmatikte imleç yok: seçili il açıkça belli olsun.
		if base.a > 0.0:
			map_holder.set_province_color(province_id, base.darkened(0.45 if base.get_luminance() < 0.85 else 0.3))
		else:
			map_holder.set_province_color(province_id, Color(UiTheme.INK.r, UiTheme.INK.g, UiTheme.INK.b, 0.6))

func _on_parties_updated() -> void:
	_rebuild_player_panel()
	_apply_map_layer_colors()
	_update_turn_indicator()
	if _profile_peer_id != -1:
		_show_tooltip_for(_profile_peer_id)

func _ordered_peer_ids() -> Array:
	# Oynama sırası CardManager.turn_order'da (oyun başında host tarafından
	# rastgele belirlenir); henüz gelmediyse (örn. tek başına test) katılma
	# sırasına düşer.
	if not CardManager.turn_order.is_empty():
		return CardManager.turn_order
	return MultiplayerManager.players.keys()

## ÜÇ SEKME: tablonun hangi sütunları göstereceğini seçen dikdörtgen butonlar.
func _build_player_tabs() -> void:
	_player_tab_buttons.clear()
	for child in player_tabs.get_children():
		child.queue_free()
	for i in PLAYER_TAB_TITLES.size():
		var button := Button.new()
		# Konsept D: dar pul sütununda yazı yok; VEKİL meclis, PUAN grafik simgesi.
		button.text = ""
		button.tooltip_text = PLAYER_TAB_TITLES[i]
		button.icon = UiIcons.texture("parl" if i == 0 else "chart", 40)
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 16)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.focus_mode = Control.FOCUS_NONE
		button.clip_text = true
		button.custom_minimum_size = Vector2(0, PLAYER_TAB_HEIGHT)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", UiTheme.FS_TINY)
		button.pressed.connect(_on_player_tab_pressed.bind(i))
		player_tabs.add_child(button)
		_player_tab_buttons.append(button)
	_refresh_player_tabs()

func _on_player_tab_pressed(index: int) -> void:
	if _player_tab == index:
		return
	_player_tab = index
	_refresh_player_tabs()
	_apply_layout()
	_rebuild_player_panel()

func _refresh_player_tabs() -> void:
	for i in _player_tab_buttons.size():
		var button := _player_tab_buttons[i] as Button
		_style_tab_button(button, i == _player_tab, true)
		button.custom_minimum_size.x = 0
		_tint_tab_icon(button, i == _player_tab)

## Simgeli sekme: seçili lacivert zeminde açık, pasif açık mavi zeminde soluk.
func _tint_tab_icon(button: Button, active: bool) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var box := button.get_theme_stylebox(state)
		if box != null:
			box.set("content_margin_left", 4.0)
			box.set("content_margin_right", 4.0)
	for key in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color", "icon_disabled_color"]:
		button.add_theme_color_override(key, UiTheme.INK_TEXT if active else UiTheme.TEXT_MUTED)

## Tablonun sütun başlıkları: parti adının sağında, satırlarla aynı hizada.
func _build_player_header() -> Control:
	# Satır kartlarının iç boşluğuyla aynı hizada dursun diye kenar payı.
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(row)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.custom_minimum_size = Vector2(1, 0)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	for column in PLAYER_TAB_COLUMNS[_player_tab]:
		row.add_child(_table_value(String(column[0]), float(column[1]), UiTheme.TEXT_DIM, UiTheme.FS_TINY))
	return margin

## Tablodaki bir sayı hücresi: monospace, sağa yaslı, sabit genişlikte.
func _table_value(text: String, width: float, color: Color, size: int = UiTheme.FS_SMALL) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(width, 0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.add_theme_font_override("font", UiTheme.mono())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

## Açık sekmeye göre bu partinin sayı hücreleri.
func _player_row_values(peer_id: int, is_self: bool) -> Array:
	match _player_tab:
		1:
			var pid := CardManager.party_of(peer_id)
			var percent: float = float(CardManager.last_vote_shares.get(pid, 0.0))
			var won: int = int(CardManager.election_seats.get(pid, CardManager.last_seats.get(pid, 0)))
			var below: bool = not CardManager.last_vote_shares.is_empty() 				and not CardManager.passed_threshold.has(pid)
			return [
				_table_value(L.t("%%%.1f") % percent, 56.0, UiTheme.RED if below else UiTheme.TEXT),
				_table_value(str(won), 50.0, UiTheme.TEXT_MUTED),
			]
		2:
			var now: int = int(CardManager.last_seats.get(CardManager.party_of(peer_id), 0))
			return [
				_table_value(str(now), 46.0, UiTheme.TEXT_MUTED),
				_table_value(str(GovernmentManager.score_of(peer_id)), 44.0, UiTheme.TEXT),
			]
		_:
			# PARA GİZLİ: kimse rakibinin kasasını göremez.
			if is_self:
				return [_table_value(GameRules.money(CardManager.funds_of(peer_id)), 58.0, UiTheme.MONEY)]
			return [_table_value("·", 58.0, UiTheme.TEXT_DIM)]

## Bir durum güncellemesinde birkaç sinyal aynı paneli yeniden kuruyordu
## (kare başına 20-35 ms); artık kare sonunda BİR kez kurulur (performans).
func _rebuild_player_panel() -> void:
	if _deferred_ui.has("_rebuild_player_panel"):
		return
	_deferred_ui["_rebuild_player_panel"] = true
	_run_deferred_ui.call_deferred("_rebuild_player_panel")

func _rebuild_player_panel_now() -> void:
	if player_panel_list == null:
		return
	_ensure_board()
	if player_tabs != null:
		player_tabs.show()
	var party_ids := _ordered_party_ids()
	player_panel_list.columns = 1
	player_panel_list.add_theme_constant_override("v_separation", int(PLAQUE_GAP))
	var panel := get_node_or_null("PlayerPanel") as Control
	if panel != null:
		panel.clip_contents = true
	var inner := _board_inner()
	var list_height: float = inner.size.y - PLAYER_TAB_HEIGHT - BOARD_TAB_GAP
	var plaque_height: float = clampf((list_height + PLAQUE_GAP) / maxf(1.0, party_ids.size()) - PLAQUE_GAP, 44.0, PLAQUE_HEIGHT)
	var box := player_panel_list.get_parent().get_parent() as VBoxContainer
	if box != null:
		box.add_theme_constant_override("separation", int(BOARD_TAB_GAP))
	if player_tabs != null:
		player_tabs.add_theme_constant_override("separation", 6)
	# Satırlar sığıyorsa kaydırma kutusu kırpmaz: görev işaretleri satırın
	# üst kenarından taşar (konsept F).
	var fits: bool = party_ids.size() * (plaque_height + PLAQUE_GAP) - PLAQUE_GAP <= list_height + 0.5
	_board_scroll.clip_contents = not fits
	var existing := {}
	for child in player_panel_list.get_children():
		existing[child.get_meta("peer_id", -1)] = child
	for index in party_ids.size():
		var pid: int = party_ids[index]
		var key := _plaque_key(pid, inner.size.x)
		var plaque: Control = existing.get(pid)
		if plaque == null or plaque.get_meta("plaque_key", []) != key:
			if plaque != null:
				player_panel_list.remove_child(plaque)
				plaque.queue_free()
			plaque = _build_plaque(pid, inner.size.x)
			plaque.set_meta("plaque_key", key)
			player_panel_list.add_child(plaque)
		plaque.custom_minimum_size.y = plaque_height
		player_panel_list.move_child(plaque, index)
		existing.erase(pid)
	for child in existing.values():
		player_panel_list.remove_child(child)
		child.queue_free()
	_board_scroll.visible = _player_tab == 0
	_score_scroll.visible = _player_tab == 1
	_refresh_score_table()
	# Panel yeniden kuruldu: hedef seçme vurguları yeni düğümlere uygulanmalı.
	_refresh_target_highlights()

## Only inputs used by _build_plaque; snapshots must survive in-place mutations.
func _plaque_key(pid: int, width: float) -> Array:
	var party := PartyManager.data_of(pid)
	var members := PartyManager.members_of(pid)
	var people := []
	for member in members:
		people.append([PoliticianPresets.display_name(int(member)), MultiplayerManager.is_away(int(member))])
	return [width, multiplayer.get_unique_id(), TranslationServer.get_locale(),
		party.get("name"), party.get("bg_color"), party.get("icon_index"), party.get("icon_color"),
		PartyManager.is_independent(pid), members.duplicate(), people,
		# Sıra bu partide mi (kimin sırası olduğu değil): sıra geçince yalnız
		# eski ve yeni sahibin satırı yeniden kurulur (0.0.385).
		not CardManager.turn_order.is_empty() and (members if not members.is_empty() else [pid]).has(CardManager.current_turn_peer_id()), CardManager.last_seats.get(pid),
		CardManager.last_vote_shares.duplicate(), CardManager.populism_rounds_left(pid),
		MultiplayerManager.away_mode,
		GovernmentManager.has_government(), CardManager.is_government_party(pid),
		GovernmentManager.main_gov_peer_id, GovernmentManager.is_voting(),
		GovernmentManager.eligible_voter_ids(), GovernmentManager.votes.duplicate(),
		PoliticianPresets.display_name(pid), CardManager.president, _candidacy_of(pid)]

## Partinin başkanlık seçimindeki yeri: [tür, desteklenen aday]. Tür boşsa
## çip yok (başkanlık seçimi yok ya da parti seçime girmiyor).
func _candidacy_of(pid: int) -> Array:
	if not CardManager.presidential_ballot() or not CardManager._group_profiles().has(pid):
		return ["", -1]
	# 0.0.377: protokoller her an kurulur; çip yalnız protokol ortağında ya da
	# seçim turunda görünür.
	if not CardManager.election_this_round() and not CardManager.early_election_pending 			and CardManager.protocol_owner_of(pid) == -1 and CardManager.finalists.is_empty():
		return ["", -1]
	if CardManager.finalists.has(pid):
		return ["finalist", pid]
	var choice := CardManager.endorsement(pid)
	if choice == pid:
		return ["candidate", pid]
	if choice == -1:
		return ["neutral", -1]
	return ["endorse", choice]

## Son çizilen adaylık durumu: değişince çip "basılarak" belirir.
var _candidacy_shown: Dictionary = {}

func _candidacy_chip(pid: int, height: float) -> Control:
	var state := _candidacy_of(pid)
	var kind := String(state[0])
	var before = _candidacy_shown.get(pid, null)
	_candidacy_shown[pid] = state
	if kind == "":
		return null
	var chip := PresidentSeal.Chip.new()
	var party: Dictionary = PartyManager.data_of(pid)
	chip.party_color = party.get("bg_color", Color.GRAY)
	if kind == "endorse":
		var target: Dictionary = PartyManager.data_of(int(state[1]))
		chip.target_color = target.get("bg_color", Color.GRAY)
		chip.target_icon = PartyPresets.get_icon_texture(int(target.get("icon_index", 0)), 64) if target.has("icon_index") else null
	chip.setup(kind, height)
	match kind:
		"candidate":
			chip.tooltip_text = L.t("Başkan adayı çıkarıyor")
		"finalist":
			chip.tooltip_text = L.t("Başkanlık ikinci turunda")
		"endorse":
			chip.tooltip_text = L.t("Başkan adayı olarak %s partisini destekliyor") % CardManager._party_name(int(state[1]))
		_:
			chip.tooltip_text = L.t("Başkanlık seçiminde tarafsız")
	if before != null and before != state:
		chip.stamp.call_deferred()
	return chip

## Plaket sırası: oyun sırasına göre partiler (iki kişilik parti bir kez).
func _ordered_party_ids() -> Array:
	var ids: Array = []
	for peer_id in _ordered_peer_ids():
		var pid := CardManager.party_of(int(peer_id))
		if not ids.has(pid):
			ids.append(pid)
	return ids

## PARTİ PLAKETİ (üst şerit, tek satır): logo · parti adı (+ PM/HÜK, SEN,
## POP, oy etiketleri) ve genel başkan · sağda vekil ve oy oranı. Altında
## parti renginde çizgi; sırası gelen partide çizgi altın, zemin açık.
## Plaketteki başkan mührünün yüksekliği (0.0.380: 26'dan büyütüldü).
const PRESIDENT_CHIP_H := 44.0

func _build_plaque(pid: int, width: float) -> Control:
	return _build_party_row(pid, width)

## KONSEPT F PARTİ SATIRI: açık mavi satır (r14), pul 42, ad (15) ve parti
## renginde vekil sayısı (24). Kendi partinde ve sırası gelen partide içte 3 px
## parti renginde halka; sol üstte görev işareti (BB taç, HÜK bina, başkan
## mühür), sağ üstte oy durumu. Lider ve oy oranı ipucunda.
func _build_party_row(pid: int, width: float) -> Control:
	var me := multiplayer.get_unique_id()
	var party: Dictionary = PartyManager.data_of(pid)
	var color: Color = party.get("bg_color", Color(0.5, 0.5, 0.5))
	var members: Array = PartyManager.members_of(pid)
	if members.is_empty():
		members = [pid]
	var current := CardManager.current_turn_peer_id()
	var is_turn := not CardManager.turn_order.is_empty() and members.has(current)
	var mine := members.has(me)
	var card := Control.new()
	card.custom_minimum_size = Vector2(width, PLAQUE_HEIGHT)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = UiTheme.ROW
	style.set_corner_radius_all(14)
	style.anti_aliasing = true
	style.content_margin_left = 8
	style.content_margin_right = 12
	if mine or is_turn:
		style.border_color = color
		style.set_border_width_all(3)
	panel.add_theme_stylebox_override("panel", style)
	card.add_child(panel)
	if CardManager.populism_active(pid):
		var glow := PopulismGlow.new()
		glow.party_color = color
		glow.radius = 14.0
		glow.outset = Vector4.ZERO
		glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card.add_child(glow)
		card.move_child(glow, 0)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var badge := PartyBadge.build(party, Vector2(PLAQUE_BADGE, PLAQUE_BADGE), 128, mine)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2(PLAQUE_BADGE, PLAQUE_BADGE)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	var name_text := L.t("Bağımsız") if PartyManager.is_independent(pid) else String(party.get("name", "?"))
	var name_label := Label.new()
	name_label.text = name_text
	name_label.add_theme_font_override("font", UiTheme.mono(true))
	name_label.add_theme_font_size_override("font_size", 15)
	name_label.add_theme_color_override("font_color", UiTheme.TEXT)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(name_label)
	var has_seats: bool = CardManager.last_seats.has(pid)
	var seats_label := Label.new()
	seats_label.text = str(int(CardManager.last_seats.get(pid, 0))) if has_seats else "–"
	seats_label.add_theme_font_override("font", UiTheme.mono(true))
	seats_label.add_theme_font_size_override("font_size", 24)
	seats_label.add_theme_color_override("font_color", color)
	seats_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	seats_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(seats_label)
	# Görev işareti (sol üst, satırın kenarından taşar).
	var role_tip := ""
	var is_president := CardManager.president != -1 and CardManager.president == pid
	var mark: Control = null
	if is_president:
		var seal := PresidentSeal.Chip.new()
		seal.party_color = color
		seal.logo = PartyPresets.get_icon_texture(int(party.get("icon_index", 0)), 64) if party.has("icon_index") else null
		seal.setup("president", ROLE_MARK)
		mark = seal
		role_tip = L.t("BAŞKAN")
	elif GovernmentManager.has_government() and CardManager.is_government_party(pid):
		var is_pm := GovernmentManager.main_gov_peer_id == pid and CardManager.president == -1
		mark = _vote_chip(UiTheme.GOLD if is_pm else UiTheme.SOFT_GOLD, "crown" if is_pm else "bank", L.t("Başbakan") if is_pm else L.t("Hükümet ortağı"))
		role_tip = L.t("BB") if is_pm else L.t("HÜK")
	if mark != null:
		mark.position = Vector2(2, -4)
		mark.size = Vector2(ROLE_MARK, ROLE_MARK)
		mark.custom_minimum_size = Vector2(ROLE_MARK, ROLE_MARK)
		card.add_child(mark)
	# Oy durumu ya da uzakta (sağ üst).
	var corner: Control = null
	for member in members:
		if GovernmentManager.is_voting() and GovernmentManager.eligible_voter_ids().has(int(member)):
			var voted: bool = GovernmentManager.votes.has(int(member))
			var vote := int(GovernmentManager.votes.get(int(member), 0))
			corner = _vote_chip(VOTE_COLORS[vote] if voted else UiTheme.SLOT,
				({1: "check", 0: "dash", -1: "x"}[vote] if voted else "dots"),
				GovernmentManager.vote_text(vote) if voted else L.t("Oy bekleniyor"))
	if corner == null:
		for member in members:
			if MultiplayerManager.is_away(int(member)):
				corner = _vote_chip(UiTheme.RED, "clock", L.t("BOT") if MultiplayerManager.away_mode == MultiplayerManager.AWAY_BOT else L.t("PASİF"))
	if corner != null:
		corner.position = Vector2(width - ROLE_MARK - 2.0, -4)
		corner.size = Vector2(ROLE_MARK, ROLE_MARK)
		corner.custom_minimum_size = Vector2(ROLE_MARK, ROLE_MARK)
		card.add_child(corner)
	var lines := [name_text + ("  (" + L.t("sen") + ")" if mine else ""), PoliticianPresets.display_name(pid)]
	if CardManager.last_vote_shares.has(pid):
		lines.append(L.t("%%%.1f oy · %d vekil") % [float(CardManager.last_vote_shares[pid]), int(CardManager.last_seats.get(pid, 0))])
	if role_tip != "":
		lines.append(role_tip)
	if is_turn:
		lines.append(L.t("Sıra bu partide"))
	card.tooltip_text = "\n".join(lines)
	card.set_meta("peer_id", pid)
	var halo := Panel.new()
	halo.name = "TargetHalo"
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.set_border_width_all(3)
	ring.border_color = UiTheme.GOLD
	ring.set_corner_radius_all(17)
	ring.anti_aliasing = true
	halo.add_theme_stylebox_override("panel", ring)
	halo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	halo.offset_left = -3
	halo.offset_top = -3
	halo.offset_right = 3
	halo.offset_bottom = 3
	halo.visible = false
	card.add_child(halo)
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_on_target_party_clicked(pid)
	)
	return card

## Görev işareti çapı (konsept F: 18).
const ROLE_MARK := 18.0

const PARTY_PIN := 54.0

## KONSEPT D PARTİ PULU: yalnız logo ve sağ altında vekil sayısı. Sol üstte
## görev işareti (BB taç, hükümet ortağı bina, başkan mühür), sağ üstte oy
## durumu; sıra kimdeyse pulun çevresinde nabız halkası, popülizmde alev
## halkası. Ad, lider ve oy oranı ipucunda.
func _build_party_pin(pid: int, width: float) -> Control:
	var me := multiplayer.get_unique_id()
	var party: Dictionary = PartyManager.data_of(pid)
	var color: Color = party.get("bg_color", Color(0.5, 0.5, 0.5))
	var members: Array = PartyManager.members_of(pid)
	if members.is_empty():
		members = [pid]
	var current := CardManager.current_turn_peer_id()
	var is_turn := not CardManager.turn_order.is_empty() and members.has(current)
	var mine := members.has(me)
	var side := PARTY_PIN
	var card := Control.new()
	card.custom_minimum_size = Vector2(width, side + 6.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.position = Vector2((width - side) * 0.5, 3.0)
	holder.size = Vector2(side, side)
	card.add_child(holder)
	if is_turn:
		var pulse := Control.new()
		pulse.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pulse.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pulse.draw.connect(func():
			var c := pulse.size * 0.5
			pulse.draw_arc(c, side * 0.5 + 5.0, 0.0, TAU, 48, color, 3.0, true))
		holder.add_child(pulse)
		var tw := pulse.create_tween().set_loops()
		tw.tween_property(pulse, "modulate:a", 0.25, 0.7)
		tw.tween_property(pulse, "modulate:a", 1.0, 0.7)
	if CardManager.populism_active(pid):
		var glow := PopulismGlow.new()
		glow.party_color = color
		glow.radius = side * 0.5
		glow.outset = Vector4.ZERO
		holder.add_child(glow)
	var badge := PartyBadge.build(party, Vector2(side, side), 128, mine)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(badge)
	# Vekil sayısı: sağ altta beyaz hap.
	var has_seats: bool = CardManager.last_seats.has(pid)
	var seats := PanelContainer.new()
	seats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var seats_box := UiSkin.flat(UiTheme.PANEL, 99)
	seats_box.content_margin_left = 6
	seats_box.content_margin_right = 6
	seats_box.content_margin_top = 0
	seats_box.content_margin_bottom = 0
	seats.add_theme_stylebox_override("panel", seats_box)
	var seats_label := Label.new()
	seats_label.text = str(int(CardManager.last_seats.get(pid, 0))) if has_seats else "–"
	seats_label.add_theme_font_override("font", UiTheme.body_black())
	seats_label.add_theme_font_size_override("font_size", 13)
	seats_label.add_theme_color_override("font_color", UiTheme.INK)
	seats.add_child(seats_label)
	seats.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	seats.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	seats.grow_vertical = Control.GROW_DIRECTION_BEGIN
	seats.offset_right = 10.0
	seats.offset_bottom = 4.0
	holder.add_child(seats)
	# Görev işareti (sol üst).
	var role_tip := ""
	var is_president := CardManager.president != -1 and CardManager.president == pid
	var mark: Control = null
	if is_president:
		var seal := PresidentSeal.Chip.new()
		seal.party_color = color
		seal.logo = PartyPresets.get_icon_texture(int(party.get("icon_index", 0)), 64) if party.has("icon_index") else null
		seal.setup("president", 22.0)
		mark = seal
		role_tip = L.t("BAŞKAN")
	elif GovernmentManager.has_government() and CardManager.is_government_party(pid):
		var is_pm := GovernmentManager.main_gov_peer_id == pid and CardManager.president == -1
		mark = _vote_chip(UiTheme.GOLD if is_pm else UiTheme.SOFT_GOLD, "crown" if is_pm else "bank", L.t("Başbakan") if is_pm else L.t("Hükümet ortağı"))
		role_tip = L.t("BB") if is_pm else L.t("HÜK")
	if mark != null:
		mark.position = Vector2(-6, -6)
		mark.size = Vector2(22, 22)
		mark.custom_minimum_size = Vector2(22, 22)
		holder.add_child(mark)
	# Oy durumu ya da uzakta (sağ üst).
	var corner: Control = null
	for member in members:
		if GovernmentManager.is_voting() and GovernmentManager.eligible_voter_ids().has(int(member)):
			var voted: bool = GovernmentManager.votes.has(int(member))
			var vote := int(GovernmentManager.votes.get(int(member), 0))
			corner = _vote_chip(VOTE_COLORS[vote] if voted else UiTheme.SLOT,
				({1: "check", 0: "dash", -1: "x"}[vote] if voted else "dots"),
				GovernmentManager.vote_text(vote) if voted else L.t("Oy bekleniyor"))
	if corner == null:
		for member in members:
			if MultiplayerManager.is_away(int(member)):
				corner = _vote_chip(UiTheme.RED, "clock", L.t("BOT") if MultiplayerManager.away_mode == MultiplayerManager.AWAY_BOT else L.t("PASİF"))
	if corner != null:
		corner.position = Vector2(side - 16, -6)
		corner.size = Vector2(22, 22)
		corner.custom_minimum_size = Vector2(22, 22)
		holder.add_child(corner)
	# İpucu: ad, lider, oy oranı, görev.
	var name_text := L.t("Bağımsız") if PartyManager.is_independent(pid) else String(party.get("name", "?"))
	var lines := [name_text + ("  (" + L.t("sen") + ")" if mine else ""), PoliticianPresets.display_name(pid)]
	if CardManager.last_vote_shares.has(pid):
		lines.append(L.t("%%%.1f oy · %d vekil") % [float(CardManager.last_vote_shares[pid]), int(CardManager.last_seats.get(pid, 0))])
	if role_tip != "":
		lines.append(role_tip)
	if is_turn:
		lines.append(L.t("Sıra bu partide"))
	card.tooltip_text = "\n".join(lines)
	card.set_meta("peer_id", pid)
	var halo := Panel.new()
	halo.name = "TargetHalo"
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.set_border_width_all(3)
	ring.border_color = UiTheme.GOLD
	ring.set_corner_radius_all(99)
	ring.anti_aliasing = true
	halo.add_theme_stylebox_override("panel", ring)
	halo.position = holder.position - Vector2(5, 5)
	halo.size = Vector2(side + 10, side + 10)
	halo.visible = false
	card.add_child(halo)
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_on_target_party_clicked(pid)
	)
	return card

func _build_plaque_wide(pid: int, width: float) -> Control:
	var me := multiplayer.get_unique_id()
	var party: Dictionary = PartyManager.data_of(pid)
	var color: Color = party.get("bg_color", Color(0.5, 0.5, 0.5))
	var members: Array = PartyManager.members_of(pid)
	if members.is_empty():
		members = [pid]
	var current := CardManager.current_turn_peer_id()
	var is_turn := not CardManager.turn_order.is_empty() and members.has(current)
	var mine := members.has(me)
	var independent := PartyManager.is_independent(pid)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	# KONSEPT A .prow: düz açık mavi satır (r14); kendi partinde içte 3 px
	# parti renginde halka. Gölge / kenar / kalınlık yok.
	var style := UiSkin.card(UiTheme.ROW)
	style.set_radius(UiTheme.RADIUS)
	if mine:
		style.rings = [[0.0, 3.0, color]]
	style.content_margin_left = 10.0
	style.content_margin_right = 10.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	card.add_theme_stylebox_override("panel", style)
	# 0.0.380: POPÜLİZM: kart parti renginde nabız gibi yanar (+ alev simgesi).
	if CardManager.populism_active(pid):
		var glow := PopulismGlow.new()
		glow.party_color = color
		glow.radius = style.radius_tl
		glow.outset = Vector4(style.content_margin_left, style.content_margin_top, style.content_margin_right, style.content_margin_bottom)
		card.add_child(glow)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var badge := PartyBadge.medal(party, PLAQUE_BADGE)
	row.add_child(badge)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	stack.alignment = BoxContainer.ALIGNMENT_CENTER
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(stack)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(head)
	var tags: Array = []
	var is_president := CardManager.president != -1 and CardManager.president == pid
	if GovernmentManager.has_government() and CardManager.is_government_party(pid) and not is_president:
		# Başkanlık sisteminde başbakan yok: kabinedeki partiler HÜK. 0.0.380:
		# başbakan Türkçede BB (İngilizcede PM), ortaklar HÜK (GOV).
		var is_pm := GovernmentManager.main_gov_peer_id == pid and CardManager.president == -1
		tags.append([L.t("BB") if is_pm else L.t("HÜK"), UiTheme.GOLD if is_pm else UiTheme.SOFT_GOLD, Color("3B2A00") if is_pm else UiTheme.SOFT_GOLD_TEXT])
	if mine:
		tags.append([L.t("SEN"), UiTheme.INK, UiTheme.INK_TEXT])
	for member in members:
		if MultiplayerManager.is_away(int(member)):
			tags.append([L.t("BOT") if MultiplayerManager.away_mode == MultiplayerManager.AWAY_BOT else L.t("PASİF"), UiTheme.RED, UiTheme.ON_COLOR])
	var vote_member := -1
	for member in members:
		if GovernmentManager.is_voting() and GovernmentManager.eligible_voter_ids().has(int(member)):
			vote_member = int(member)
	# Oy durumu yazı değil, küçük yuvarlak simge (konsept A: az yazı).
	var vote_chip: Control = null
	if vote_member != -1:
		var voted: bool = GovernmentManager.votes.has(vote_member)
		var vote := int(GovernmentManager.votes.get(vote_member, 0))
		vote_chip = _vote_chip(VOTE_COLORS[vote] if voted else UiTheme.SLOT,
			({1: "check", 0: "dash", -1: "x"}[vote] if voted else "dots"),
			GovernmentManager.vote_text(vote) if voted else L.t("Oy bekleniyor"))
	var tags_width := 22.0 if vote_chip != null else 0.0
	for tag in tags:
		tags_width += String(tag[0]).length() * 6.5 + 14.0
	if is_president:
		tags_width += UiTheme.d(PRESIDENT_CHIP_H) * 1.6
	var has_seats: bool = CardManager.last_seats.has(pid)
	var seats_text := str(int(CardManager.last_seats.get(pid, 0))) if has_seats else "—"
	var name_text := L.t("Bağımsız") if independent else String(party.get("name", "?"))
	var inner: float = width - 12.0 - PLAQUE_BADGE - 7.0
	var name_label := _avatar_label(name_text, _fit_font_size(name_text, inner - tags_width - 34.0, 15, 9),
		UiTheme.TEXT)
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.add_theme_font_override("font", UiTheme.mono(true))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	if is_president:
		# BAŞKAN: parti adının yanında dönen parıltılı mühür (logo ortasında).
		var seal := PresidentSeal.Chip.new()
		seal.party_color = color
		seal.logo = PartyPresets.get_icon_texture(int(party.get("icon_index", 0)), 64) if party.has("icon_index") else null
		seal.setup("president", UiTheme.d(PRESIDENT_CHIP_H))
		seal.tooltip_text = L.t("BAŞKAN · kabineyi kurar ve yönetir")
		head.add_child(seal)
	for tag in tags:
		var tag_control := _avatar_tag(String(tag[0]), tag[1], tag[2])
		# Etiketler metnin doğal genişliğiyle plaketi büyütmesin; logo ve
		# parti adına yer bırakıp uzun etiketleri üç noktayla göster.
		var tag_limit := minf(64.0, maxf(22.0, (inner - 50.0) / maxf(1.0, tags.size())))
		(tag_control as Label).clip_text = true
		(tag_control as Label).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tag_control.custom_minimum_size.x = minf(tag_limit, maxf(24.0, String(tag[0]).length() * 6.5 + 10.0))
		tag_control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(tag_control)
	if vote_chip != null:
		head.add_child(vote_chip)
	if CardManager.populism_active(pid):
		head.add_child(UiIcons.rect("fire", 16.0, color))
	if is_turn:
		# Sırası gelen parti: saat simgesi (konsept A'da sıra üst bantta).
		var clock := UiIcons.rect("clock", 15.0, UiTheme.INK)
		clock.mouse_filter = Control.MOUSE_FILTER_PASS
		clock.tooltip_text = L.t("Sıra bu partide")
		head.add_child(clock)
	# Vekil sayısı parti renginde (konsept .ps: 22 px).
	var seats_label := _avatar_label(seats_text, 22, color)
	seats_label.add_theme_font_override("font", UiTheme.mono(true))
	seats_label.clip_text = false
	head.add_child(seats_label)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 4)
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(foot)
	var leader_text := PoliticianPresets.display_name(pid)
	if members.size() > 1:
		leader_text += L.t(" · üye ") + PoliticianPresets.display_name(int(members[1]))
	var share: float = float(CardManager.last_vote_shares.get(pid, 0.0))
	var share_text := (L.t("%%%.1f") % share) if CardManager.last_vote_shares.has(pid) else ""
	var leader := _avatar_label(leader_text, _fit_font_size(leader_text, inner - 44.0, 12, 8), UiTheme.TEXT_MUTED)
	leader.clip_text = true
	leader.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	leader.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(leader)
	var candidacy := _candidacy_chip(pid, UiTheme.d(17))
	if candidacy != null:
		foot.add_child(candidacy)
	var share_label := _avatar_label(share_text, 12, UiTheme.TEXT_MUTED)
	share_label.add_theme_font_override("font", UiTheme.mono_regular())
	share_label.clip_text = false
	foot.add_child(share_label)
	# KALIN OY ÇUBUĞU: en çok oy alan parti tam dolu, diğerleri ona oranla.
	var top_share := 0.0
	for value in CardManager.last_vote_shares.values():
		top_share = maxf(top_share, float(value))
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, PLAQUE_BAR)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Konsept A .bar: 7 px düz oyuk, parti renginde düz dolgu.
	var ratio := clampf(share / top_share, 0.0, 1.0) if top_share > 0.0 else 0.0
	bar.draw.connect(func():
		var r := Rect2(Vector2.ZERO, bar.size)
		var rad := int(r.size.y * 0.5)
		bar.draw_style_box(UiSkin.flat(UiTheme.SLOT, rad), r)
		if ratio <= 0.0:
			return
		var w := maxf(r.size.y, r.size.x * ratio)
		bar.draw_style_box(UiSkin.flat(color, rad), Rect2(r.position, Vector2(w, r.size.y))))
	stack.add_child(bar)

	card.set_meta("peer_id", pid)
	var halo := Panel.new()
	halo.name = L.t("TargetHalo")
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiSkin.apply_style(halo, "panel", UiSkin.ring(UiTheme.GOLD))
	halo.visible = false
	card.add_child(halo)
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_on_target_party_clicked(pid)
	)
	return card

## Konsept .prow: satır 82, aralık 12, pul 46, çubuk 10 (px).
const PLAQUE_BADGE := 42.0
const PLAQUE_BAR := 7.0
const PLAQUE_HEIGHT := 64.0
const PLAQUE_GAP := 8.0
## Sekmelerle ilk satır arası (konsept F: 10).
const BOARD_TAB_GAP := 10.0

# --- Tur göstergesi (geçici; kalıcı görseli kullanıcı sonra ekleyecek) -----

func _on_turn_changed(_peer_id: int) -> void:
	var current := CardManager.current_turn_peer_id()
	_maybe_autosave()
	if current != _last_turn_peer:
		_last_turn_peer = current
		if current == multiplayer.get_unique_id() and not CardManager.game_finished:
			var org_part := CardManager.org_income(current)
			_show_toast(L.t("Sıra sende: kasana +%s girdi%s (kasada %s).") % [GameRules.cost_text(CardManager.turn_income(current)),
				(L.t(", teşkilatlardan %s dahil") % GameRules.cost_text(org_part)) if org_part > 0 else "", GameRules.cost_text(CardManager.funds_of(current))])
			AudioManager.play("turn_start")
	_update_turn_indicator()
	_refresh_band_crisis()
	_refresh_pass_button()
	_refresh_hand_interactivity()
	_refresh_action_buttons()
	_refresh_turn_flow_ui()
	# Oyuncu kartlarında para yazıyor: her hamlede güncellenir.
	_rebuild_player_panel()

func _update_turn_indicator() -> void:
	var peer_id := CardManager.current_turn_peer_id()
	for child in turn_indicator_badge_slot.get_children():
		child.queue_free()
	if peer_id == -1:
		turn_indicator.hide()
		return
	turn_indicator.hide()  # sıra artık masada ("SIRA SENDE · süre")
	# 0.0.385: gizli göstergeye her sırada logo (SVG) çizilmez.
	_update_turn_indicator_text()

func _update_turn_indicator_text() -> void:
	var peer_id := CardManager.current_turn_peer_id()
	if peer_id == -1:
		return
	var party: Dictionary = PartyManager.data_of(peer_id)
	var party_text := L.t("Bağımsız") if PartyManager.is_independent(peer_id) else String(party.get("name", "?"))
	var pname := "%s · %s" % [PoliticianPresets.display_name(peer_id), party_text]
	var suffix := L.t(" (Sen)") if peer_id == multiplayer.get_unique_id() else ""
	var timer := "" if CardManager.is_turn_blocked() else L.t("\nSüre: %s") % GameRules.format_seconds(CardManager.turn_seconds_left())
	turn_indicator_label.text = L.t("Sıra: %s%s%s") % [pname, suffix, timer]
	_refresh_desk_labels()

## BAŞKANLIK düğmesi: başkanlık sistemi varken hamle ızgarasının ortasında.
## Alt satır partinin kararı (ya da başkan); karar verilebilirken parlak.
func _refresh_pres_button() -> void:
	if _pres_button == null:
		return
	var show := CardManager.presidential_system() and not CardManager.game_finished
	_pres_button.visible = show
	_pres_button.get_parent().visible = show
	_place_right_column_controls()
	_action_grid.columns = 3 if show else 2  # (ızgara gizli; düğmeler kümede)
	if not show:
		if _pres_panel != null and _pres_panel.visible:
			_close_pres_panel()
		return
	var me := multiplayer.get_unique_id()
	var pid := CardManager.party_of(me)
	var sub := ""
	var incoming := CardManager.protocol_offers_to(pid).size()
	var owner := CardManager.protocol_owner_of(pid)
	if CardManager.finalists.has(pid):
		sub = L.t("2. TURDASIN")
	elif incoming > 0 and owner == -1:
		sub = L.t("%d TEKLİF") % incoming
	elif owner != -1:
		sub = L.t("PROTOKOL: %s") % CardManager._party_name(owner)
	elif CardManager.presidential_ballot() and CardManager._group_profiles().has(pid):
		var partners := CardManager.protocol_members(pid).size()
		sub = L.t("ADAY · %d ORTAK") % partners if partners > 0 else L.t("KENDİ ADAYIN")
	elif CardManager.president != -1:
		sub = L.t("BAŞKAN: %s") % CardManager._party_name(CardManager.president)
	_set_action_available(_pres_button, CardManager.candidate_block_reason(me) == "")
	_set_action_text(_pres_button, L.t("BAŞKANLIK"), sub)
	_set_action_badge(_pres_button, str(incoming) if incoming > 0 and owner == -1 else "")
	if _pres_panel != null and _pres_panel.visible:
		_pres_panel.refresh()
		_place_pres_panel()

func _on_pres_button_pressed() -> void:
	if _pres_panel != null and _pres_panel.visible:
		_close_pres_panel()
		return
	if _pres_panel == null:
		_pres_panel = ProtocolScreen.new()
		_pres_panel.closed.connect(_close_pres_panel)
		add_child(_pres_panel)
	_pres_panel.refresh()
	_pres_panel.show()
	_pres_panel.modulate.a = 0.0
	create_tween().tween_property(_pres_panel, "modulate:a", 1.0, 0.18)

func _close_pres_panel() -> void:
	if _pres_panel != null:
		_pres_panel.hide()

## Protokol ekranı tam ekran açılır (yerleşim gerekmez).
func _place_pres_panel() -> void:
	pass

func _refresh_pass_button() -> void:
	_refresh_pres_button()
	var active := CardManager.can_act()
	pass_button.disabled = not active
	UiSkin.skin_action_button(pass_button, ACTION_COLOR_PASS, active)
	_set_action_text(pass_button, L.t("TURU BİTİR"), "")
	# Para bittiyse tur kendiliğinden geçmez; düğme nabız gibi atarak hatırlatır.
	var should_pulse: bool = active and CardManager.funds_of(multiplayer.get_unique_id()) <= 0
	if should_pulse and _pass_pulse == null:
		_pass_pulse = create_tween().set_loops()
		_pass_pulse.tween_property(pass_button, "modulate", Color(1.35, 1.2, 0.6), 0.45).set_trans(Tween.TRANS_SINE)
		_pass_pulse.tween_property(pass_button, "modulate", Color.WHITE, 0.45).set_trans(Tween.TRANS_SINE)
	elif not should_pulse and _pass_pulse != null:
		_pass_pulse.kill()
		_pass_pulse = null
		pass_button.modulate = Color.WHITE

var _pass_pulse: Tween

## Sıra sende değilken eldeki kartlar tıklanamaz + soluk görünür — kullanıcı
## "neden hiçbir şey olmuyor" diye şaşırmasın diye net bir görsel geri bildirim.
func _refresh_hand_interactivity() -> void:
	var interactive := CardManager.can_act()
	for holder in _hand_holders:
		if not is_instance_valid(holder):
			continue
		holder.modulate.a = 1.0 if interactive else 0.55
		for child in holder.find_children("*", "Control", true, false):
			if child.get_meta("is_click_target", false):
				child.mouse_filter = Control.MOUSE_FILTER_STOP

# --- El (envanter) ----------------------------------------------------------

var _built_hand: Array = []
var _hand_built := false
var _built_hand_locale := ""

func _rebuild_hand() -> void:
	# El değişti: bekleyen hedef seçimi artık yanlış karta işaret edebilir.
	_cancel_targeting()
	_selected_hand_index = -1
	var hand := CardManager.my_inventory()
	if _hand_holdback > 0:
		hand = hand.slice(0, maxi(0, hand.size() - _hand_holdback))
	if _hand_built and hand == _built_hand and _built_hand_locale == TranslationServer.get_locale():
		_fit_hand_width(hand.size())
		_refresh_hand_interactivity()
		return
	_built_hand = hand.duplicate()
	_hand_built = true
	_built_hand_locale = TranslationServer.get_locale()
	for child in hand_container.get_children():
		child.queue_free()
	_hand_holders.clear()
	for i in hand.size():
		hand_container.add_child(_build_hand_card(hand[i], i))
	_fit_hand_width(hand.size())
	_refresh_hand_interactivity()

## Kartlar ayrılan alana (sağ yarı) sığmıyorsa aralarındaki boşluk negatife
## çekilip üst üste bindirilir; sıra göstergesine ve meclis butonlarına taşmaz.
func _fit_hand_width(count: int) -> void:
	var separation := HAND_CARD_SEPARATION
	# Masadaki el alanının genişliği (düğüm boyu bir kare sonra kesinleşir;
	# bayat boyla hesaplanınca el iki yana taşıyordu).
	var available: float = _r(R_HAND).size.x
	if count > 1 and available > 0.0:
		var needed: float = count * CARD_DISPLAY_SIZE.x + (count - 1) * HAND_CARD_SEPARATION
		if needed > available:
			separation = int(floor((available - count * CARD_DISPLAY_SIZE.x) / float(count - 1)))
	hand_container.add_theme_constant_override("separation", separation)

var _live_mouse := Vector2(-1, -1)
var _deferred_ui: Dictionary = {}

func _run_deferred_ui(name: String) -> void:
	_deferred_ui.erase(name)
	# Seçim sonucu ekranına geçilirken paneller DONAR: soldaki liste yeni oy
	# oranına göre sıralanıp sonucu animasyondan önce ele vermesin.
	if _leaving_for_results:
		return
	if is_inside_tree():
		call(name + "_now")
var _live_wait := 0.0

func _process(delta: float) -> void:
	_refresh_countdowns()
	if _target_rev != TargetHelper.revision:
		_target_rev = TargetHelper.revision
		_on_targets_changed()
	_update_vote_swap(delta)
	_sync_parliament_to_slot()
	_refresh_timer_bar()
	if _smear_ghost != null:
		_update_smear_drag()
	# Fare kımıldamadıysa il / parti tespiti her karede yapılmaz (performans);
	# yine de arada bir tazelenir (altındaki içerik değişmiş olabilir).
	var mouse := get_viewport().get_mouse_position()
	_live_wait -= delta
	if mouse != _live_mouse or _live_wait <= 0.0:
		_live_mouse = mouse
		_live_wait = 0.25
		_update_live_province()

	var i := _hand_holders.size() - 1
	while i >= 0:
		var holder: Control = _hand_holders[i]
		if not is_instance_valid(holder):
			_hand_holders.remove_at(i)
			i -= 1
			continue
		var target: float = holder.get_meta("lift_target", 0.0)
		var current: float = holder.get_meta("lift_current", 0.0)
		if not is_equal_approx(current, target):
			current = lerpf(current, target, minf(1.0, CARD_HOVER_LIFT_SPEED * delta))
			if absf(current - target) < 0.5:
				current = target
			holder.set_meta("lift_current", current)
			holder.position.y = current
		i -= 1

## wrapper (HBox'un yonettigi sabit yer tutucu)
##   -> holder (hover-lift animasyonuyla Y ekseninde serbestce kayar)
##        -> shadow (kartin hafif golgesi, arkada)
##        -> card (asil kart gorseli, tiklama/hover algilayici)
func _build_hand_card(card_type: String, hand_index: int) -> Control:
	var wrapper := Control.new()
	wrapper.custom_minimum_size = CARD_DISPLAY_SIZE
	wrapper.mouse_filter = Control.MOUSE_FILTER_PASS

	var holder := Control.new()
	holder.custom_minimum_size = CARD_DISPLAY_SIZE
	holder.size = CARD_DISPLAY_SIZE
	holder.mouse_filter = Control.MOUSE_FILTER_PASS
	holder.set_meta("lift_target", 0.0)
	holder.set_meta("lift_current", 0.0)
	holder.set_meta("hand_index", hand_index)

	# 0.0.322 KOLEKSİYON KARTI (konsept D): altın çerçeve, türün renginde
	# taşlar, simge pulu ve kurdele (bkz. CollectorCard). Elde düz bir sıra.
	holder.add_child(CollectorCard.make(card_type, CARD_DISPLAY_SIZE))
	# Tıklama yüzeyi kartın tamamı (görünmez).
	var card := Control.new()
	card.size = CARD_DISPLAY_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.set_meta("is_click_target", true)
	holder.add_child(card)
	_wire_hand_card(wrapper, holder, card, card_type, hand_index)
	return wrapper

## El kartının tık / sürükleme / üstüne gelme davranışı (iki kart yüzü için ortak).
func _wire_hand_card(wrapper: Control, holder: Control, card: Control, card_type: String, hand_index: int) -> void:
	# TIK ve SÜRÜKLEME: basılı tutup TAP_MAX_MOVE_PX'ten fazla kaydırınca
	# sürükleme başlar (kartın kopyası imleci izler, bırakınca hedefe göre
	# oynanır — bkz. _drop_target). Kaydırmadan bırakmak TIK sayılır.
	# Basılan kontrol fare odağını tuttuğu için hareket ve bırakma olayları
	# imleç kartın dışına çıksa da bu karta gelir.
	card.set_meta("pressed", false)
	card.set_meta("press_pos", Vector2.ZERO)
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and event.double_click:
				# ÇİFT TIK (0.0.323): hedefsiz kart (popülizm, anket) oynanır.
				card.set_meta("pressed", false)
				_on_hand_card_double_clicked(hand_index)
			elif event.pressed:
				card.set_meta("pressed", true)
				card.set_meta("press_pos", event.position)
			elif card.get_meta("pressed", false):
				card.set_meta("pressed", false)
				if _smear_drag_index == hand_index:
					_finish_smear_drag()
				else:
					_on_hand_card_clicked(hand_index)
		elif event is InputEventMouseMotion and card.get_meta("pressed", false) and _smear_drag_index == -1 \
				and card_type == CardPresets.PROPAGANDA_CARD_TYPE and CardManager.can_act():
			if event.position.distance_to(card.get_meta("press_pos", Vector2.ZERO)) > TAP_MAX_MOVE_PX:
				_start_smear_drag(hand_index, card_type, holder)
	)

	# FARE ÜSTÜNE GELİNCE kart tamamen görünür (dokunmatikte aynısını tek
	# dokunuş yapar: kart seçilince kalkar, tekrar dokununca çalışır).
	card.mouse_entered.connect(func():
		if _selected_hand_index != hand_index:
			holder.set_meta("lift_target", CARD_LIFT)
			holder.z_index = 3
	)
	card.mouse_exited.connect(func():
		if _selected_hand_index != hand_index:
			holder.set_meta("lift_target", 0.0)
			holder.z_index = 0
	)

	wrapper.add_child(holder)
	_hand_holders.append(holder)

## TEK DOKUNUŞ (hover yok, tablette de çalışır):
##   - karta dokunmak onu SEÇER: kalkar (üst üste binen kartların önüne çıkar),
##     açıklaması görünür; sıra sendeyse ve kart hedef istiyorsa hedef seçme
##     başlar (il / parti),
##   - seçili karta tekrar dokunmak seçimi kaldırır (iptal),
##   - sürüklemek her zaman doğrudan oynar.
func _on_hand_card_clicked(hand_index: int) -> void:
	var hand := CardManager.my_inventory()
	if hand_index < 0 or hand_index >= hand.size():
		return
	if _selected_hand_index == hand_index:
		_deselect_hand_card()
		return
	_cancel_targeting()
	_select_hand_card(hand_index)
	if not CardManager.can_act():
		return  # sıra değil: sadece açıklama
	var card_type: String = hand[hand_index]
	var me := multiplayer.get_unique_id()
	if CardPresets.PACKS.has(card_type):
		_try_open_pack(hand_index)
		return
	if card_type == CardPresets.PROPAGANDA_CARD_TYPE:
		_begin_province_targeting(hand_index)
		_set_target_hint(L.t("Karalama: teşkilatın olan bir ile dokun, sonra rakip partiyi seç  ·  Karta tekrar dokun: iptal"))
		return
	if CardPresets.needs_party_target(card_type):
		_begin_targeting(hand_index)
		return
	if CardPresets.needs_province_target(card_type):
		if card_type == CardPresets.INVEST_CARD_TYPE and not CardManager.is_government_party(me):
			_show_toast(L.t("Yatırım kartını sadece hükümet partileri oynayabilir."))
			return
		_begin_province_targeting(hand_index)
		return

# --- Paket açma (0.0.349) ------------------------------------------------------

## Paketten çıkıp henüz ele inmemiş kart sayısı (elin sonundan gizlenir).
var _hand_holdback := 0
var _pack_from_rect := Rect2()

## Eldeki pakete dokunmak onu açar (sıra sendeyse ve elde yer varsa).
func _try_open_pack(hand_index: int) -> void:
	var reason := CardManager.open_pack_block_reason(multiplayer.get_unique_id(), hand_index)
	if reason != "":
		_show_toast(reason)
		return
	_pack_from_rect = Rect2()
	for holder in _hand_holders:
		if is_instance_valid(holder) and int(holder.get_meta("hand_index", -1)) == hand_index:
			_pack_from_rect = holder.get_global_rect()
	_deselect_hand_card()
	CardManager.open_pack(hand_index)

## Host paketi açtı (envanter güncellenmeden hemen önce gelir): yeni kartlar
## gizlenir, animasyon onları ele tek tek indirir.
func _on_pack_opened(event: Dictionary) -> void:
	var draws: Array = event.get("draws", [])
	var to_hand := 0
	for d in draws:
		if String(d.get("result", "")) == "hand":
			to_hand += 1
	_hand_holdback = to_hand
	var opener := PackOpener.new()
	opener.pack_id = String(event.get("card", CardPresets.PACK_BASIC))
	opener.draws = draws
	opener.from_rect = _pack_from_rect
	opener.hand_target = _next_hand_slot
	opener.card_landed.connect(func(_card_type: String):
		_hand_holdback = maxi(0, _hand_holdback - 1)
		_rebuild_hand())
	opener.finished.connect(func():
		_hand_holdback = 0
		_rebuild_hand())
	add_child(opener)

## Elde bir sonraki kartın ineceği nokta (son kartın sağı).
func _next_hand_slot() -> Vector2:
	var count := hand_container.get_child_count()
	if count > 0:
		var last := (hand_container.get_child(count - 1) as Control).get_global_rect()
		return last.get_center() + Vector2(last.size.x * 0.8, 0)
	return _r(R_HAND).get_center()

## Hedefsiz kart çift tıkla oynanır; tek tık yalnız seçer, başka yere
## tıklamak geri alır.
func _on_hand_card_double_clicked(hand_index: int) -> void:
	var hand := CardManager.my_inventory()
	if hand_index < 0 or hand_index >= hand.size():
		return
	var card_type: String = hand[hand_index]
	if not CardPresets.is_self_card(card_type):
		return
	_deselect_hand_card()
	if not CardManager.can_act():
		return
	if CardManager.can_play_card(multiplayer.get_unique_id(), card_type):
		CardManager.play_card(hand_index)
	else:
		_show_toast(_unplayable_reason(card_type))

func _select_hand_card(hand_index: int) -> void:
	_selected_hand_index = hand_index
	for holder in _hand_holders:
		if not is_instance_valid(holder):
			continue
		var selected: bool = int(holder.get_meta("hand_index", -1)) == hand_index
		holder.set_meta("lift_target", CARD_LIFT if selected else 0.0)
		holder.z_index = 5 if selected else 0

func _deselect_hand_card() -> void:
	_selected_hand_index = -1
	_cancel_targeting()
	for holder in _hand_holders:
		if is_instance_valid(holder):
			holder.set_meta("lift_target", 0.0)
			holder.z_index = 0

## OTOMATİK KAYIT: çevrim dışı oyunda her yeni dönemin başında (tur akışı
## engellenmemişken) bir kez. Elle kayıttan ayrı yuvaya yazılır.
var _autosaved_round := -1
func _maybe_autosave() -> void:
	# Test / önizleme betikleri (özel SceneTree) oyuncunun kayıtlarına yazmasın.
	if get_tree().get_script() != null:
		return
	if not MultiplayerManager.offline_mode or CardManager.round_number == _autosaved_round \
			or CardManager.is_turn_blocked() or SaveGame.block_reason() != "":
		return
	_autosaved_round = CardManager.round_number
	(func(): SaveGame.save(SaveGame.AUTOSAVE_SLOT)).call_deferred()

## Oynanamayan bir karta tıklanınca neden oynanamadığı.
func _unplayable_reason(card_type: String) -> String:
	if card_type == CardPresets.PROPAGANDA_CARD_TYPE:
		return L.t("Karalama kartını bir ile sürükle ya da karta dokunup ili seç.")
	if CardPresets.is_law_card(card_type):
		return L.t("Yasa şu an meclise getirilemez (meclis yok ya da hükümet kuruluyor).")
	if CardPresets.is_censure_card(card_type):
		return L.t("Gensoruyu sadece muhalefet, hükümet görevdeyken verebilir.")
	return L.t("Bu kart şu an oynanamaz.")

# --- Sürükle-bırak -----------------------------------------------------------

## İmleç haritada hangi ilin üstünde? (Paneller ve alt hazne hariç.)
func _province_under_mouse(mouse: Vector2 = Vector2.INF) -> String:
	if mouse == Vector2.INF:
		mouse = get_viewport().get_mouse_position()
	var viewport_size := get_viewport_rect().size
	if mouse.x < LEFT_PANEL_WIDTH or mouse.x > viewport_size.x - RIGHT_COLUMN_WIDTH \
			or mouse.y < TOP_STRIP_HEIGHT or mouse.y >= viewport_size.y - CARD_BAR_HEIGHT:
		return ""
	return map_holder.get_province_id_at(map_holder.get_global_transform().affine_inverse() * mouse)

## Fare şu an sağdaki parti panelinde hangi partinin üstünde?
func _party_under_mouse(mouse_pos: Vector2 = Vector2.INF) -> int:
	if mouse_pos == Vector2.INF:
		mouse_pos = get_viewport().get_mouse_position()
	if _board_scroll != null and not _board_scroll.get_global_rect().has_point(mouse_pos):
		return -1
	for child in player_panel_list.get_children():
		if not is_instance_valid(child) or child.is_queued_for_deletion():
			continue
		var avatar := child as Control
		if avatar == null or not avatar.is_visible_in_tree():
			continue
		if Rect2(avatar.global_position, avatar.size).has_point(mouse_pos):
			return avatar.get_meta("peer_id", -1)
	return -1

func _begin_targeting(hand_index: int) -> void:
	_pending_target_hand_index = hand_index
	if _player_tab != 0:
		_on_player_tab_pressed(0)  # hedef plaketler VEKİL sekmesinde
	_refresh_target_highlights()
	_hide_profile()
	_set_target_hint(L.t("%s: soldan bir partiye dokun  ·  Karta tekrar dokun: iptal") % CardPresets.card_title(
		String(CardManager.my_inventory()[hand_index])))

## Hedef seçilen kart bu partiye oynanabilir mi?
func _valid_party_target(peer_id: int) -> bool:
	var hand := CardManager.my_inventory()
	if _pending_target_hand_index < 0 or _pending_target_hand_index >= hand.size():
		return false
	return CardManager.can_play_card(multiplayer.get_unique_id(), String(hand[_pending_target_hand_index]), peer_id)

## Miting / yatırım: haritadan il seçilmesi beklenir (bkz. _on_province_clicked).
# --- KARALAMA SÜRÜKLEME (0.0.237): kart bir ile bırakılır, parti listesi açılır ---
var _smear_drag_index := -1
var _smear_ghost: Control

func _start_smear_drag(hand_index: int, card_type: String, holder: Control) -> void:
	_deselect_hand_card()
	_cancel_targeting()
	_smear_drag_index = hand_index
	if holder != null:
		holder.modulate.a = 0.35
	_smear_ghost = CollectorCard.make(card_type, CARD_DISPLAY_SIZE * 0.6)
	_smear_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_smear_ghost.z_index = 150
	add_child(_smear_ghost)
	_update_smear_drag()

func _update_smear_drag() -> void:
	var mouse := get_viewport().get_mouse_position()
	_smear_ghost.position = mouse - _smear_ghost.size * 0.5
	var province_id := _province_under_mouse()
	var me := multiplayer.get_unique_id()
	var ok := province_id != "" and (CardManager.organization_level(province_id, me) > 0 or PartyManager.is_independent(me))
	_smear_ghost.modulate = Color(1, 1, 1, 0.95) if ok else Color(1, 0.6, 0.6, 0.85)
	if province_id != _hovered_province_id:
		_highlight_province(province_id)
	if province_id == "":
		_set_target_hint(L.t("Karalama: haritada bir ilin üstüne bırak  ·  Başka yere bırak: iptal"))
	elif ok:
		_set_target_hint(L.t("Bırak: %s'da karalama (sonra rakip partiyi seç)") % ElectionNightSim.province_name(province_id))
	else:
		_set_target_hint(L.t("%s'da teşkilatın yok: karalama teşkilat ister") % ElectionNightSim.province_name(province_id))

func _finish_smear_drag() -> void:
	var hand_index := _smear_drag_index
	var province_id := _province_under_mouse()
	_smear_drag_index = -1
	if _smear_ghost != null:
		_smear_ghost.queue_free()
		_smear_ghost = null
	_set_target_hint("")
	_highlight_province("")
	_rebuild_hand()
	if province_id != "":
		_ask_propaganda_target(hand_index, province_id)

func _begin_province_targeting(hand_index: int) -> void:
	_pending_province_hand_index = hand_index
	# Harita tıklanabilir kalsın: açık il paneli haritanın üstünü kapatmasın.
	if _province_panel != null:
		_province_panel.hide()
	var card_type: String = CardManager.my_inventory()[hand_index]
	_set_target_hint(L.t("%s: haritada bir ile dokun (ayrıntı görünür), tekrar dokun: oyna  ·  Karta tekrar dokun: iptal") % CardPresets.card_title(card_type))

func _cancel_targeting() -> void:
	_pending_province_hand_index = -1
	if _focus_panel != null:
		_focus_panel.hide()
	_miting_focus = []
	if _pending_org:
		# Harita teşkilat katmanında KALIR (oyuncu isterse kendisi değiştirir).
		_pending_org = false
		_refresh_action_buttons()
	if _pending_miting or _pending_invest or _pending_censure or _pending_early:
		_pending_miting = false
		_pending_invest = false
		_pending_censure = false
		_pending_early = false
		_refresh_action_buttons()
	if _selected_province != "":
		_selected_province = ""
		_highlight_province("")
	_set_target_hint("")
	if _pending_target_hand_index == -1:
		return
	_pending_target_hand_index = -1
	_refresh_target_highlights()

## Haritada bir ile tıklandı: il seçme modundaysa kart o ilde oynanır, değilse
## il detay paneli açılır/kapanır.
func _on_province_clicked(province_id: String) -> void:
	var me := multiplayer.get_unique_id()
	# Hedef seçerken ilk dokunuş ili seçip ayrıntıyı gösterir, ikinci onaylar.
	if (_pending_org or _pending_miting or _pending_invest) and _selected_province != province_id:
		_select_target_province(province_id)
		return
	if _pending_miting and _focus_panel != null and _focus_panel.visible:
		_on_focus_confirmed()
		return
	if _pending_invest:
		_on_funding_confirmed()
		return
	if _pending_miting:
		_open_focus_panel(province_id)
		_on_focus_confirmed()
		return
	if _pending_org:
		if not CardManager.can_build_organization(me, province_id):
			_cancel_targeting()
			if CardManager.organization_level(province_id, me) >= GameRules.ORG_MAX_LEVEL:
				_show_toast(L.t("Bu ildeki teşkilatın zaten en üst seviyede."))
			else:
				_show_toast(_action_block_reason(CardManager.org_cost_for(multiplayer.get_unique_id())))
			return
		# Kuruldu: harita teşkilat katmanında kalır (geri dönmez).
		_pending_org = false
		_selected_province = ""
		_highlight_province("")
		_set_target_hint("")
		var level := CardManager.organization_level(province_id, me) + 1
		CardManager.build_organization(province_id)
		_show_toast(L.t("%s teşkilatı seviye %d: %s") % [ElectionNightSim.province_name(province_id), level, _org_level_text(level)])
		_refresh_action_buttons()
		return
	if _pending_province_hand_index == -1 and _pending_target_hand_index == -1 and _can_open_province_actions():
		_open_province_actions(province_id)
		return
	if _pending_province_hand_index != -1:
		var hand_index := _pending_province_hand_index
		_cancel_targeting()
		var hand := CardManager.my_inventory()
		_deselect_hand_card()
		if hand_index >= hand.size():
			return
		var card_type: String = hand[hand_index]
		if card_type == CardPresets.PROPAGANDA_CARD_TYPE:
			_ask_propaganda_target(hand_index, province_id)
		else:
			if not CardManager.can_play_card(multiplayer.get_unique_id(), card_type, -1, province_id):
				_show_toast(L.t("Destansı Teşkilat için bu ilde 2. seviye teşkilatın olmalı.") if card_type == CardPresets.EPIC_ORGANIZATION else _unplayable_reason(card_type))
				return
			CardManager.play_card(hand_index, -1, province_id)
		return
	_show_province_info(province_id)

## İL BİLGİSİ sağ sütunda ("Seçili"). Fare haritada dolaşırken canlı olarak
## değişir (bkz. _update_live_province); tıklamak da aynı bilgiyi gösterir.
var _live_province := ""

## Fare haritada bir ilin üstündeyse (hedef seçme yokken) o ilin bilgisi
## tıklamadan sağda gösterilir. Haritadan çıkınca son il ekranda kalır.
## FAREYLE İNCELEME (panel modu): ilin ya da parti plaketinin üstüne gelince
## bilgisi sağ panelde GEÇİCİ açılır, fare çekilince kapanır ve en son
## açık sekmeye dönülür. 0.0.313: tıklayınca sabitleme yok, yalnız fare; il
## işlem menüsü açıkken bilgi o ilde kalır.
var _hover_info_drag_scroll: ScrollContainer

## Hovering a province or party scrolls its inspector, before the source list
## can consume the wheel. Direct scrolling over the inspector stays native.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_close_panels_outside(event.position)
	if event is InputEventMouseButton:
		# Seçili hedefsiz kart varken elin dışına tıklamak seçimi geri alır.
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and _selected_hand_index != -1 				and not hand_container.get_global_rect().has_point(event.position):
			var hand := CardManager.my_inventory()
			if _selected_hand_index < hand.size() and CardPresets.is_self_card(String(hand[_selected_hand_index])):
				_deselect_hand_card()
		if event.button_index == MOUSE_BUTTON_MIDDLE and not event.pressed:
			if _hover_info_drag_scroll != null:
				_hover_info_drag_scroll = null
				get_viewport().set_input_as_handled()
			return
		if event.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_MIDDLE]:
			return
		var scroll := _hover_info_scroll_target(event.position)
		if scroll == null:
			return
		# İnceleme paneli bu yönde kayamıyorsa (kısa ya da uçta) tekerlek
		# alttaki listeye kalır: parti listesi de tekerlekle kaydırılabilsin.
		if event.button_index != MOUSE_BUTTON_MIDDLE and not _hover_info_can_scroll(scroll,
				event.button_index == MOUSE_BUTTON_WHEEL_UP):
			return
		if event.button_index == MOUSE_BUTTON_MIDDLE:
			_hover_info_drag_scroll = scroll
		elif event.pressed:
			_scroll_hover_info(scroll, 0.0, event.factor * (-1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _hover_info_drag_scroll != null:
		if _hover_info_scroll_valid(_hover_info_drag_scroll):
			_scroll_hover_info(_hover_info_drag_scroll, -event.relative.y)
			get_viewport().set_input_as_handled()
		else:
			_hover_info_drag_scroll = null

## 0.0.352: açık bir pencerenin dışına tıklamak onu kapatır (il menüsü,
## parti profili, afet yardımı, hedef penceresi). Meclis kendi karartmasıyla
## kapanır. Haritada başka bir ile tıklamak il menüsünü o ile taşır.
func _close_panels_outside(pos: Vector2) -> void:
	if _province_actions != null and _province_actions.visible 			and not _province_actions.get_global_rect().has_point(pos):
		var on_province: bool = _map_clip != null and _map_clip.get_global_rect().has_point(pos) 			and map_holder.get_province_id_at(map_holder.to_local(pos)) != ""
		if not on_province:
			_province_actions.close()
	# Yardım düğmesi panelin açma/kapama düğmesidir: hamle alanı sayılmaz.
	if _aid_panel != null and _aid_panel.visible and not _aid_panel.get_global_rect().has_point(pos) 			and not _r(R_ACTIONS).has_point(pos):
		_aid_panel.hide()
	if _pres_panel != null and _pres_panel.visible and not _pres_panel.get_global_rect().has_point(pos) and not _pres_button.get_global_rect().has_point(pos):
		_close_pres_panel()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_hover_info_drag_scroll = null

func _hover_info_can_scroll(scroll: ScrollContainer, up: bool) -> bool:
	var bar := scroll.get_v_scroll_bar()
	# Yerleşim henüz bitmediyse (sayfa 0) inceleme paneline bırak.
	if bar.page <= 0.0:
		return true
	if up:
		return bar.value > bar.min_value + 0.5
	return bar.value < bar.max_value - bar.page - 0.5

## Tipsiz parametre: beklerken (await) silinen kaydırma alanı da güvenle sorulur.
func _hover_info_scroll_valid(scroll: Variant) -> bool:
	return is_instance_valid(scroll) and scroll is ScrollContainer and not scroll.is_queued_for_deletion() 		and scroll.is_visible_in_tree()

func _hover_info_scroll_target(mouse: Vector2 = Vector2.INF) -> ScrollContainer:
	if not is_visible_in_tree() or _leaving_for_results \
			or _pending_org or _pending_miting or _pending_invest or _pending_province_hand_index != -1 \
			or _pending_target_hand_index != -1 or _smear_ghost != null:
		return null
	if mouse == Vector2.INF:
		mouse = get_viewport().get_mouse_position()
	# Respect menus, modal overlays and other controls covering the source.
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered != null and hovered != self and hovered.get_global_rect().has_point(mouse) \
			and not (_board_scroll != null and (hovered == _board_scroll or _board_scroll.is_ancestor_of(hovered))):
		return null
	_update_live_province(mouse)
	var party := _party_under_mouse(mouse)
	if party != -1 and party == _profile_peer_id and _hover_info_scroll_valid(_profile_scroll):
		return _profile_scroll
	var province := _province_under_mouse(mouse)
	if province != "" and _province_panel != null and _province_panel.embedded_mode \
			and _province_panel.visible and _province_panel.province_id == province \
			and _hover_info_scroll_valid(_province_panel._scroll):
		return _province_panel._scroll
	return null

func _scroll_hover_info(target: ScrollContainer, amount: float, wheel_factor: float = 0.0) -> void:
	if not _hover_info_scroll_valid(target):
		return
	var scroll: Variant = target
	# A wheel event may open the inspector before its first layout is complete.
	if target.get_v_scroll_bar().page <= 0.0:
		await get_tree().process_frame
		if not _hover_info_scroll_valid(scroll):
			return
	var bar: VScrollBar = (scroll as ScrollContainer).get_v_scroll_bar()
	if wheel_factor != 0.0:
		var step := bar.custom_step if bar.custom_step > 0.0 else maxf(1.0, bar.page / 8.0)
		amount = step * wheel_factor
		# 0.0.319: tekerlek inceleme panelini de yumuşak kaydırır.
		if scroll is SmoothScrollContainer:
			(scroll as SmoothScrollContainer).smooth_scroll_by(SmoothScrollContainer.WHEEL_STEP * wheel_factor)
			return
	bar.value = clampf(bar.value + amount, bar.min_value, maxf(bar.min_value, bar.max_value - bar.page))

func _update_live_province(mouse: Vector2 = Vector2.INF) -> void:
	if _hover_info_scroll_valid(_hover_info_drag_scroll):
		return  # Middle-button dragging keeps the original inspector under control.
	if _province_actions != null and _province_actions.visible:
		return
	if _pending_org or _pending_miting or _pending_invest or _pending_province_hand_index != -1 			or _pending_target_hand_index != -1 or not is_visible_in_tree():
		return
	if mouse == Vector2.INF:
		mouse = get_viewport().get_mouse_position()
	# Fare sağ paneldeyse açık olan bilgi kalır (kaydırılabilsin).
	if left_panel.get_global_rect().has_point(mouse):
		return
	var party := _party_under_mouse(mouse)
	if party != -1:
		if _profile_peer_id != party:
			_profile_peer_id = party
			_show_tooltip_for(party)
		return
	var province_id := _province_under_mouse(mouse)
	if province_id != "":
		if not (province_id == _live_province and _province_panel != null and _province_panel.visible):
			_show_province_info(province_id)
		return
	# Hiçbir şeyin üstünde değil: geçici bilgi kapanır, en son açık olan
	# sekmeye (Hükümet ya da Log) dönülür.
	if _left_dock != null and _left_dock.visible:
		if _profile_peer_id != -1:
			_hide_profile()
		if _province_panel != null and _province_panel.embedded_mode and _province_panel.visible:
			_province_panel.hide()

func _show_province_info_next_frame(province_id: String) -> void:
	await get_tree().process_frame
	if is_inside_tree() and _province_actions.visible and _province_actions.province_id == province_id:
		_show_province_info(province_id)

func _show_province_info(province_id: String) -> void:
	_live_province = province_id
	_ensure_left_dock()
	if _province_panel == null:
		_province_panel = ProvincePanel.new()
		_province_panel.embedded_mode = true
		_left_dock.add_child(_province_panel)
		_province_panel.visibility_changed.connect(_update_left_dock)
	elif _province_panel.visible and _province_panel.province_id == province_id:
		return
	_hide_profile()
	ProvincePanel.panel_width = _dock_width()
	_province_panel.position = Vector2.ZERO
	PopupKit.embedded = true
	_province_panel.show_province(province_id)
	PopupKit.embedded = false
	await get_tree().process_frame
	if _province_panel.visible:
		_province_panel.clamp_to_height(_left_dock.size.y)

## Mitingin bu ildeki en büyük üç grup hitap kazancı (gerçek kuralla:
## yorgunluk, odak, çekirdek çarpanı ve azalan getiri dahil): " · hitap: Emekliler +%1,2, ...".
func _miting_group_preview(me: int, province_id: String, focus: Array = []) -> String:
	var gains := _miting_gain_list(me, province_id, focus)
	var parts: PackedStringArray = []
	for item in gains.slice(0, 3):
		parts.append("%s +%%%s" % [VoterGroups.title(String(item["group"])), _one_decimal(float(item["delta"]))])
	if parts.is_empty():
		return L.t(" · grup desteğine etkisi yok")
	return L.t(" · hitap: ") + ", ".join(parts)

## [{"group", "delta"}] büyükten küçüğe: mitingin gerçekleşecek hitap kazançları.
func _miting_gain_list(me: int, province_id: String, focus: Array = []) -> Array:
	var pid := CardManager.party_of(me)
	var groups := PartyManager.groups_of(pid)
	var core: Array = PartyManager.data_of(pid).get("core", [])
	var result: Array = []
	for effect in CardManager.miting_group_gains(me, province_id, focus):
		var delta := VoterGroups.effective_delta(groups, String(effect["group"]), float(effect["gain"]), core)
		if delta >= 0.05:
			result.append({"group": String(effect["group"]), "delta": delta})
	result.sort_custom(func(a, b): return float(a["delta"]) > float(b["delta"]))
	return result

## MİTİNG ODAĞI paneli: ildeki teşkilat seviyesi kadar grup seçilir; her grupta
## ildeki seçmen payı ve mitingin o gruba hitap kazancı görünür.
func _open_focus_panel(province_id: String) -> void:
	if _focus_panel == null:
		_focus_panel = PanelContainer.new()
		var style := UiSkin.board()
		style.set_content_margin_all(UiTheme.PAD_M)
		_focus_panel.add_theme_stylebox_override("panel", style)
		_focus_panel.z_index = 108
		_focus_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		_focus_box = VBoxContainer.new()
		_focus_box.add_theme_constant_override("separation", 6)
		_focus_box.custom_minimum_size = Vector2(404, 0)
		_focus_panel.add_child(_focus_box)
		add_child(_focus_panel)
	var slots := CardManager.miting_focus_slots(multiplayer.get_unique_id(), province_id)
	if province_id != _focus_province or _miting_focus.size() != slots:
		_miting_focus = VoterGroups.groups_by_population(CardManager.province_profile(province_id)).slice(0, slots)
	_focus_province = province_id
	_fill_focus_panel()
	_focus_panel.show()
	_place_focus_panel.call_deferred()

func _fill_focus_panel() -> void:
	for child in _focus_box.get_children():
		_focus_box.remove_child(child)
		child.queue_free()
	var me := multiplayer.get_unique_id()
	var province_id := _focus_province
	var slots := CardManager.miting_focus_slots(me, province_id)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	_focus_box.add_child(header)
	var title := UiTheme.mono_label(L.t("MİTİNG ODAĞI · %s") % ElectionNightSim.province_name(province_id), 14, UiTheme.TEXT, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(PopupKit.chip(L.t("%d / %d grup") % [_miting_focus.size(), slots], UiTheme.GOLD))
	_focus_box.add_child(PopupKit.note(L.t("%d seçmen grubu seç (zorunlu; büyük illerde 2, küçük illerde 1). Hedef gruplarda kazanç %s kat.") % [
		slots, _one_decimal(PublicOpinion.MITING_FOCUS_MULT)], UiTheme.TEXT_MUTED, 380))
	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 6)
	_focus_box.add_child(presets)
	for reinforce in [false, true]:
		var button := Button.new()
		button.text = L.t("Tabanını sağlamlaştır") if reinforce else L.t("Yeni seçmen kazan")
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiSkin.skin_button(button)
		button.pressed.connect(func():
			_miting_focus = CardManager.miting_preset_focus(me, province_id, reinforce)
			_fill_focus_panel())
		presets.add_child(button)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	_focus_box.add_child(grid)
	var profile := CardManager.province_profile(province_id)
	var ranked := VoterGroups.groups_by_population(profile)
	for group in ranked:
		grid.add_child(_focus_group_button(group, profile, slots, ranked))
	_focus_box.add_child(PopupKit.note(L.t("Beklenen hitap:%s") % _miting_group_preview(me, province_id, _miting_focus).trim_prefix(L.t(" · hitap:")), UiTheme.GREEN, 380))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	_focus_box.add_child(buttons)
	var ok := Button.new()
	ok.focus_mode = Control.FOCUS_NONE
	ok.text = L.t("ONAYLA · %s") % GameRules.cost_text(GameRules.MITING_FUNDS_COST)
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.custom_minimum_size = Vector2(0, 32)
	UiSkin.skin_color_button(ok, UiTheme.GREEN_DARK)
	ok.pressed.connect(_on_focus_confirmed)
	buttons.add_child(ok)
	var cancel := Button.new()
	cancel.focus_mode = Control.FOCUS_NONE
	cancel.text = L.t("İptal")
	cancel.custom_minimum_size = Vector2(0, 32)
	UiSkin.skin_button(cancel)
	cancel.pressed.connect(_cancel_targeting)
	buttons.add_child(cancel)

## Odak paneli düğmesi: simge + tam ad + ildeki pay; seçiliyse altın yazı ve
## parlak zemin. Odak dolduysa seçili olmayanlar sönük.
func _focus_group_button(group: String, profile: Dictionary, slots: int, ranked: Array) -> Control:
	var selected := _miting_focus.has(group)
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(96, 30)
	var tint := VoterGroups.color(group)
	UiSkin.skin_color_button(button, tint.darkened(0.15) if selected else tint.darkened(0.45))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 4
	row.offset_right = -6
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var icon := VoterGroupIcon.make(group, 18.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var label := Label.new()
	label.text = ("• " if selected else "") + VoterGroups.title(group)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.add_theme_font_size_override("font_size", 9)
	label.add_theme_color_override("font_color", UiTheme.HEAD if selected else UiTheme.TEXT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	var pct := Label.new()
	pct.text = "%" + str(int(roundf(VoterGroups.share(profile, group) * 100.0)))
	pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pct.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pct.add_theme_font_size_override("font_size", 9)
	pct.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	pct.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(pct)
	button.pressed.connect(func():
		VoterGroups.select_focus(_miting_focus, ranked, group, slots)
		_fill_focus_panel()
		_place_focus_panel.call_deferred())
	return button

func _place_focus_panel() -> void:
	if _focus_panel == null or not _focus_panel.visible:
		return
	_focus_panel.reset_size()
	var map := _r(R_MAP)
	var panel_size := _focus_panel.size
	_focus_panel.position = Vector2(map.position.x + (map.size.x - panel_size.x) * 0.5,
		maxf(map.position.y + 40.0, map.end.y - panel_size.y - 8.0))

## Odak onaylandı: hükümet partisi devlet payı seçebiliyorsa finansman paneli
## açılır, değilse miting hemen yapılır.
func _on_focus_confirmed() -> void:
	var me := multiplayer.get_unique_id()
	var province_id := _selected_province
	_focus_panel.hide()
	if province_id == "":
		_cancel_targeting()
		return
	var focus := _miting_focus.duplicate()
	var slots := CardManager.miting_focus_slots(me, province_id)
	if focus.size() < slots:
		# Hedef grup seçimi zorunlu: panel açık kalır.
		_focus_panel.show()
		_show_toast(L.t("Mitingi düzenlemek için %d seçmen grubu seç.") % slots)
		return
	_cancel_targeting()
	if CardManager.can_miting(me, province_id):
		CardManager.miting(province_id, 0.0, focus)
	else:
		_show_toast(_action_block_reason(GameRules.MITING_FUNDS_COST))

## Hedef seçme modunda dokunulan il: vurgulanır, üstte ne olacağı yazar.
func _select_target_province(province_id: String) -> void:
	_selected_province = province_id
	_highlight_province(province_id)
	var me := multiplayer.get_unique_id()
	var pname := ElectionNightSim.province_name(province_id)
	var detail := ""
	if _pending_miting:
		_miting_focus = []
		if CardManager.miting_focus_slots(me, province_id) > 0:
			_open_focus_panel(province_id)
			_set_target_hint(L.t("%s: odak gruplarını seç, ONAYLA'ya bas (ya da ile tekrar dokun)  ·  Butona tekrar dokun: iptal") % pname)
			return
		if _focus_panel != null:
			_focus_panel.hide()
	if _pending_invest:
		detail = _invest_preview(pname)
	elif _pending_miting:
		detail = L.t("%s: miting (%s)%s") % [pname, GameRules.cost_text(GameRules.MITING_FUNDS_COST), _miting_group_preview(me, province_id)]
	elif _pending_org:
		var level := CardManager.organization_level(province_id, me)
		detail = L.t("%s: teşkilat zaten en üst seviyede") % pname if level >= GameRules.ORG_MAX_LEVEL \
			else L.t("%s: teşkilat seviye %d » %d (%s) · %s") % [pname, level, level + 1, GameRules.cost_text(CardManager.org_cost_for(me, province_id)), _org_level_text(level + 1)]
	else:
		var card_type: String = CardManager.my_inventory()[_pending_province_hand_index]
		if card_type == CardPresets.MITING_CARD_TYPE:
			detail = L.t("%s: miting") % pname
		else:
			detail = "%s: %s" % [pname, CardPresets.card_title(card_type)]
	_set_target_hint(L.t("%s  ·  Onaylamak için tekrar dokun") % detail)

# --- Davet / başvuru şeridi ------------------------------------------------------

func _on_opinion_changed() -> void:
	_refresh_disaster()
	# Erken seçim kararı / takvim kayması üst şeritte hemen görünsün.
	_refresh_band_date()
	_refresh_economy()
	_refresh_score_panel()
	_refresh_agenda_banner()
	if _map_color != "parti":
		_apply_map_layer_colors()
	_refresh_org_markers()
	if _province_panel != null and _province_panel.visible:
		_province_panel.refresh()

func _build_target_hint() -> void:
	_target_hint = Label.new()
	_target_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_hint.add_theme_font_size_override("font_size", 16)
	_target_hint.add_theme_color_override("font_color", UiTheme.HEAD)
	_target_hint.add_theme_color_override("font_outline_color", Color.BLACK)
	_target_hint.add_theme_constant_override("outline_size", 6)
	_target_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_hint.z_index = 105
	_target_hint.hide()
	add_child(_target_hint)

func _set_target_hint(text: String) -> void:
	if _target_hint == null:
		return
	_target_hint.text = text
	_target_hint.visible = text != ""
	var viewport_size := get_viewport_rect().size
	_target_hint.position = Vector2(LEFT_PANEL_WIDTH, TOP_STRIP_HEIGHT + 4.0)
	_target_hint.size = Vector2(viewport_size.x - LEFT_PANEL_WIDTH - RIGHT_COLUMN_WIDTH, 24.0 * (text.count("\n") + 1))

## Hedef seçme modunda, çalınabilecek partileri vurgular; geçersiz olanları
## (kendi partin, tek vekili kalmış partiler) soluklaştırır.
func _refresh_target_highlights() -> void:
	var targeting: bool = _pending_target_hand_index != -1
	var me := multiplayer.get_unique_id()
	for child in player_panel_list.get_children():
		var avatar := child as Control
		if avatar == null:
			continue
		var peer_id: int = avatar.get_meta("peer_id", -1)
		var halo: Control = avatar.get_node_or_null("TargetHalo")
		var valid: bool = targeting and peer_id != me and _valid_party_target(peer_id)
		if halo != null:
			halo.visible = valid
		avatar.modulate = Color.WHITE if (not targeting or valid) else Color(0.55, 0.55, 0.55, 1.0)

## Hedef seçme modundayken sağdaki panelden bir partiye tıklanması.
func _on_target_party_clicked(peer_id: int) -> void:
	if _pending_target_hand_index == -1:
		_toggle_profile(peer_id)
		return
	if not _valid_party_target(peer_id):
		return
	var hand_index := _pending_target_hand_index
	_deselect_hand_card()
	CardManager.play_card(hand_index, peer_id)

# --- Kart çekme animasyonu (sadece çeken oyuncunun kendi ekranında) --------

func _on_card_drawn(peer_id: int, card_type: String) -> void:
	if peer_id != multiplayer.get_unique_id():
		return
	var old_hand_size: int = CardManager.my_inventory().size() # state henuz guncellenmedi (eski hal)
	_play_draw_animation(card_type, old_hand_size)

func _play_draw_animation(card_type: String, old_hand_size: int) -> void:
	var flying := CollectorCard.make(card_type, CARD_DISPLAY_SIZE)
	flying.z_index = 100
	flying.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flying.modulate.a = 0.0
	add_child(flying)

	# Deste yok: kart sağ alttaki para levhasının üstünden gelir.
	var deck_rect := _funds_plate.get_global_rect() if _funds_plate != null else Rect2(get_viewport_rect().size - Vector2(180, 180), CARD_DISPLAY_SIZE)
	flying.size = deck_rect.size
	flying.global_position = deck_rect.position

	var viewport_center := get_viewport_rect().size / 2.0
	var center_pos := viewport_center - CARD_DISPLAY_SIZE / 2.0

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(flying, "global_position", center_pos, DRAW_FLY_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(flying, "size", CARD_DISPLAY_SIZE, DRAW_FLY_DURATION)
	tw.tween_property(flying, "modulate:a", 1.0, DRAW_FLY_DURATION * 0.7)
	await tw.finished
	await get_tree().create_timer(DRAW_HOLD_DURATION).timeout

	# Eldeki kartlari (yeni kart dahil) normal (anisiz) diz; ucan kopya bunun
	# UZERINDE, hedef yuvaya inerek "yerlesme" hissi verir.
	_rebuild_hand()
	var insert_index: int = old_hand_size / 2
	if insert_index < hand_container.get_child_count():
		var slot: Control = hand_container.get_child(insert_index)
		var tw2 := create_tween()
		tw2.tween_property(flying, "global_position", slot.global_position, DRAW_SETTLE_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		await tw2.finished

	flying.queue_free()

# --- Kart oynama animasyonu (HERKESİN ekranında) ---------------------------

func _on_card_played(peer_id: int, card_type: String) -> void:
	if CardManager.is_anonymous_card(card_type):
		if peer_id == multiplayer.get_unique_id():
			_show_toast(L.t("Gizli hamle uygulandı. Haber tur sonunda yayınlanacak."))
		return
	var origin_pos: Vector2
	var origin_size: Vector2 = CARD_DISPLAY_SIZE
	if peer_id == multiplayer.get_unique_id() and hand_container.get_child_count() > 0:
		# Kendi kartimizsa, elin ortasindan cikiyormus gibi baslat.
		var mid: Control = hand_container.get_child(hand_container.get_child_count() / 2)
		origin_pos = mid.global_position
	else:
		origin_pos = _avatar_global_position(peer_id, origin_size)
	_play_card_animation(card_type, origin_pos, origin_size)

func _avatar_global_position(peer_id: int, out_size: Vector2) -> Vector2:
	var avatar := _find_avatar_node(peer_id)
	if avatar != null:
		return avatar.global_position - (out_size - avatar.size) * 0.5
	return get_viewport_rect().size / 2.0 - out_size / 2.0

func _play_card_animation(card_type: String, origin_pos: Vector2, origin_size: Vector2) -> void:
	var flying := CollectorCard.make(card_type, CARD_DISPLAY_SIZE)
	flying.z_index = 100
	flying.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flying.size = origin_size
	flying.global_position = origin_pos
	add_child(flying)

	var viewport_center := get_viewport_rect().size / 2.0
	var center_pos := viewport_center - CARD_DISPLAY_SIZE / 2.0

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(flying, "global_position", center_pos, PLAY_FLY_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(flying, "size", CARD_DISPLAY_SIZE, PLAY_FLY_DURATION)
	await tw.finished

	_spawn_puf_particles(viewport_center)

	var tw2 := create_tween()
	tw2.set_parallel(true)
	tw2.tween_property(flying, "scale", Vector2(1.4, 1.4), PLAY_POP_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw2.tween_property(flying, "modulate:a", 0.0, PLAY_POP_DURATION)
	flying.pivot_offset = CARD_DISPLAY_SIZE / 2.0
	await tw2.finished
	flying.queue_free()

func _spawn_puf_particles(center_pos: Vector2) -> void:
	var particles := CPUParticles2D.new()
	add_child(particles)
	particles.position = center_pos
	particles.z_index = 101
	particles.emitting = false
	particles.one_shot = true
	particles.amount = 18
	particles.lifetime = 0.5
	particles.explosiveness = 1.0
	particles.direction = Vector2.UP
	particles.spread = 180.0
	particles.initial_velocity_min = 60.0
	particles.initial_velocity_max = 160.0
	particles.gravity = Vector2(0, 200)
	particles.scale_amount_min = 2.0
	particles.scale_amount_max = 4.0
	particles.color = UiTheme.GOLD
	particles.emitting = true
	await get_tree().create_timer(particles.lifetime + 0.2).timeout
	if is_instance_valid(particles):
		particles.queue_free()

# --- Gölge yardımcıları (hafif estetik derinlik) ---------------------------

func _add_shadow_behind(control: Control, texture: Texture2D) -> TextureRect:
	var shadow := TextureRect.new()
	shadow.texture = texture
	# Dokunun kendi boyutu kontrolü büyütmesin: gölge tam control kadar olsun.
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.modulate = SHADOW_COLOR
	# PRESET_FULL_RECT üst container'a göre hesaplanır (ekranı kaplar!) — bunun
	# yerine control'ün KENDİ anchor/offset'lerini birebir kopyalayıp sadece
	# birkaç piksel kaydırıyoruz, ki gölge tam control'ün boyutunda kalsın.
	shadow.anchor_left = control.anchor_left
	shadow.anchor_top = control.anchor_top
	shadow.anchor_right = control.anchor_right
	shadow.anchor_bottom = control.anchor_bottom
	shadow.grow_horizontal = control.grow_horizontal
	shadow.grow_vertical = control.grow_vertical
	shadow.offset_left = control.offset_left + SHADOW_OFFSET.x
	shadow.offset_top = control.offset_top + SHADOW_OFFSET.y
	shadow.offset_right = control.offset_right + SHADOW_OFFSET.x
	shadow.offset_bottom = control.offset_bottom + SHADOW_OFFSET.y
	var parent := control.get_parent()
	parent.add_child(shadow)
	parent.move_child(shadow, control.get_index())
	return shadow

## Gölgeyi control'ün güncel yerine taşır (control sonradan yeniden
## konumlandırılınca gölge eski, büyük yerinde kalmasın).
func _sync_shadow(shadow: Control, control: Control) -> void:
	if shadow == null:
		return
	shadow.offset_left = control.offset_left + SHADOW_OFFSET.x
	shadow.offset_top = control.offset_top + SHADOW_OFFSET.y
	shadow.offset_right = control.offset_right + SHADOW_OFFSET.x
	shadow.offset_bottom = control.offset_bottom + SHADOW_OFFSET.y


## Sağ sütundaki oyuncu kartı: parti rengi şeridi, logo, parti ve oyuncu adı,
## yer varsa vekil / oy oranı; oylamada partinin oyu. Kendi kartın altın
## rengi parıltıyla ayrışır.
func _build_avatar(peer_id: int, party: Dictionary) -> Control:
	var is_self := peer_id == multiplayer.get_unique_id()
	var is_turn := not CardManager.turn_order.is_empty() and peer_id == CardManager.current_turn_peer_id()
	var color: Color = party.get("bg_color", Color(0.5, 0.5, 0.5))
	var card := PanelContainer.new()
	# Genişliği IZGARA belirler (tek sütun): sabit bir asgari genişlik panelden
	# taşıp satırları sola kaydırıyordu.
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	# SIRA KİMDE: açık zemin + altın çerçeve + "SIRADA" etiketi (nabız gibi atar).
	# BEN: altın rengi isim + "SEN" etiketi. İkisi birlikte olabilir.
	var style := UiSkin.board()
	style.content_margin_left = 6
	# Sıra/hedef çerçevesi kartın üstüne çiziliyor: sayılar kenara değmesin.
	style.content_margin_right = 14
	# SABİT DÜZEN: oyuncu sayısı ne olursa olsun her satır İKİ SATIRDIR ve hiçbir
	# bilgi atılmaz; siyasetçinin adı kısaltılmaz (gerekirse yazısı küçülür).
	#   1. satır: siyasetçinin adı + etiketler (SIRA / SEN / POP / GB / YRD)
	#   2. satır: partisi + açık sekmenin sayı sütunları (başlıklarla hizalı)
	style.content_margin_top = 1 if _avatar_height < 40.0 else 3
	style.content_margin_bottom = 1 if _avatar_height < 40.0 else 3
	UiSkin.apply_style(card, "panel", style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	# Solda parti renginde şerit: kartın kime ait olduğu ilk bakışta belli.
	row.add_child(UiTheme.stripe(color))
	var badge_size: float = clampf(_avatar_height - 12.0, 22.0, 40.0)
	var badge := PartyBadge.build(party, Vector2(badge_size, badge_size), BADGE_ICON_PIXEL_SIZE)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(badge)

	# YAZI BOYUTU satır yüksekliğine göre biraz küçülür (bilgi atılmaz): 8 oyuncuda
	# ad 12, parti 10; az oyuncuda ad 14, parti 12.
	var name_size: int = clampi(int((_avatar_height - 6.0) * 0.42), 10, UiTheme.FS_SMALL)
	var party_size: int = maxi(9, name_size - 2)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", -4 if _avatar_height < 40.0 else -2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(info)
	var independent := PartyManager.is_independent(peer_id)
	var party_text := L.t("Bağımsız") if independent else String(party.get("name", "?"))
	var party_color: Color = UiTheme.TEXT_MUTED if independent else color.lightened(0.45)

	# 1. SATIR: ad + etiketler.
	var first := HBoxContainer.new()
	first.add_theme_constant_override("separation", 3)
	first.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(first)
	var tags: Array = []
	if is_turn:
		tags.append([L.t("SIRA"), UiTheme.TEXT, UiTheme.INK_TEXT])
	if is_self:
		tags.append([L.t("SEN"), UiTheme.GOLD, UiTheme.TEXT_ON_GOLD])
	if PartyManager.is_deputy(peer_id):
		tags.append([L.t("YRD"), color, UiTheme.TEXT])
	elif PartyManager.deputy_of(peer_id) != -1:
		tags.append([L.t("GB"), color, UiTheme.TEXT])
	var tags_width := 0.0
	for tag in tags:
		tags_width += String(tag[0]).length() * 7.5 + 12.0
	var name_text := PoliticianPresets.display_name(peer_id)
	var name_width := _row_text_width(badge_size) - tags_width
	var name_label := _avatar_label(name_text, _fit_font_size(name_text, name_width, name_size, 9),
		UiTheme.GOLD if is_self else UiTheme.TEXT)
	name_label.clip_text = false
	name_label.add_theme_font_override("font", UiTheme.mono(true))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	first.add_child(name_label)
	for tag in tags:
		var tag_control := _avatar_tag(String(tag[0]), tag[1], tag[2])
		tag_control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		first.add_child(tag_control)

	# 2. SATIR: parti + sayı sütunları.
	var second := HBoxContainer.new()
	second.add_theme_constant_override("separation", 5)
	second.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(second)
	var party_label := _avatar_label(party_text, party_size, party_color)
	party_label.add_theme_font_override("font", UiTheme.mono(true))
	party_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	second.add_child(party_label)
	# AÇIK SEKMENİN SAYI SÜTUNLARI (başlıkları tablonun ilk satırında).
	for cell in _player_row_values(peer_id, is_self):
		second.add_child(cell)
	# Hangi oyuncuya ait olduğu düğümün ÜSTÜNDE saklanıyor: hover tespiti ve
	# tooltip konumu panelin çocuk SIRASINA güvenmez (bkz. _party_under_mouse).
	card.set_meta("peer_id", peer_id)
	# Oylama sırasında kartın sağında partinin oyu (ya da beklendiği) yazar.
	if GovernmentManager.is_voting() and GovernmentManager.eligible_voter_ids().has(peer_id):
		var voted: bool = GovernmentManager.votes.has(peer_id)
		var tag := _avatar_label(GovernmentManager.vote_text(GovernmentManager.votes[peer_id]) if voted else "…", 11,
			VOTE_COLORS[int(GovernmentManager.votes[peer_id])] if voted else UiTheme.TEXT_MUTED)
		tag.clip_text = false
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		first.add_child(tag)
	# Vekil çalma hedefi vurgusu (bkz. _refresh_target_highlights).
	var halo := Panel.new()
	halo.name = L.t("TargetHalo")
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiSkin.apply_style(halo, "panel", UiSkin.ring(UiTheme.GOLD))
	halo.visible = false
	card.add_child(halo)
	if is_turn:
		var frame := Panel.new()
		frame.name = L.t("TurnFrame")
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UiSkin.apply_style(frame, "panel", UiSkin.ring(UiTheme.TEXT))
		card.add_child(frame)
		var pulse := frame.create_tween().set_loops()
		pulse.tween_property(frame, "modulate:a", 0.35, 0.7).set_trans(Tween.TRANS_SINE)
		pulse.tween_property(frame, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	var wrap := card
	# Hedef seçme modunda (vekil çalma kartı) bu partiye tıklanabilir.
	wrap.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_on_target_party_clicked(peer_id)
	)
	return wrap

## peer_id'ye ait avatar düğümünü bulur (yoksa null). Silinmek üzere işaretli
## düğümleri atlar.
func _find_avatar_node(peer_id: int) -> Control:
	peer_id = CardManager.party_of(peer_id)  # plaketler parti başına
	for child in player_panel_list.get_children():
		if not is_instance_valid(child) or child.is_queued_for_deletion():
			continue
		var control := child as Control
		if control != null and control.get_meta("peer_id", -1) == peer_id:
			return control
	return null

## Parti kartına dokununca profil açılır; aynı karta tekrar dokununca kapanır.
func _toggle_profile(peer_id: int) -> void:
	if _profile_peer_id != peer_id:
		_profile_peer_id = peer_id
		_show_tooltip_for(peer_id)

## Profil kartındaki parti işlemleri (bkz. PartyInfoCard._actions).
func _on_party_action(kind: String, _peer_id: int) -> void:
	_hide_profile()
	match kind:
		"resign":
			CardManager.resign_from_party()

func _hide_profile() -> void:
	_profile_peer_id = -1
	if hover_tooltip != null:
		hover_tooltip.hide()
	if _profile_scroll != null:
		_profile_scroll.queue_free()
		_profile_scroll = null
	_update_left_dock()

## Sol paneli kaplayan yuva (hükümet ve log bunun altında kalır).
func _ensure_left_dock() -> void:
	if _left_dock != null:
		return
	_left_dock = Panel.new()
	UiSkin.apply_style(_left_dock, "panel", StyleBoxEmpty.new())
	_left_dock.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_left_dock.mouse_filter = Control.MOUSE_FILTER_STOP
	_left_dock.clip_contents = true
	_left_dock.hide()
	# Sıra göstergesi ve oyun bilgisi yerinde kalır; sadece hükümet + log alanı.
	government_vbox.get_parent().add_child(_left_dock)
	government_vbox.get_parent().move_child(_left_dock, government_vbox.get_index())

func _dock_width() -> float:
	var parent := government_vbox.get_parent() as Control
	return parent.size.x if parent.size.x > 0.0 else LEFT_PANEL_WIDTH - 28.0

## Sol paneldeki kartların doğal genişliği; panele sığacak kadar ölçeklenir.
const DOCK_CONTENT_WIDTH := 300.0
func _dock_scale() -> float:
	return minf(1.0, _dock_width() / DOCK_CONTENT_WIDTH)

func _update_left_dock() -> void:
	if _left_dock == null:
		return
	var showing := (_province_panel != null and _province_panel.embedded_mode and _province_panel.visible) or _profile_scroll != null
	var was_showing := _left_dock.visible
	_left_dock.visible = showing
	# 0.0.386: il / parti kartı açılırken yumuşakça belirir; kapanınca alttaki
	# sekme içeriği belirir.
	if showing and not was_showing:
		UiMotion.fade_in(_left_dock, 0.16)
	elif was_showing and not showing:
		for node in [government_vbox, _event_log]:
			if node != null and node.visible:
				UiMotion.fade_in(node, 0.16)
	for node in [government_vbox, _event_log]:
		if node != null:
			node.visible = not showing
	_refresh_side_tabs()

## Satırdaki metin alanının genişliği (şerit, rozet ve kenar payları hariç).
func _row_text_width(badge_size: float) -> float:
	var width: float = player_panel_list.size.x if player_panel_list != null and player_panel_list.size.x > 0.0 \
		else RIGHT_COLUMN_WIDTH - 24.0
	return width - 6.0 - 14.0 - 6.0 - badge_size - 10.0

## Metin bu genişliğe sığana kadar yazı boyutunu küçültür (isim kısaltılmaz).
func _fit_font_size(text: String, width: float, largest: int, smallest: int) -> int:
	var font := UiTheme.mono(true)
	for size in range(largest, smallest - 1, -1):
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
			return size
	return smallest

## Oy durumu: renkli daire içinde beyaz (açık zeminde lacivert) simge.
func _vote_chip(bg: Color, icon_name: String, tip: String) -> Control:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", UiSkin.flat(bg, 99))
	chip.custom_minimum_size = Vector2(18, 18)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.mouse_filter = Control.MOUSE_FILTER_PASS
	chip.tooltip_text = tip
	var icon := UiIcons.rect(icon_name, 12.0, UiSkin.text_on(bg), 3.0)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	chip.add_child(icon)
	return chip

func _avatar_tag(text: String, bg: Color, fg: Color) -> Control:
	var tag := Label.new()
	tag.text = text
	tag.add_theme_font_override("font", UiTheme.body_black())
	tag.add_theme_font_size_override("font_size", 10)
	tag.add_theme_color_override("font_color", fg)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Konsept A .tg: köşesi 5 px düz etiket.
	var style := BoardBox.new()
	style.fill = bg
	style.set_radius(5.0)
	style.content_margin_left = 5.0
	style.content_margin_right = 5.0
	style.content_margin_top = 0
	style.content_margin_bottom = 0
	tag.add_theme_stylebox_override("normal", style)
	tag.add_theme_constant_override("line_spacing", 0)
	return tag

func _avatar_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.clip_text = true
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

## Parti profili (bkz. PartyInfoCard): dokunulan oyuncu kartının soluna.
func _show_tooltip_for(peer_id: int) -> void:
	_ensure_left_dock()
	if _province_panel != null:
		_province_panel.hide()
	var keep_scroll := 0
	if _profile_scroll != null:
		# Aynı partinin profili tazeleniyorsa kaydırılan yer korunur; başka
		# partiye geçince en üstten başlar.
		if _profile_scroll_peer == peer_id:
			keep_scroll = _profile_scroll.scroll_vertical
		_profile_scroll.queue_free()
	_profile_scroll_peer = peer_id
	_profile_scroll = SmoothScrollContainer.new()
	_profile_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_left_dock.add_child(_profile_scroll)
	_fit_profile_scroll()
	PopupKit.embedded = true
	var card := PartyInfoCard.build(peer_id, multiplayer.get_unique_id(), _on_party_action,
		_dock_width() - 10.0, _hide_profile)
	PopupKit.embedded = false
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_profile_scroll.add_child(card)
	_update_left_dock()
	await get_tree().process_frame
	if is_instance_valid(_profile_scroll):
		_fit_profile_scroll()
		_profile_scroll.scroll_vertical = keep_scroll

## Profil, doğal genişliğinde çizilip sol panele sığacak kadar küçültülür.
func _fit_profile_scroll() -> void:
	_profile_scroll.position = Vector2.ZERO
	_profile_scroll.size = _left_dock.size

# --- Hükümet / meclis oylaması ---------------------------------------------

## Vekil çalma kartıyla sandalye dağılımı değişti: parlamento, oy paneli,
## puan tablosu ve hükümet paneli hepsi bundan etkilenir.
func _on_seats_changed() -> void:
	_refresh_results_panels()
	_refresh_government_panel()
	_refresh_score_panel()

## Hükümet kurma görevi BENDEYSE görev dağıtım ekranına geçiyoruz; diğer
## oyuncular "Hükümet kuruluyor…" bekleme perdesini görüyor.
func _on_government_phase_changed() -> void:
	_refresh_side_tabs()
	_refresh_economy()
	_refresh_vote_ui()
	_refresh_action_buttons()
	_refresh_government_panel()
	_refresh_waiting_overlay()
	_refresh_pass_button()
	_rebuild_hand()
	# 0.0.380: meclis oylaması protokol ekranını KAPATMAZ; ekranda "OY VER"
	# düğmesi çıkar (oy verilmediyse), oyuncu isterse kapatıp oylamaya geçer.
	if _pres_panel != null:
		_pres_panel.set_vote_alert(GovernmentManager.phase == GovernmentManager.Phase.VOTING
			and not GovernmentManager.has_voted(multiplayer.get_unique_id()) and GovernmentManager.eligible_voter_ids().has(multiplayer.get_unique_id()))
	if _leaving_for_results:
		return  # önce seçim sonuçları oynasın (bkz. _on_election_completed)
	if GovernmentManager.phase == GovernmentManager.Phase.FORMING and GovernmentManager.is_my_mandate() \
			and not CardManager.game_finished:
		SceneTransition.fade_to_scene("res://scenes/GovernmentFormation.tscn")

## Görevli olmayan herkes, teklif meclise gelene kadar bu perdeyi görür.
func _refresh_waiting_overlay() -> void:
	var forming: bool = GovernmentManager.phase == GovernmentManager.Phase.FORMING
	# Seçim sonucu henüz gösterilmediyse (sonuç ekranına geçiliyor ya da seçim
	# gecesi payı sürüyor) perde görevli partiyi açık etmesin: spoiler.
	var results_pending: bool = _leaving_for_results 		or GovernmentManager.phase_seconds_left() > GameRules.FORMATION_TIMEOUT + 0.5
	_waiting_overlay.visible = forming and not GovernmentManager.is_my_mandate() and not results_pending
	if not _waiting_overlay.visible:
		return
	var holder: int = GovernmentManager.mandate_peer_id()
	if holder != _waiting_badge_holder:
		_waiting_badge_holder = holder
		for child in _waiting_badge_slot.get_children():
			child.queue_free()
		var badge := PartyBadge.build(PartyManager.data_of(holder), Vector2(96, 96), 192)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_waiting_badge_slot.add_child(badge)
		_waiting_badge_slot.position = Vector2(get_viewport_rect().size.x * 0.5 - 48.0, get_viewport_rect().size.y * 0.5 - 190.0)
	_waiting_label.text = L.t("HÜKÜMET KURULUYOR\n\n%s (%s)\ngörev dağılımını hazırlıyor…\n\n%d. teklif hakkı  ·  Süre: %s") % [
		_party_name_of(holder),
		_leader_name_of(holder),
		GovernmentManager.current_attempt_number(),
		GameRules.format_seconds(GovernmentManager.phase_seconds_left()),
	]

func _build_waiting_overlay() -> void:
	_waiting_overlay = Control.new()
	_waiting_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_waiting_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_waiting_overlay.z_index = 120
	_waiting_overlay.hide()

	var backdrop := UiSkin.panel_background()
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.modulate = Color(1, 1, 1, 0.93)
	_waiting_overlay.add_child(backdrop)

	_waiting_badge_slot = CenterContainer.new()
	_waiting_badge_slot.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_waiting_badge_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_waiting_overlay.add_child(_waiting_badge_slot)

	_waiting_label = Label.new()
	_waiting_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_waiting_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_waiting_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_waiting_label.add_theme_font_override("font", UiTheme.mono())
	_waiting_label.add_theme_font_size_override("font_size", UiTheme.FS_HEAD)
	_waiting_label.add_theme_color_override("font_color", UiTheme.TEXT)
	_waiting_overlay.add_child(_waiting_label)

	add_child(_waiting_overlay)

func _on_vote_pressed(choice: int) -> void:
	GovernmentManager.cast_vote(choice)

## Oy düğmesi: simge üstte, ad altta, kendi renginde (kapalıyken koyulaşır).
## Meclis oy düğmesi hamle düğmesiyle aynı: iki satır (ad + kısa açıklama),
## aynı yazı ölçümü, aynı renkli zemin; simge yok.
func _style_vote_button(button: Button, title: String, subtitle: String, color: Color, icon_name: String = "") -> void:
	button.icon = null
	button.set_meta("action_icon", icon_name)
	button.set_meta("action_stack", true)
	button.custom_minimum_size = Vector2(ACTION_BUTTON_WIDTH, ACTION_BUTTON_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.add_theme_constant_override("line_spacing", -1)
	_set_action_text(button, title, subtitle)
	button.set_meta("action_color", color)
	UiSkin.skin_action_button(button, color, true)

## HEDEF YARDIMCISI (0.0.334): hedef grubun yasası oylanırken EVET, karşıt
## grubunki oylanırken HAYIR düğmesinde yılan (beyaz + grubun rengi).
var _vote_target_key := ""

func _refresh_vote_targets(can_vote: bool) -> void:
	var yes_group := ""
	var no_group := ""
	if can_vote and GovernmentManager.proposal_kind == GovernmentManager.KIND_LAW 			and not CardPresets.is_tax_law(GovernmentManager.proposal_law):
		var law := CardPresets.law_data(GovernmentManager.proposal_law)
		var group := String(law.get("group", ""))
		if VoterGroups.is_group(group):
			var rival := VoterGroups.opposite(group)
			if TargetHelper.has(group):
				yes_group = group
			if TargetHelper.has(rival):
				no_group = rival
	var key := yes_group + "|" + no_group
	if key == _vote_target_key:
		return
	_vote_target_key = key
	TargetHelper.set_snake(vote_yes_button, false, "")
	TargetHelper.set_snake(vote_no_button, false, "")
	if yes_group != "":
		TargetHelper.set_snake(vote_yes_button, true, yes_group)
	if no_group != "":
		TargetHelper.set_snake(vote_no_button, true, no_group)

## Oylama butonları: teklif yokken (ya da oyumu kullandıysam) koyu ve
## tıklanamaz, oylama açıkken renkli.
func _refresh_vote_ui() -> void:
	var can_vote: bool = GovernmentManager.is_voting() \
		and GovernmentManager.eligible_voter_ids().has(multiplayer.get_unique_id()) \
		and not GovernmentManager.has_voted(multiplayer.get_unique_id())

	vote_yes_button.disabled = not can_vote
	vote_no_button.disabled = not can_vote
	# Koalisyon teklifinde ortak çekimser kalamaz: ya EVET ya HAYIR.
	_abstain_button.disabled = not can_vote or GovernmentManager.is_coalition_stage()
	for vote_button in [vote_yes_button, _abstain_button, vote_no_button]:
		_sync_action_text(vote_button)
	_refresh_vote_targets(can_vote)

	proposal_label.text = GovernmentHud.proposal_status_text(multiplayer.get_unique_id())
	proposal_label.visible = GovernmentManager.is_voting() and GovernmentManager.proposal_kind != GovernmentManager.KIND_LAW
	_refresh_proposer_chip()
	# Oylama sürerken özet satırının yerinde EVET / HAYIR çubuğu.
	if _vote_bar != null:
		var voting := GovernmentManager.is_voting()
		_vote_bar.visible = voting
		if _parl_chips != null:
			_parl_chips.visible = not voting and not CardManager.last_seats.is_empty()
		if voting:
			_vote_bar.refresh()

## TEKLİFİ VEREN PARTİ: yasa/gensoru/hükümet oylamasında meclis diyagramının
## köşesinde logosu ve adıyla durur. Eskiden bu bilgi diyagramın altındaki
## uzun ipucu satırındaydı.
func _refresh_proposer_chip() -> void:
	if _proposer_chip == null:
		_proposer_stack = VBoxContainer.new()
		_proposer_stack.add_theme_constant_override("separation", 4)
		_proposer_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_proposer_stack.position = Vector2(6, 6)
		parliament_diagram.add_child(_proposer_stack)
		_proposer_chip = _corner_chip()
		_proposer_row = _proposer_chip.get_child(0)
		_proposer_stack.add_child(_proposer_chip)
	var peer_id := GovernmentManager.proposal_peer_id
	var active: bool = GovernmentManager.is_voting() and peer_id != -1
	_proposer_stack.visible = active
	if not active:
		return
	# TEK SATIR ve DAR: yarım dairenin üstünde kalan boş şerit ancak bu kadar
	# yer bırakıyor, daha yükseği koltukların üstüne biniyor.
	_fill_corner_chip(_proposer_chip, PartyBadge.build(PartyManager.data_of(peer_id),
		Vector2(22, 22), BADGE_ICON_PIXEL_SIZE), _party_name_of(peer_id))
	_proposer_stack.reset_size()
	_refresh_change_stack()

var _proposer_stack: VBoxContainer

## OYLAMA ŞERİDİ (0.0.330): anayasa, vergi ve grup yasası oylamasında meclis
## panelinin EN ÜSTÜNDE boydan boya şerit: solda teal başlık (tür + getiren),
## sağında her değişen kural kendi oyuğunda ("eski → yeni"). Yalnız neyin
## oylandığı yazar; etki bilgisi yok. Meclis başlığı şerit varken gizlenir.
var _change_band: HBoxContainer
var _change_key := ""

func _refresh_change_stack() -> void:
	if _change_band == null:
		var title_row := _parl_title.get_parent() if _parl_title != null else null
		var vbox := title_row.get_parent() if title_row != null else null
		if vbox == null:
			return
		_change_band = HBoxContainer.new()
		_change_band.add_theme_constant_override("separation", 6)
		_change_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vbox.add_child(_change_band)
		vbox.move_child(_change_band, title_row.get_index() + 1)
	# Yalnız büyük oylama görünümünde: sağ sütundaki küçük meclise şerit sığmaz.
	var band := _proposal_band() if _vote_swapped else {}
	_change_band.visible = not band.is_empty()
	(_parl_title.get_parent() as Control).visible = band.is_empty()
	if band.is_empty():
		_change_key = ""
		return
	if _proposer_stack != null:
		_proposer_stack.visible = false
	var key := str(band)
	if key == _change_key:
		return
	_change_key = key
	for child in _change_band.get_children():
		_change_band.remove_child(child)
		child.queue_free()
	# Konsept A .lawc: renkli simge karosu (köşede getiren partinin pulu),
	# yanında başlık ve altında değişiklik hapları.
	_change_band.add_theme_constant_override("separation", 12)
	_change_band.add_child(_band_tile(band))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 4)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_change_band.add_child(info)
	var head := Label.new()
	head.text = String(band["title"])
	head.add_theme_font_override("font", UiTheme.mono(true))
	head.add_theme_font_size_override("font_size", 20)
	head.add_theme_color_override("font_color", UiTheme.INK)
	head.tooltip_text = String(band["by"])
	head.mouse_filter = Control.MOUSE_FILTER_PASS
	info.add_child(head)
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 4)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(chips)
	for cell in band["cells"]:
		_band_chips(chips, cell)

## {"title", "by", "cells"}; hücre: {"key", "old", "new"} (değişen kural) ya da
## {"key", "text", "group"?, "ratio"?} (grup yasası: ad ve seçmen grubu).
func _proposal_band() -> Dictionary:
	if not GovernmentManager.is_voting() or GovernmentManager.proposal_peer_id == -1:
		return {}
	var by := L.t("%s getirdi") % _party_name_of(GovernmentManager.proposal_peer_id)
	var cells: Array = []
	if GovernmentManager.proposal_kind == GovernmentManager.KIND_LAW:
		if CardPresets.is_tax_law(GovernmentManager.proposal_law):
			cells.append({"key": L.t("Vergi"), "old": Economy.tax_title(CardManager.tax_level()),
				"new": Economy.tax_title(CardPresets.tax_law_level(GovernmentManager.proposal_law))})
			return {"title": L.t("VERGİ YASASI"), "by": by, "cells": cells, "kind": "tax"}
		var law := CardPresets.law_data(GovernmentManager.proposal_law)
		if law.is_empty():
			return {}
		cells.append({"key": L.t("Seçmen grubu"), "text": String(law["group_title"]), "group": String(law["group"])})
		return {"title": L.t(String(law["title"])), "by": by, "cells": cells, "kind": "group", "group": String(law["group"])}
	if GovernmentManager.proposal_kind != GovernmentManager.KIND_CONSTITUTION:
		return {}
	var payload := GovernmentManager.proposal_assignments
	var threshold := MultiplayerManager.snap_threshold(float(payload.get("threshold", MultiplayerManager.election_threshold)))
	if not is_equal_approx(threshold, MultiplayerManager.election_threshold):
		cells.append({"key": L.t("Baraj"), "old": "%%%s" % L.dec(MultiplayerManager.election_threshold, 1),
			"new": "%%%s" % L.dec(threshold, 1)})
	var interval := GameRules.snap_interval(float(payload.get("interval", MultiplayerManager.election_interval)))
	if not is_equal_approx(interval, MultiplayerManager.election_interval):
		cells.append({"key": L.t("Seçim sıklığı"), "old": L.t("%s yılda bir") % GameRules.years_text(MultiplayerManager.election_interval),
			"new": L.t("%s yılda bir") % GameRules.years_text(interval)})
	var method := String(payload.get("seat_method", MultiplayerManager.seat_method))
	if method != MultiplayerManager.seat_method:
		cells.append({"key": L.t("Sayım yöntemi"), "old": ElectionModel.method_title(MultiplayerManager.seat_method),
			"new": ElectionModel.method_title(method)})
	for key in ["province_seats", "national_seats"]:
		var now := int(MultiplayerManager.world_settings[key])
		var proposed := int(payload.get(key, now))
		if proposed != now:
			cells.append({"key": L.t("İl milletvekilleri") if key == "province_seats" else L.t("Ulusal milletvekilleri"),
				"old": str(now), "new": str(proposed)})
	if cells.is_empty():
		cells.append({"key": L.t("Kurallar"), "text": L.t("değişmiyor")})
	return {"title": L.t("ANAYASA"), "by": by, "cells": cells, "kind": "constitution"}

## Yasa türünün renkli karosu; sağ alt köşede teklifi getiren partinin pulu.
func _band_tile(band: Dictionary) -> Control:
	var kind := String(band.get("kind", ""))
	var color := Color("FFC53D")
	if kind == "group":
		color = VoterGroups.color(String(band.get("group", "")))
	elif kind == "constitution":
		color = Color("FFAA22")
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(52, 52)
	holder.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tile := Panel.new()
	tile.add_theme_stylebox_override("panel", UiSkin.flat(color, 14))
	tile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(tile)
	var icon: TextureRect
	if kind == "group":
		icon = TextureRect.new()
		icon.texture = GroupIconSvg.texture_px(String(VoterGroups.data(String(band.get("group", ""))).get("icon", band.get("group", ""))), 64)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	else:
		icon = UiIcons.rect("coin" if kind == "tax" else "news", 28.0, UiSkin.text_on(color), 2.6)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_left = 12
	icon.offset_top = 12
	icon.offset_right = -12
	icon.offset_bottom = -12
	holder.add_child(icon)
	var peer_id := GovernmentManager.proposal_peer_id
	if peer_id != -1:
		var badge := PartyBadge.build(PartyManager.data_of(peer_id), Vector2(22, 22), BADGE_ICON_PIXEL_SIZE)
		badge.position = Vector2(36, 36)
		badge.size = Vector2(22, 22)
		badge.mouse_filter = Control.MOUSE_FILTER_PASS
		badge.tooltip_text = String(band.get("by", ""))
		holder.add_child(badge)
	return holder

## Değişiklik hapları: eski (gri) -> yeni (yeşil) ya da tek bilgi hapı.
func _band_chips(parent: Control, cell_data: Dictionary) -> void:
	if cell_data.has("old"):
		var old := _band_pill(String(cell_data["old"]), UiTheme.SLOT, UiTheme.INK)
		old.tooltip_text = String(cell_data["key"])
		parent.add_child(old)
		var arrow := UiIcons.rect("next", 14.0, UiTheme.TEXT_MUTED, 2.6)
		parent.add_child(arrow)
		parent.add_child(_band_pill(String(cell_data["new"]), UiTheme.GREEN, Color.WHITE))
		return
	var pill := _band_pill(String(cell_data["text"]), UiTheme.SLOT, UiTheme.INK)
	pill.tooltip_text = String(cell_data["key"])
	if cell_data.has("group"):
		var row := pill.get_child(0) as HBoxContainer
		var gicon := VoterGroupIcon.make(String(cell_data["group"]), 16.0)
		row.add_child(gicon)
		row.move_child(gicon, 0)
	parent.add_child(pill)

func _band_pill(text: String, bg: Color, fg: Color) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := UiSkin.flat(bg, 8)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	pill.add_theme_stylebox_override("panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(row)
	var label := Label.new()
	label.text = text.to_upper() if text.length() < 14 else text
	label.add_theme_font_override("font", UiTheme.body_black())
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", fg)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	return pill

func _band_title_cell(title: String, by: String) -> PanelContainer:
	var cell := PanelContainer.new()
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiSkin.chip_box(UiTheme.TEAL)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 5
	style.content_margin_bottom = 7
	UiSkin.apply_style(cell, "panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 1)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(box)
	var head := Label.new()
	head.text = title
	head.add_theme_font_override("font", UiTheme.mono(true))
	head.add_theme_font_size_override("font_size", 15)
	head.add_theme_color_override("font_color", UiTheme.ON_COLOR)
	box.add_child(head)
	var sub := Label.new()
	sub.text = by
	sub.add_theme_font_size_override("font_size", 10)
	sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	box.add_child(sub)
	return cell

func _band_cell(cell_data: Dictionary) -> PanelContainer:
	var cell := PanelContainer.new()
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.size_flags_stretch_ratio = float(cell_data.get("ratio", 1.0))
	var style := UiSkin.groove()
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 5
	style.content_margin_bottom = 5
	UiSkin.apply_style(cell, "panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.add_child(box)
	var key := Label.new()
	key.text = String(cell_data["key"]).to_upper()
	key.add_theme_font_override("font", UiTheme.body_black())
	key.add_theme_font_size_override("font_size", 9)
	key.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	box.add_child(key)
	var value := RichTextLabel.new()
	value.bbcode_enabled = true
	value.fit_content = true
	value.scroll_active = false
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	value.add_theme_font_override("normal_font", UiTheme.body_black())
	value.add_theme_font_size_override("normal_font_size", 12)
	value.add_theme_color_override("default_color", UiTheme.TEXT)
	var big := "[font=%s][font_size=15][color=#%s]%%s[/color][/font_size][/font]" % [UiTheme.FONT_MONO_BOLD, UiTheme.TEAL.to_html(false)]
	if cell_data.has("old"):
		value.autowrap_mode = TextServer.AUTOWRAP_OFF
		value.text = "[color=#%s][s]%s[/s][/color]  [color=#%s]→[/color]  %s" % [UiTheme.TEXT_MUTED.to_html(false),
			_bb_safe(String(cell_data["old"])), UiTheme.GOLD_DIM.to_html(false), big % _bb_safe(String(cell_data["new"]))]
		box.add_child(value)
		return cell
	value.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	value.text = big % _bb_safe(String(cell_data["text"]))
	if cell_data.has("group"):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(VoterGroupIcon.make(String(cell_data["group"]), 20.0))
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(value)
		box.add_child(row)
	else:
		box.add_child(value)
	return cell

static func _bb_safe(text: String) -> String:
	return text.replace("[", "[lb]")

func _corner_chip() -> PanelContainer:
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiSkin.groove()
	style.set_content_margin_all(6)
	UiSkin.apply_style(chip, "panel", style)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(row)
	return chip

func _fill_corner_chip(chip: PanelContainer, icon: Control, text: String) -> void:
	var row := chip.get_child(0)
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	row.add_child(icon)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 11)
	label.clip_text = true
	label.custom_minimum_size = Vector2(72, 22)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	chip.reset_size()

## Oylanan teklifin kısa türü (rozetin üst satırı).
func _proposal_kind_title() -> String:
	match GovernmentManager.proposal_kind:
		GovernmentManager.KIND_LAW: return L.t("YASAYI GETİREN")
		GovernmentManager.KIND_GOVERNMENT: return L.t("HÜKÜMETİ KURAN")
		GovernmentManager.KIND_CENSURE: return L.t("GENSORUYU VEREN")
		GovernmentManager.KIND_EARLY: return L.t("ÖNERGEYİ VEREN")
		GovernmentManager.KIND_CONSTITUTION: return L.t("DEĞİŞİKLİĞİ GETİREN")
	return L.t("TEKLİFİ VEREN")

func _party_name_of(peer_id: int) -> String:
	return GovernmentHud.party_name_of(peer_id)

func _leader_name_of(peer_id: int) -> String:
	return GovernmentHud.leader_name_of(peer_id)

func _refresh_government_panel() -> void:
	GovernmentHud.fill_government_panel(government_vbox)

## Puan tablosu da aynı evrensel tabloda (DURUM sekmesi).
func _refresh_score_panel() -> void:
	_rebuild_player_panel()
	_refresh_score_table()

# --- Hamleler: yasa tasarla, teşkilat, karalama hedefi -------------------

## Hamle düğmelerinin ortak puntosu (MECLİS, İTTİFAK, KONGRE, TURU BİTİR).
## Konsept .act: 32 px.
const ACTION_FONT_SIZE := 20
## Kasa rengi: dolar banknotunun koyu yeşili (0.0.242).

## Sağ sütunun alt kısmı (aşağıdan yukarı): sıra göstergesi, pas, deste ve
## yanında YASA TASARLA / İL BAŞKANLIĞI butonları, para. Parti kartları üstte
## kalan alana sığar.
func _place_right_column_controls() -> void:
	# RIHTIMIN ORTASI: üstte onay · meclis · hazine şeridi (48), altında kasa
	# hapı (52); ikisi de el ile hamleler arasında ortalı.
	if _funds_plate == null:
		return
	_ensure_stats_chip()
	_refresh_stats_chip()
	var area := _r(R_FUNDS)
	var cluster := get_node_or_null("ActionsPanel/ActionsMargin/ActionsVBox/ActionCluster") as Control
	var left := _r(R_HAND).end.x
	var right := area.end.x
	if cluster != null:
		var cw := cluster.get_combined_minimum_size().x
		right = _r(R_ACTIONS).end.x - cw
	var center := (left + right) * 0.5
	var s := _stats_chip.get_combined_minimum_size()
	_stats_chip.size = Vector2(s.x, 48.0)
	_stats_chip.position = Vector2(roundf(center - s.x * 0.5), area.position.y)
	var f := _funds_plate.get_combined_minimum_size()
	_funds_plate.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_funds_plate.size = Vector2(f.x, 52.0)
	_funds_plate.position = Vector2(roundf(center - f.x * 0.5), area.position.y + 60.0)

## ONAY · MECLİS · HAZİNE ŞERİDİ (konsept G): kalp + hükümet onayı, partilerin
## vekil payı çubuğu, bina + devlet hazinesi.
var _stats_chip: PanelContainer
var _stats_approval: Label
var _stats_bar: Control
var _stats_treasury: Label
const STATS_BAR_W := 150.0

func _ensure_stats_chip() -> void:
	if _stats_chip != null:
		return
	_stats_chip = PanelContainer.new()
	_stats_chip.mouse_filter = Control.MOUSE_FILTER_PASS
	var box := UiSkin.flat(UiTheme.ROW, 99)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 0
	box.content_margin_bottom = 0
	_stats_chip.add_theme_stylebox_override("panel", box)
	add_child(_stats_chip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stats_chip.add_child(row)
	var heart := UiIcons.rect("heartf", 20.0, UiTheme.RED)
	heart.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heart.mouse_filter = Control.MOUSE_FILTER_PASS
	heart.tooltip_text = L.t("Hükümet onayı")
	row.add_child(heart)
	_stats_approval = _stats_label()
	row.add_child(_stats_approval)
	_stats_bar = Control.new()
	_stats_bar.custom_minimum_size = Vector2(STATS_BAR_W, 12)
	_stats_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stats_bar.mouse_filter = Control.MOUSE_FILTER_PASS
	_stats_bar.tooltip_text = L.t("Meclis")
	_stats_bar.draw.connect(_draw_stats_bar)
	row.add_child(_stats_bar)
	var bank := UiIcons.rect("bank", 20.0, UiTheme.INK)
	bank.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bank.mouse_filter = Control.MOUSE_FILTER_PASS
	bank.tooltip_text = L.t("Devlet hazinesi")
	row.add_child(bank)
	_stats_treasury = _stats_label()
	row.add_child(_stats_treasury)
	# Ayraçlar (1 px dikey çizgi) onayın ve çubuğun arkasında.
	for index in [2, 4]:
		var line := ColorRect.new()
		line.color = UiTheme.SLOT
		line.custom_minimum_size = Vector2(1, 26)
		line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(line)
		row.move_child(line, index)

func _stats_label() -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", UiTheme.mono(true))
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", UiTheme.INK)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _refresh_stats_chip() -> void:
	if _stats_chip == null:
		return
	if CardManager.has_approval():
		UiMotion.count_label(_stats_approval, CardManager.approval_value(), func(v: float) -> String: return str(int(roundf(v))))
	else:
		_stats_approval.remove_meta("count_value")
		_stats_approval.text = "–"
	UiMotion.count_label(_stats_treasury, CardManager.state_treasury(), func(v: float) -> String: return str(int(roundf(v))))
	_stats_bar.queue_redraw()

func _draw_stats_bar() -> void:
	var r := Rect2(Vector2.ZERO, _stats_bar.size)
	var total := 0.0
	for pid in _ordered_party_ids():
		total += float(CardManager.last_seats.get(pid, 0))
	if total <= 0.0:
		_stats_bar.draw_style_box(UiSkin.flat(UiTheme.SLOT, 6), r)
		return
	# Yuvarlak uçlu çubuk: önce kırpma için kapsül, sonra dilimler.
	var x := 0.0
	var parts: Array = []
	for pid in _ordered_party_ids():
		var w := r.size.x * float(CardManager.last_seats.get(pid, 0)) / total
		if w > 0.0:
			parts.append([x, w, PartyManager.data_of(pid).get("bg_color", UiTheme.SLOT)])
			x += w
	for i in parts.size():
		var part: Array = parts[i]
		var box := StyleBoxFlat.new()
		box.bg_color = part[2]
		box.anti_aliasing = true
		var rad := int(r.size.y * 0.5)
		box.corner_radius_top_left = rad if i == 0 else 0
		box.corner_radius_bottom_left = rad if i == 0 else 0
		box.corner_radius_top_right = rad if i == parts.size() - 1 else 0
		box.corner_radius_bottom_right = rad if i == parts.size() - 1 else 0
		_stats_bar.draw_style_box(box, Rect2(float(part[0]), 0.0, float(part[1]) + (0.5 if i < parts.size() - 1 else 0.0), r.size.y))

func _build_action_buttons() -> void:
	# PARA LEVHASI: eskiden destenin yanında küçük bir simge+sayı ikilisiydi
	# ve gözden kaçıyordu. Artık sağ sütunun tamamı kadar geniş, kendi zemini
	# olan, hamle butonlarının hemen üstünde duran BÜYÜK bir gösterge.
	_funds_plate = PanelContainer.new()
	_funds_plate.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_funds_plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_funds_plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_funds_plate.offset_left = FUNDS_PLATE_LEFT
	_funds_plate.offset_right = -16.0
	_funds_plate.offset_top = FUNDS_PLATE_TOP
	_funds_plate.offset_bottom = FUNDS_PLATE_TOP + FUNDS_PLATE_HEIGHT
	_funds_plate.mouse_filter = Control.MOUSE_FILTER_STOP
	# Konsept A .kasa: beyaz pano (r26), büyük yeşil tutar, altında cüzdan + KASA.
	# Konsept D: kasa beyaz hap (cüzdan simgesi + tutar).
	# Konsept G: rıhtımın ortasında açık mavi hap (cüzdan 22 + tutar 26).
	var funds_style := UiSkin.flat(UiTheme.ROW, 99)
	funds_style.set_content_margin_all(0)
	funds_style.content_margin_left = 22
	funds_style.content_margin_right = 22
	_funds_plate.add_theme_stylebox_override("panel", funds_style)
	add_child(_funds_plate)
	var funds_column := VBoxContainer.new()
	funds_column.alignment = BoxContainer.ALIGNMENT_CENTER
	funds_column.add_theme_constant_override("separation", 2)
	funds_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_funds_plate.add_child(funds_column)
	_funds_box = HBoxContainer.new()
	_funds_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_funds_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	funds_column.add_child(_funds_box)
	_funds_label = Label.new()
	_funds_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_funds_label.add_theme_font_override("font", UiTheme.mono(true))
	_funds_label.add_theme_font_size_override("font_size", 26)
	_funds_box.add_theme_constant_override("separation", 10)
	_funds_box.add_child(UiIcons.rect("wallet", 22.0, UiTheme.MONEY))
	_funds_label.add_theme_color_override("font_color", UiTheme.MONEY)
	_funds_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_funds_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_funds_box.add_child(_funds_label)
	var caption_row := HBoxContainer.new()
	caption_row.alignment = BoxContainer.ALIGNMENT_CENTER
	caption_row.add_theme_constant_override("separation", 5)
	caption_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_row.add_child(UiIcons.rect("wallet", 15.0, UiTheme.TEXT_MUTED))
	var caption := Label.new()
	caption.text = L.t("KASA")
	caption.add_theme_font_override("font", UiTheme.body_black())
	caption.add_theme_font_size_override("font_size", 12)
	caption.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption_row.add_child(caption)
	funds_column.add_child(caption_row)
	caption_row.hide()
	_funds_plate.tooltip_text = L.t("KASA")
	_funds_plate.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_show_toast(_funds_rules))
	_funds_rules = L.t("PARTİ KASASI: bağış ve aidatlar her sıranda %s, son seçimdeki oy oranının beşte biri kadar milyon, teşkilatların yerel bağışları ve seçim sonrası hazine yardımı. Kasan yettikçe istediğin kadar hamle yap; para birikir.\nDEVLET HAZİNESİ ayrıdır: onu sadece hükümet, yatırım için kullanır.") % [
		GameRules.cost_text(GameRules.FUNDS_PER_ROUND)]
	# HAMLELER: 3 sütun x 2 satır IZGARA. Eskiden her buton tek tek mutlak
	# konuma oturtuluyordu; uzun bir yazı (TEŞKİLATLANMA) butonun asgari
	# genişliğini büyütünce komşusunun üstüne biniyordu. Izgara bunu yapısal
	# olarak önler.
	# HAMLELER (0.0.231): eski SAHA / MECLİS / PARTİ / SİYASET sekmeleri yok.
	# MECLİS tek giriş (gensoru, yasa); İTTİFAK ve
	# KONGRE yerinde. Teşkilat, miting ve yatırım haritadaki il panelinden,
	# afet yardımı tur başındaki sahneden yapılır.
	_parl_button = Button.new()
	_parl_button.focus_mode = Control.FOCUS_NONE
	_parl_button.custom_minimum_size = Vector2(0, ACTION_BUTTON_HEIGHT)
	_parl_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_parl_button.clip_text = true
	_parl_button.set_meta("action_color", ACTION_COLOR_LAW)
	_parl_button.set_meta("action_icon", "parl")
	_parl_button.add_theme_font_override("font", UiTheme.mono(true))
	_parl_button.add_theme_font_size_override("font_size", ACTION_FONT_SIZE)
	_parl_button.pressed.connect(_on_parliament_button_pressed)
	# 0.0.317: üst sıra yarı yarıya: solda BİR KART DAHA ÇEK (0.0.320 adı), sağda MECLİS.
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", ACTION_BUTTON_GAP)
	actions_vbox.add_child(top_row)
	_shop_button = _build_shop_button()
	top_row.add_child(_shop_button)
	top_row.add_child(_parl_button)
	_action_grid = GridContainer.new()
	_action_grid.columns = 2
	_action_grid.add_theme_constant_override("h_separation", ACTION_BUTTON_GAP)
	_action_grid.add_theme_constant_override("v_separation", ACTION_BUTTON_GAP)
	actions_vbox.add_child(_action_grid)
	_aid_button = _action_button(L.t("YARDIM"), "", ACTION_COLOR_AID, "aid")
	_aid_button.pressed.connect(_on_aid_button_pressed)
	# TURU BİTİR: sahnedeki düğme hamle ızgarasına taşınır, hamle düğmesi görünümünde.
	pass_button.get_parent().remove_child(pass_button)
	pass_button.custom_minimum_size = Vector2(ACTION_BUTTON_WIDTH, ACTION_BUTTON_HEIGHT)
	pass_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pass_button.clip_text = true
	pass_button.icon = null
	pass_button.set_meta("action_color", ACTION_COLOR_PASS)
	pass_button.set_meta("action_icon", "next")
	_pres_button = _action_button(L.t("BAŞKANLIK"), "", UiTheme.INK, "shield")
	_pres_button.pressed.connect(_on_pres_button_pressed)
	_pres_button.visible = false
	_action_grid.add_child(pass_button)
	_action_tab_of[pass_button] = 0
	# KONSEPT D "başparmak kümesi": hamleler sağ altta yuvarlak simge
	# düğmeleri (adları ipucunda), en sağda büyük Turu Bitir dairesi.
	# Konsept G: her düğmenin altında tek kelimelik ad (12 px).
	var cluster := HBoxContainer.new()
	cluster.name = "ActionCluster"
	cluster.alignment = BoxContainer.ALIGNMENT_END
	cluster.add_theme_constant_override("separation", 16)
	cluster.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions_vbox.add_child(cluster)
	var round_captions := {_pres_button: "Başkanlık", _aid_button: "Yardım", _parl_button: "Meclis", _shop_button: "Kart", pass_button: "Turu bitir"}
	for button in [_pres_button, _aid_button, _parl_button, _shop_button, pass_button]:
		button.get_parent().remove_child(button)
		var item := VBoxContainer.new()
		item.alignment = BoxContainer.ALIGNMENT_END
		item.add_theme_constant_override("separation", 6 if button == pass_button else 8)
		item.size_flags_vertical = Control.SIZE_SHRINK_END
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(button)
		var round_caption := Label.new()
		round_caption.text = L.t(String(round_captions[button]))
		round_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		round_caption.add_theme_font_override("font", UiTheme.body_black())
		round_caption.add_theme_font_size_override("font_size", 12)
		round_caption.add_theme_color_override("font_color", UiTheme.INK)
		round_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.add_child(round_caption)
		cluster.add_child(item)
		_make_round(button, ROUND_BIG if button == pass_button else ROUND_SMALL)
		button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pres_button.get_parent().visible = false
	top_row.hide()
	_action_grid.hide()

const ROUND_SMALL := 74.0
const ROUND_BIG := 124.0

## Hamle düğmesini daireye çevirir: yalnız simge (büyük), ad ipucunda.
func _make_round(button: Button, d: float) -> void:
	button.set_meta("round", d)
	button.custom_minimum_size = Vector2(d, d)
	button.size_flags_horizontal = Control.SIZE_SHRINK_END
	button.size_flags_vertical = Control.SIZE_SHRINK_END
	var box := button.get_node_or_null("ActionText")
	if box != null:
		button.remove_child(box)
		box.free()
	button.set_meta("action_text_key", [])
	button.set_meta("action_skin_key", [])
	UiSkin.skin_action_button(button, button.get_meta("action_color", UiTheme.PANEL_LIGHT), not button.disabled)
	_set_action_text(button, String(button.get_meta("action_title", "")), String(button.get_meta("action_cost", "")))

## Kongre bedeli oyuncunun yerine göre: genel başkan 10, üye 20.
## Hamle butonu: ızgaraya eklenir, sabit kutu boyutunda kalır ve yazı taşarsa
## kırpılır — böylece hiçbir buton komşusunu itemez.
func _action_button(title: String, cost_text: String, color: Color, icon_name: String = "") -> Button:
	var button := Button.new()
	button.set_meta("action_icon", icon_name)
	button.custom_minimum_size = Vector2(ACTION_BUTTON_WIDTH, ACTION_BUTTON_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.add_theme_constant_override("line_spacing", -1)
	_set_action_text(button, title, cost_text)
	button.set_meta("action_color", color)
	UiSkin.skin_action_button(button, color, true)
	_action_grid.add_child(button)
	_action_tab_of[button] = 0
	return button

## Sekme düğmesi (hamle ve yasa sekmeleri): harita katman düğmeleri gibi kare,
## seçili olan altın; lit false ise yazı sönük.
func _style_tab_button(button: Button, active: bool, lit: bool) -> void:
	var style_key := [active, lit]
	if button.get_meta("game_tab_key", []) == style_key:
		return
	button.set_meta("game_tab_key", style_key)
	UiSkin.skin_tab(button, active)
	button.add_theme_font_size_override("font_size", UiTheme.fs(19))
	button.custom_minimum_size.y = PLAYER_TAB_HEIGHT
	if not lit and not active:
		for key in ["font_color", "font_hover_color", "font_pressed_color"]:
			button.add_theme_color_override(key, UiTheme.TEXT_DIM)

## KONSEPT A HAMLE DÜĞMESİ: ortada simge + ad (tek satır, 20 px); alt satır
## yazısı yok (ipucuna gider). Sayısal bilgi sağ üstte beyaz rozet
## (_set_action_badge). Simge "action_icon" meta değerinden (UiIcons adı).
func _set_action_text(button: Button, title: String, cost_text: String) -> void:
	var text_key := [title, cost_text, button.size.x, _r(R_ACTIONS).size.x, TranslationServer.get_locale()]
	if button.get_meta("action_text_key", []) == text_key:
		_sync_action_text(button)
		return
	button.set_meta("action_text_key", text_key)
	button.set_meta("action_title", title)
	button.set_meta("action_cost", cost_text)
	var round_d := float(button.get_meta("round", 0.0))
	button.text = ""
	button.tooltip_text = cost_text if round_d <= 0.0 else (title if cost_text == "" else "%s
%s" % [title, cost_text])
	var box := button.get_node_or_null("ActionText") as BoxContainer
	var stack := bool(button.get_meta("action_stack", false))
	if box == null:
		# Oy düğmeleri (konsept A .vb): simge üstte, ad altta.
		box = VBoxContainer.new() if stack else HBoxContainer.new()
		box.name = "ActionText"
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 2 if stack else 10)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		box.offset_bottom = -UiSkin.BUTTON_DROP
		button.add_child(box)
		var icon_name := String(button.get_meta("action_icon", ""))
		var icon_px := 26.0 if stack else 24.0
		if round_d > 0.0:
			icon_px = round_d * 0.42
		var icon := UiIcons.rect(icon_name, icon_px, Color.WHITE, 2.8 if stack or round_d > 0.0 else 2.6) if icon_name != "" else TextureRect.new()
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon.name = "Icon"
		icon.visible = icon_name != ""
		box.add_child(icon)
		for key in ["Title", "Sub"]:
			var label := Label.new()
			label.name = key
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			label.add_theme_font_override("font", UiTheme.mono(true))
			box.add_child(label)
		var shift := func(y: float):
			if is_instance_valid(box):
				box.position.y = y
		button.button_down.connect(shift.bind(3.0))
		button.button_up.connect(shift.bind(0.0))
		button.mouse_exited.connect(shift.bind(0.0))
	var head := box.get_node("Title") as Label
	var sub := box.get_node("Sub") as Label
	head.text = title
	sub.text = cost_text
	sub.visible = false
	if round_d > 0.0:
		head.visible = false
		_sync_action_text(button)
		return
	var cell := (_r(R_ACTIONS).size.x - ACTION_BUTTON_GAP * (_action_grid.columns - 1 if _action_grid != null else 1)) / float(_action_grid.columns if _action_grid != null else 2)
	var width := maxf(button.size.x, cell) - 24.0 - (34.0 if (box.get_node("Icon") as Control).visible else 0.0)
	if stack:
		width = maxf(button.size.x, 60.0) - 10.0
	var font := UiTheme.mono(true)
	var size := 13 if stack else ACTION_FONT_SIZE
	while size > 8 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
		size -= 1
	head.add_theme_font_size_override("font_size", size)
	_sync_action_text(button)

## Düğmenin sağ üst köşesinde beyaz rozet (konsept A .act .bdg): sayı ve
## isteğe bağlı simge. text boşsa rozet gizlenir.
func _set_action_badge(button: Button, text: String, icon_name: String = "") -> void:
	var badge := button.get_node_or_null("Badge") as PanelContainer
	if badge == null:
		badge = PanelContainer.new()
		badge.name = "Badge"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box := UiSkin.flat(UiTheme.PANEL, 99)
		box.content_margin_left = 7
		box.content_margin_right = 7
		box.content_margin_top = 0
		box.content_margin_bottom = 0
		badge.add_theme_stylebox_override("panel", box)
		var row := HBoxContainer.new()
		row.name = "Row"
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 3)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(row)
		badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		badge.z_index = 1
		button.add_child(badge)
	badge.visible = text != ""
	if text == "":
		return
	var badge_key := "%s|%s" % [text, icon_name]
	if badge.get_meta("key", "") == badge_key:
		return
	badge.set_meta("key", badge_key)
	var row := badge.get_node("Row") as HBoxContainer
	for child in row.get_children():
		row.remove_child(child)
		child.queue_free()
	if icon_name != "":
		row.add_child(UiIcons.rect(icon_name, 15.0, UiTheme.INK, 2.6))
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTheme.body_black())
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", UiTheme.INK)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(label)
	badge.custom_minimum_size = Vector2(28, 28)
	badge.reset_size()
	badge.offset_right = 8.0
	badge.offset_left = 8.0 - badge.get_combined_minimum_size().x
	badge.offset_top = -8.0
	badge.offset_bottom = -8.0 + 28.0

## Düğmenin yazı rengi ve sert gölgesi alt etiketlere de geçer.
func _sync_action_text(button: Button) -> void:
	var box := button.get_node_or_null("ActionText")
	if box == null:
		return
	var ink := button.get_theme_color("font_disabled_color" if button.disabled else "font_color")
	# 0.0.385: renk değişmediyse tema geçersiz kılmaları yeniden yazılmaz (her
	# yazım yerleşim + yeniden çizim tetikliyordu; saniyede onlarca kez).
	var sync_key := "%s|%d" % [ink.to_html(), box.get_child_count()]
	if box.get_meta("ink_key", "") == sync_key:
		return
	box.set_meta("ink_key", sync_key)
	for label in box.get_children():
		if not label is Label:
			continue
		(label as Label).add_theme_color_override("font_color", ink)
		(label as Label).add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
		(label as Label).add_theme_constant_override("shadow_offset_y", 0)
		(label as Label).add_theme_constant_override("shadow_offset_x", 0)
	var icon := box.get_node_or_null("Icon") as TextureRect
	if icon != null:
		icon.self_modulate = ink

## Neden şu an bu hamle yapılamıyor? (Buton ipucu ve uyarı yazısı.)
func _action_block_reason(cost: float, is_law: bool = false) -> String:
	var me := multiplayer.get_unique_id()
	if CardManager.is_party_member(me):
		return L.t("Partinin genel başkanı değilsin: sadece miting yapabilirsin (partine ve güvenilirliğine yazar).")
	if is_law and CardManager.last_seats.is_empty():
		return L.t("İlk seçime kadar meclis yok: yasa yapılamaz.")
	if is_law and not CardManager.has_seats(me):
		return L.t("Mecliste vekilin yok: yasa teklif edemezsin.")
	if not CardManager.can_act():
		return L.t("Sıran değil.")
	if is_law and CardManager.has_proposed_law_this_round(me, "group"):
		return L.t("Bu dönem zaten bir seçmen grubu yasası sundun (vergi yasası ve anayasa ayrı haklardır).")
	if CardManager.funds_of(me) < cost:
		return L.t("Parti kasası yetmiyor (%s gerekir).") % GameRules.cost_text(cost)
	return L.t("Şu an yapılamaz.")

func _refresh_action_buttons() -> void:
	if _parl_button == null:
		return
	var me := multiplayer.get_unique_id()
	# "190 M": simge levhanın solunda (CoinIcon), yazıda tekrar etmez.
	# 0.0.386: kasa akarak değişir (UiMotion).
	UiMotion.count_label(_funds_label, CardManager.funds_of(me), GameRules.amount)
	_refresh_stats_chip()
	# disabled kullanılmıyor: pasif butona dokununca neden olmadığı uyarı olarak çıksın.
	if _aid_button != null:
		_set_action_available(_aid_button, CardManager.can_aid(me))
		_set_action_text(_aid_button, L.t("YARDIM"), L.t("afet var") if CardManager.has_disaster() else "")
	_refresh_parliament_button()
	_refresh_shop_button()

func _build_agenda_banner() -> void:
	_agenda_banner = PanelContainer.new()
	var style := UiSkin.button_box(UiTheme.GOLD.darkened(0.45))
	style.set_content_margin_all(UiTheme.PAD_S)
	UiSkin.apply_style(_agenda_banner, "panel", style)
	_agenda_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_agenda_label = Label.new()
	_agenda_label.add_theme_font_override("font", UiTheme.mono())
	_agenda_label.add_theme_font_size_override("font_size", UiTheme.FS_TINY)
	_agenda_label.add_theme_color_override("font_color", UiTheme.TEXT)
	_agenda_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_agenda_banner.add_child(_agenda_label)
	# Haritayı kapatmasın: sol panelde tarih/baraj levhasının hemen altında durur.
	var plate := get_node_or_null("%InfoPlate")
	if plate != null:
		plate.get_parent().add_child(_agenda_banner)
		plate.get_parent().move_child(_agenda_banner, plate.get_index() + 1)
	else:
		add_child(_agenda_banner)
	_refresh_agenda_banner()

func _refresh_agenda_banner() -> void:
	_refresh_band_crisis()
	if _agenda_banner == null:
		return
	var current := CardManager.agenda_type()
	# Gündem ve kriz artık üst bantta.
	_agenda_banner.visible = false
	if current == "":
		return
	var data := CardPresets.agenda_data(current)
	# Kısa tut: sol panelde olay loguna yer kalsın.
	_agenda_label.text = L.t("KRİZ: %s\n%s") % [data["title"], CardPresets.agenda_effect_text(current)]

func _build_law_designer() -> void:
	_law_designer = PanelContainer.new()
	var style := UiSkin.board()
	style.set_content_margin_all(UiTheme.PAD_M)
	UiSkin.apply_style(_law_designer, "panel", style)
	_law_designer.z_index = 108
	_law_designer.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	_law_designer.add_child(box)
	var header := HBoxContainer.new()
	box.add_child(header)
	var title := Label.new()
	title.text = L.t("YASA TEKLİFİ")
	title.add_theme_font_size_override("font_size", 14)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := Button.new()
	close.text = L.t("Kapat")
	UiSkin.skin_button(close)
	close.add_theme_font_size_override("font_size", 11)
	close.pressed.connect(_close_law_page)
	header.add_child(close)
	# Kazanç satırı: kabul edilirse puan, bedel.
	_law_points_label = Label.new()
	_law_points_label.add_theme_font_size_override("font_size", 11)
	_law_points_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_law_points_label.custom_minimum_size = Vector2(240, 0)
	_law_points_label.add_theme_color_override("font_color", UiTheme.GREEN)
	box.add_child(_law_points_label)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 0)
	box.add_child(tabs)
	for i in LAW_TAB_TITLES.size():
		var tab_button := Button.new()
		tab_button.focus_mode = Control.FOCUS_NONE
		tab_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab_button.custom_minimum_size = Vector2(0, 30)
		tab_button.add_theme_font_size_override("font_size", 12)
		tab_button.text = L.t(LAW_TAB_TITLES[i])
		tab_button.pressed.connect(_select_law_tab.bind(i))
		tabs.add_child(tab_button)
		_law_tab_buttons.append(tab_button)
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 4)
		box.add_child(page)
		_law_pages.append(page)
	var group_page: VBoxContainer = _law_pages[LawTab.GROUP]
	_law_tax_box = _law_pages[LawTab.TAX]
	_law_tax_box.add_theme_constant_override("separation", 6)
	_law_tax_box.custom_minimum_size = Vector2(404, 0)
	# 0.0.268: GRUP YASASI: açıklama, sekiz grup düğmesi; gruba basmak
	# yasayı sunar.
	group_page.add_theme_constant_override("separation", 10)
	_law_detail = VBoxContainer.new()
	_law_detail.add_theme_constant_override("separation", 10)
	group_page.add_child(_law_detail)
	_law_rows = GridContainer.new()
	group_page.add_child(_law_rows)
	_build_constitution_section(_law_pages[LawTab.CONSTITUTION])
	add_child(_law_designer)

## ANAYASA DEĞİŞİKLİĞİ paneli (yasa panelinin altında). Gündeme bağlı değil,
## ama meclisin 2/3'ü gerekir. Oyuncu barajı ve seçim aralığını seçip paket
## halinde sunar.
func _build_constitution_section(box: VBoxContainer) -> void:
	box.add_child(UiTheme.section_label(L.t("Anayasa değişikliği")))
	_constitution_threshold = MultiplayerManager.election_threshold
	_constitution_interval = MultiplayerManager.election_interval
	# Altı ayar iki sütunlu ızgarada: panel ekrandan taşmasın.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)

	var threshold_row := HBoxContainer.new()
	threshold_row.add_theme_constant_override("separation", 6)
	var threshold_row_title := UiTheme.body_label(L.t("Baraj"), UiTheme.FS_TINY, UiTheme.TEXT_MUTED)
	threshold_row_title.custom_minimum_size.x = 58
	threshold_row.add_child(threshold_row_title)
	_constitution_threshold_label = UiTheme.mono_label("", UiTheme.FS_SMALL)
	_constitution_threshold_label.custom_minimum_size.x = 48
	_constitution_threshold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	threshold_row.add_child(_stepper_button("−", func(): _change_constitution(-0.5, 0)))
	threshold_row.add_child(_constitution_threshold_label)
	threshold_row.add_child(_stepper_button("+", func(): _change_constitution(0.5, 0)))
	grid.add_child(threshold_row)

	var interval_row := HBoxContainer.new()
	interval_row.add_theme_constant_override("separation", 6)
	var interval_row_title := UiTheme.body_label(L.t("Seçim"), UiTheme.FS_TINY, UiTheme.TEXT_MUTED)
	interval_row_title.custom_minimum_size.x = 58
	interval_row.add_child(interval_row_title)
	_constitution_interval_label = UiTheme.mono_label("", UiTheme.FS_SMALL)
	_constitution_interval_label.custom_minimum_size.x = 48
	_constitution_interval_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	interval_row.add_child(_stepper_button("−", func(): _change_constitution(0.0, -GameRules.ELECTION_INTERVAL_STEP)))
	interval_row.add_child(_constitution_interval_label)
	interval_row.add_child(_stepper_button("+", func(): _change_constitution(0.0, GameRules.ELECTION_INTERVAL_STEP)))
	grid.add_child(interval_row)

	# Sayım yöntemi: D'Hondt / Kazanan hepsini alır.
	_constitution_method = MultiplayerManager.seat_method
	var method_row := HBoxContainer.new()
	method_row.add_theme_constant_override("separation", 6)
	var method_title := UiTheme.body_label(L.t("Sayım"), UiTheme.FS_TINY, UiTheme.TEXT_MUTED)
	method_title.custom_minimum_size.x = 58
	method_row.add_child(method_title)
	_constitution_method_label = UiTheme.mono_label("", UiTheme.FS_TINY)
	_constitution_method_label.custom_minimum_size.x = 150
	_constitution_method_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	method_row.add_child(_stepper_button("−", func(): _change_constitution_method(-1)))
	method_row.add_child(_constitution_method_label)
	method_row.add_child(_stepper_button("+", func(): _change_constitution_method(1)))
	box.add_child(method_row)

	# Meclisin büyüklüğü: il vekilleri (0 olabilir) ve ulusal liste (en çok 600).
	_constitution_province_seats = int(MultiplayerManager.world_settings["province_seats"])
	_constitution_national_seats = int(MultiplayerManager.world_settings["national_seats"])
	var seat_grid := GridContainer.new()
	seat_grid.columns = 2
	seat_grid.add_theme_constant_override("h_separation", 14)
	seat_grid.add_theme_constant_override("v_separation", 4)
	box.add_child(seat_grid)
	for key in ["province_seats", "national_seats"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var title := UiTheme.body_label(L.t("İl vekili") if key == "province_seats" else L.t("Ulusal"), UiTheme.FS_TINY, UiTheme.TEXT_MUTED)
		title.custom_minimum_size.x = 58
		row.add_child(title)
		var value_label := UiTheme.mono_label("", UiTheme.FS_SMALL)
		value_label.custom_minimum_size.x = 48
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(_stepper_button("−", func(): _change_constitution_seats(key, -1)))
		row.add_child(value_label)
		row.add_child(_stepper_button("+", func(): _change_constitution_seats(key, 1)))
		seat_grid.add_child(row)
		if key == "province_seats":
			_constitution_province_label = value_label
		else:
			_constitution_national_label = value_label

	_constitution_button = Button.new()
	_constitution_button.text = L.t("ANAYASAYI DEĞİŞTİR")
	_constitution_button.add_theme_font_size_override("font_size", UiTheme.FS_TINY)
	UiSkin.skin_color_button(_constitution_button, UiTheme.GOLD.darkened(0.25))
	_constitution_button.pressed.connect(_on_constitution_pressed)
	box.add_child(_constitution_button)

	_constitution_info = Label.new()
	_constitution_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_constitution_info.custom_minimum_size = Vector2(240, 0)
	_constitution_info.add_theme_font_size_override("font_size", 10)
	_constitution_info.add_theme_color_override("font_color", UiTheme.TEXT_MUTED)
	box.add_child(_constitution_info)

## Vekil sayısı seçenekler arasında bir adım; meclis boş kalamaz.
func _change_constitution_seats(key: String, step: int) -> void:
	var options: Array = MultiplayerManager.WORLD_OPTIONS[key]
	var current := _constitution_province_seats if key == "province_seats" else _constitution_national_seats
	var value := int(options[clampi(options.find(current) + step, 0, options.size() - 1)])
	var province := value if key == "province_seats" else _constitution_province_seats
	var national := value if key == "national_seats" else _constitution_national_seats
	if province + national <= 0:
		return
	_constitution_province_seats = province
	_constitution_national_seats = national
	_refresh_constitution_section()

func _change_constitution_method(step: int) -> void:
	var methods: Array = ElectionModel.SEAT_METHODS
	var i := methods.find(_constitution_method)
	_constitution_method = methods[clampi(i + step, 0, methods.size() - 1)]
	_refresh_constitution_section()

func _stepper_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(28, 24)
	button.add_theme_font_size_override("font_size", UiTheme.FS_SMALL)
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	return button

func _change_constitution(threshold_delta: float, interval_delta: float) -> void:
	_constitution_threshold = clampf(_constitution_threshold + threshold_delta, 0.0, 10.0)
	_constitution_interval = GameRules.snap_interval(_constitution_interval + interval_delta)
	_refresh_constitution_section()

func _refresh_constitution_section() -> void:
	if _constitution_threshold_label == null:
		return
	_constitution_threshold_label.text = L.t("%%%s") % String.num(_constitution_threshold, 1)
	_constitution_interval_label.text = L.t("%s yıl") % GameRules.years_text(_constitution_interval)
	_constitution_method_label.text = ElectionModel.method_title(_constitution_method)
	_constitution_province_label.text = str(_constitution_province_seats)
	_constitution_national_label.text = str(_constitution_national_seats)
	var me := multiplayer.get_unique_id()
	var can := CardManager.can_propose_constitution(me)
	_constitution_button.disabled = not can
	var needed := GovernmentManager.constitution_threshold_seats()
	var changed: bool = not is_equal_approx(_constitution_threshold, MultiplayerManager.election_threshold) 		or not is_equal_approx(_constitution_interval, MultiplayerManager.election_interval) \
		or _constitution_method != MultiplayerManager.seat_method \
		or _constitution_province_seats != int(MultiplayerManager.world_settings["province_seats"]) \
		or _constitution_national_seats != int(MultiplayerManager.world_settings["national_seats"])
	if not changed:
		_constitution_info.text = L.t("Şu anki kuralları değiştirmiyor. Bir ayarı değiştir.")
		_constitution_button.disabled = true
	elif can:
		_constitution_info.text = L.t("Meclisin 2/3'ü (%d vekil) EVET derse yürürlüğe girer, yoksa reddedilir.") % needed
	else:
		_constitution_info.text = _action_block_reason(0, true)

## Yasa panelinin değişen kısımları: puan, gündem, seçmen grupları, seçili grubun etkisi
## ve gündem çarpanı rozetleri. Panel her açılışta tazelenir.
func _refresh_law_designer() -> void:
	_refresh_law_tabs()
	_refresh_constitution_section()
	if _law_tab == LawTab.TAX:
		EconomyPanel.fill_policy(_law_tax_box, multiplayer.get_unique_id(), _law_tax_selected,
			_on_law_tax_selected, _propose_tax, _close_law_page, false)
	_law_points_label.hide()
	var me := multiplayer.get_unique_id()
	var grid := ParliamentFlow.group_grid(_propose_law_clicked_group,
		func(group: String) -> bool: return CardManager.can_propose_law(me, CardPresets.law_type(group)))
	# Eski ızgara silinip yerine yenisi konur (replace_by eski düğmeleri yeniye
	# taşıyordu: sekmeler arasında gidip gelince gruplar çoğalıyordu).
	var parent := _law_rows.get_parent()
	var index := _law_rows.get_index()
	parent.remove_child(_law_rows)
	_law_rows.queue_free()
	parent.add_child(grid)
	parent.move_child(grid, index)
	_law_rows = grid
	_refresh_law_detail()

func _select_law_tab(tab: int) -> void:
	_law_tab = tab
	_law_tax_selected = -1
	_refresh_law_designer()
	_place_law_designer()

func _on_law_tax_selected(level: int) -> void:
	_law_tax_selected = level
	_refresh_law_designer()
	_place_law_designer()

## Sekme düğmeleri hamle sekmeleriyle aynı stilde; yalnız seçili sayfa görünür.
func _refresh_law_tabs() -> void:
	for i in _law_tab_buttons.size():
		(_law_pages[i] as Control).visible = i == _law_tab
		_style_tab_button(_law_tab_buttons[i], i == _law_tab, true)

## "+3,9" / "−2,5" gibi işaretli kısa sayı.
static func _signed(value: float) -> String:
	return ("+" if value >= 0.0 else "−") + String.num(snappedf(absf(value), 0.1), 1).replace(".", ",")

## Grup yasası açıklaması (kısa): ne olur, bedeli,
## kriz varsa krizin grubu.
func _refresh_law_detail() -> void:
	if _law_detail == null:
		return
	for child in _law_detail.get_children():
		child.queue_free()
	var me := multiplayer.get_unique_id()
	_law_detail.add_child(ParliamentFlow.explain_label(L.t("Bir seçmen grubu için yasa getir: kabul edilirse o grup sana ısınır, karşıt grup aynı ölçüde soğur. Meclis çoğunluğu gerekir.")))
	var cost := L.t("Bedelsiz") if GameRules.LAW_FUNDS_COST <= 0.0 else L.t("Bedel %s") % GameRules.cost_text(GameRules.LAW_FUNDS_COST)
	_law_detail.add_child(ParliamentFlow.explain_label(L.t("%s · kabul edilirse +%d puan") % [
		cost, CardManager.law_pass_score(CardManager.is_government_party(me))], UiTheme.TEXT_MUTED))
	var crisis := CardManager.crisis_group()
	if crisis != "":
		_law_detail.add_child(ParliamentFlow.explain_label(L.t("Siyasi kriz: %s. Bu grup için yasa çok daha etkili.") % VoterGroups.title(crisis), UiTheme.HEAD))

func _propose_law_clicked_group(group: String) -> void:
	_propose_law_clicked(CardPresets.law_type(group))

## Eksen ucuna TIKLAMAK yasayı doğrudan meclise sunar (sürükleme yok).
func _propose_law_clicked(law_type: String) -> void:
	if not CardManager.can_propose_law(multiplayer.get_unique_id(), law_type):
		_show_toast(_action_block_reason(CardManager.law_funds_cost(multiplayer.get_unique_id(), law_type), true))
		return
	_close_law_page()
	CardManager.propose_law(law_type)

# --- Ekonomi ve vergi ---------------------------------------------------------

func _refresh_economy() -> void:
	if _economy_panel != null:
		_economy_panel.refresh()
	_refresh_approval()

## Onay ibresi: hükümet varken Hükümet sekmesinde (oylamada meclis büyür, yer açar).
## KABİNE TOPLANTISI (0.0.360): toplantı açılınca ekran kurulur; ekran
## durumu kendisi izler ve toplantı bitince kapanır.
func _on_cabinet_changed() -> void:
	if not is_inside_tree():
		return
	if _cabinet_view != null and is_instance_valid(_cabinet_view) and not _cabinet_view.is_queued_for_deletion():
		_cabinet_view.sync()
		return
	if CardManager.cabinet_stage() == "":
		return
	_cabinet_view = CabinetMeeting.new()
	add_child(_cabinet_view)

func _refresh_approval() -> void:
	if _approval_gauge == null:
		return
	var selected_open := _left_dock != null and _left_dock.visible
	_approval_gauge.visible = CardManager.has_approval() and not selected_open and _side_tab == 0 		and GovernmentManager.phase != GovernmentManager.Phase.VOTING
	if CardManager.has_approval():
		_approval_gauge.set_value(CardManager.approval_value(), CardManager.approval_delta())

## Para hareketi / vergi değişikliği: ekonomi kutusu animasyonu oynatır.
## 0.0.316: vergi yalnız yasa menüsünün VERGİ sekmesinden değişir.
func _on_economy_event(data: Dictionary) -> void:
	if _economy_panel != null:
		_economy_panel.play_event(data)
	if String(data.get("kind", "")) == "tax":
		_refresh_economy()

## Yatırım önizlemesi (onaydan önce): bedel ve kaynağı, hazinenin önce/sonra
## bakiyesi, etkinin zamanlaması.
func _invest_preview(pname: String) -> String:
	var before := CardManager.state_treasury()
	return L.t("%s yatırımı · devlet hazinesi %s » %s") % [
		pname, Economy.money_full(before), Economy.money_full(before - Economy.INVEST_COST)]

static func _one_decimal(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return String.num(value, 1).replace(".", ",")

func _propose_tax(law_type: String) -> void:
	var me := multiplayer.get_unique_id()
	if not CardManager.can_propose_law(me, law_type):
		_show_toast(CardManager.tax_law_block_reason(me, CardPresets.tax_law_level(law_type)))
		return
	_close_law_page()
	CardManager.propose_law(law_type)

# --- Afet yardım paneli --------------------------------------------------------

func _build_funding_ui() -> void:
	_aid_panel = AidPanel.new()
	_aid_panel.hide()
	_aid_panel.confirmed.connect(_on_aid_confirmed)
	_aid_panel.cancelled.connect(func(): _aid_panel.hide())
	add_child(_aid_panel)

## 0.0.238: miting parti kasasından, yatırım devlet hazinesinden (paylaşım yok).
func _on_funding_confirmed() -> void:
	var me := multiplayer.get_unique_id()
	var province_id := _selected_province
	var investing := _pending_invest
	var focus := _miting_focus.duplicate()
	_cancel_targeting()
	if province_id == "":
		return
	if investing:
		if CardManager.can_invest(me, province_id, 1.0):
			CardManager.invest(province_id, 1.0)
		else:
			_show_toast(CardManager.funding_block_reason(me, "invest", 1.0) if CardManager.is_government_party(me) else _invest_block_reason())
	else:
		if not CardManager.miting_focus_complete(me, province_id, focus):
			_show_toast(L.t("Mitingi düzenlemek için %d seçmen grubu seç.") % CardManager.miting_focus_slots(me, province_id))
		elif CardManager.can_miting(me, province_id, 0.0):
			CardManager.miting(province_id, 0.0, focus)
		else:
			_show_toast(CardManager.funding_block_reason(me, "miting", 0.0))

func _place_party_picker() -> void:
	if _party_picker == null or not is_instance_valid(_party_picker):
		return
	_party_picker.reset_size()
	var map := _r(R_MAP)
	_party_picker.position = Vector2(map.position.x + (map.size.x - _party_picker.size.x) * 0.5,
		maxf(map.position.y + 40.0, map.end.y - _party_picker.size.y - 8.0))

func _circle_texture(color: Color) -> Texture2D:
	var key := color.to_html()
	if _circle_textures.has(key):
		return _circle_textures[key]
	var size := 64
	var radius := size * 0.5
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for y in size:
		for x in size:
			var d := Vector2(x + 0.5 - radius, y + 0.5 - radius).length()
			if d <= radius - 1.0:
				image.set_pixel(x, y, color if d < radius - 4.0 else Color(1, 1, 1, 0.8))
	var texture := ImageTexture.create_from_image(image)
	_circle_textures[key] = texture
	return texture

## Yasa alanını doğrudan açar (önizleme betikleri): meclis penceresinin yasa sayfası.
func _on_law_button_pressed() -> void:
	_deselect_hand_card()
	_law_tax_selected = -1
	_parliament_flow.open_law_page(_law_tab)

## 0.0.246: yasa alanı meclis penceresinin içinde; pencere yeniden ortalanır.
func _place_law_designer() -> void:
	if _parliament_flow != null:
		_parliament_flow.relayout()

## 0.0.366: yasa sayfaları meclis penceresinin kendi bileşeninde (LawPages,
## konsept B). Eski yasa alanı yalnız gizli durur (önizleme betikleri için).
func _embed_law_designer() -> void:
	_law_designer.hide()

## Yasa sayfası kapanır (teklif sunuldu ya da vazgeçildi): meclis sekmelerine dönülür.
func _close_law_page() -> void:
	if _parliament_flow != null:
		_parliament_flow.leave_law_page()

# --- AFET (0.0.181) --------------------------------------------------------------

## Haritadaki afet işareti ve açık yardım paneli güncel durumla eşlenir.
func _refresh_disaster() -> void:
	var active := CardManager.active_disaster()
	_refresh_band_crisis()
	if map_holder != null and map_holder.has_method("set_disaster"):
		map_holder.set_disaster(active.get("provinces", []), String(active.get("kind", "")))
	if _aid_panel != null and _aid_panel.visible:
		if active.is_empty() or not CardManager.can_choose_main_action(multiplayer.get_unique_id()):
			_aid_panel.hide()

func _place_aid_panel() -> void:
	if not _aid_panel.visible:
		return
	_aid_panel.reset_size()
	var map := _r(R_MAP)
	var panel_size := _aid_panel.size
	_aid_panel.position = Vector2(map.position.x + (map.size.x - panel_size.x) * 0.5,
		maxf(map.position.y + 40.0, map.end.y - panel_size.y - 8.0))

## YARDIM hamlesi: afet sürerken yardım paneli haritanın üstünde açılır.
func _on_aid_button_pressed() -> void:
	var me := multiplayer.get_unique_id()
	if _aid_panel.visible:
		_aid_panel.hide()
		return
	if not CardManager.has_disaster():
		_show_toast(L.t("Şu an yardım bekleyen bir afet yok. Afet çıkınca buradan yardım götürebilirsin."))
		return
	var reason := CardManager.aid_block_reason(me)
	if reason != "":
		_show_toast(reason)
		return
	_aid_panel.open(me)
	_aid_panel.show()
	_place_aid_panel()
	_place_aid_panel.call_deferred()

func _on_aid_confirmed(party_m: float, state_m: float) -> void:
	var me := multiplayer.get_unique_id()
	var reason := CardManager.aid_block_reason(me, party_m, state_m)
	_aid_panel.hide()
	if reason != "":
		_show_toast(reason)
		return
	CardManager.aid(party_m, state_m)

## Afetin gazetesi (tur başında; seçim gecesinden dönünce de bir kez).
func _headline_for_disaster(info: Dictionary) -> void:
	if not is_inside_tree() or info.is_empty() or _event_fx == null:
		return
	var kind := String(info.get("kind", ""))
	var provinces: Array = info.get("provinces", [])
	var names: Array = []
	for province_id in provinces:
		names.append(ElectionNightSim.province_name(String(province_id)))
	_event_fx.present("ds|%d" % int(info.get("id", 0)), {
		"headline": Disaster.headline(kind, provinces.size()),
		"subtitle": L.t("%s: %s. Partiler bu tur bölgeye yardım götürebilir.") % [Disaster.title(kind), ", ".join(PackedStringArray(names))],
		"art": Disaster.art(kind), "accent": Disaster.color(kind), "style": "scandal",
		"status": L.t("AFET BÖLGESİ"), "sound": "paper_slap"})

func _invest_block_reason() -> String:
	if CardManager.can_act() and not CardManager.is_government_party(multiplayer.get_unique_id()):
		return L.t("Yatırımı sadece hükümet partileri yapabilir.")
	if CardManager.can_act() and not CardManager.can_invest(multiplayer.get_unique_id()):
		return L.t("Yatırım ödenemiyor: hazinede %s, kasanda %s; ikisi birlikte %s etmeli.") % [
			Economy.money_full(CardManager.state_treasury()), GameRules.cost_text(CardManager.funds_of(multiplayer.get_unique_id())),
			Economy.money_full(Economy.INVEST_COST)]
	return _action_block_reason(0)

## Erken seçim hamlesi: ilk dokunuş onay ister, ikincisi önergeyi meclise getirir.
## Kongre hamlesi: ilk dokunuş açıklama ve onay, ikincisi kongreyi başlatır.
# --- Harita katmanları ---------------------------------------------------------

func _ensure_map_clip() -> void:
	if _map_clip != null:
		return
	_map_clip = Control.new()
	_map_clip.name = L.t("MapClip")
	_map_clip.clip_contents = true
	_map_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_map_clip)
	move_child(_map_clip, map_holder.get_index())
	map_holder.reparent(_map_clip, false)
	_build_layer_bar()
	_ensure_map_fx()  # hamle animasyonlarının shader'ı şimdiden derlensin

# --- HARİTA GÖRÜNÜMÜ (0.0.352) -------------------------------------------------------
## Eski dört ayrı harita (Vekil / Teşkilat / Güç / Seçmen) yerine tek harita ve
## yanında görünüm paneli: RENK (il dolgusu) ve İŞARET (vekil noktaları ya da
## teşkilat şekilleri) birbirinden bağımsız seçilir. Seçim oyun ekranı yeniden
## kurulsa da (seçim gecesi dönüşü) korunur.
const MAP_COLORS := ["parti", "guc", "teskilat", "emek", "kusak", "inanc", "yonetim"]
const MAP_COLOR_TITLES := {"parti": "Parti", "guc": "Güç", "teskilat": "Teşkilat"}
const MAP_MARKS := ["vekil", "teskilat"]
## Spektrum renkleri: çiftin ilk grubu kırmızı, ikincisi mavi tonlar. %50'nin
## bir puan üstü en açık ton, SPECTRUM_FULL puan fark ve üstü en koyu ton.
## 0.0.356: spektrum uçları grupların KENDİ renkleri (eskiden kırmızı / mavi).
const SPECTRUM_EVEN := Color("EEE7DA")
const SPECTRUM_FULL := 25.0
static var saved_map_color := "parti"
static var saved_map_marks := "vekil"
var _map_color := "parti"
var _map_marks := "vekil"
var _view_box: Control
var _view_color_buttons: Dictionary = {}
var _view_mark_buttons: Dictionary = {}
var _view_legend: HBoxContainer
var _org_markers: Node2D

## 0.0.357 (konsept A, "klasör sekmeleri"): renk seçenekleri haritanın üstüne
## yapışık sekmeler; seçili sekme deniz rengindedir ve haritanın çerçevesine
## karışır. İşaretler haritanın sağ üstünde yüzen haplar, renk anahtarı sol
## altta kâğıt etiket. Sekmeler meclis oylamasında da yerinde kalır.
const MAP_TAB_HEIGHT := 46.0
const MAP_TAB_OVERLAP := 3.0
var _map_overlay: Control
var _map_pills: HBoxContainer
var _map_legend_card: PanelContainer

func _view_bar_height() -> float:
	return UiTheme.d(MAP_TAB_HEIGHT)

func _build_layer_bar() -> void:
	_map_color = saved_map_color if MAP_COLORS.has(saved_map_color) else "parti"
	_map_marks = saved_map_marks
	var row := HBoxContainer.new()
	row.name = "MapTabs"
	row.z_index = 6
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	_view_box = row
	for key in MAP_COLORS:
		var button := _view_button(_map_color_title(String(key)))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if VoterGroups.PAIRS.has(key):
			var groups: Array = VoterGroups.PAIRS[key]
			button.tooltip_text = "%s / %s" % [VoterGroups.title(String(groups[0])), VoterGroups.title(String(groups[1]))]
			button.icon = _split_swatch(_spectrum_end(String(groups[0]), true), _spectrum_end(String(groups[1]), true))
			button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.add_theme_constant_override("icon_max_width", 15)
		else:
			# Konsept A: Parti bayrak, Güç şimşek, Teşkilat bina simgesi.
			button.icon = UiIcons.texture({"parti": "flag", "guc": "bolt", "teskilat": "org"}[key], 30)
			button.expand_icon = false
			button.add_theme_constant_override("icon_max_width", 15)
			button.add_theme_constant_override("h_separation", 5)
		button.pressed.connect(_set_map_color.bind(String(key)))
		_center_icon_text(button)
		row.add_child(button)
		_view_color_buttons[key] = button
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(UiTheme.d(8), 0)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	_build_target_button()
	_target_button.custom_minimum_size = Vector2(0, UiTheme.d(MAP_TAB_HEIGHT - 6.0))
	_target_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_target_button.z_index = 0
	_target_button.reparent(row, false)
	# Haritanın üstünde yüzen katman: işaret hapları (sağ üst) ve renk anahtarı (sol alt).
	_map_overlay = Control.new()
	_map_overlay.name = "MapOverlay"
	_map_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_overlay.z_index = 6
	add_child(_map_overlay)
	_map_pills = HBoxContainer.new()
	_map_pills.add_theme_constant_override("separation", int(UiTheme.d(6)))
	_map_pills.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_map_pills.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_map_pills.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_overlay.add_child(_map_pills)
	for key in MAP_MARKS:
		var pill := Button.new()
		pill.text = L.t("Vekil") if key == "vekil" else L.t("Teşkilat")
		pill.focus_mode = Control.FOCUS_NONE
		pill.custom_minimum_size = Vector2(0, 26)
		pill.icon = UiIcons.texture("dots" if key == "vekil" else "tri", 30)
		pill.add_theme_constant_override("icon_max_width", 14)
		pill.add_theme_constant_override("h_separation", 5)
		pill.add_theme_font_override("font", UiTheme.mono(true))
		pill.add_theme_font_size_override("font_size", 12)
		pill.pressed.connect(_toggle_map_marks.bind(String(key)))
		_map_pills.add_child(pill)
		_view_mark_buttons[key] = pill
	_map_legend_card = PanelContainer.new()
	_map_legend_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Konsept A .legend: beyaz hap.
	var paper := UiSkin.flat(UiTheme.PANEL, 99)
	paper.content_margin_left = 10
	paper.content_margin_right = 10
	paper.content_margin_top = 4
	paper.content_margin_bottom = 4
	_map_legend_card.add_theme_stylebox_override("panel", paper)
	_map_overlay.add_child(_map_legend_card)
	_view_legend = HBoxContainer.new()
	_view_legend.add_theme_constant_override("separation", 6)
	_view_legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_legend_card.add_child(_view_legend)
	_refresh_layer_bar()

static func _map_color_title(key: String) -> String:
	if MAP_COLOR_TITLES.has(key):
		return L.t(String(MAP_COLOR_TITLES[key]))
	return L.t(String(TARGET_PAIR_TITLES.get(key, key))).capitalize()

## Spektrum sekmesindeki küçük iki renkli şerit (grupların renkleri).
func _split_swatch(left: Color, right: Color) -> Texture2D:
	# Konsept A .sw: iki küçük yuvarlak köşeli blok (7x9, arada 1 px).
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='15' height='9'><rect width='7' height='9' rx='2' fill='#%s'/><rect x='8' width='7' height='9' rx='2' fill='#%s'/></svg>" % [left.to_html(false), right.to_html(false)]
	return SvgRaster.crisp("swatch:%s%s" % [left.to_html(false), right.to_html(false)], svg, 15.0, 15.0, 15.0)

## İşaret hapının simgesi: vekil noktası ya da teşkilat üçgeni.
func _mark_icon(key: String) -> Texture2D:
	var side := int(round(UiTheme.d(18)))
	var svg := ""
	if key == "vekil":
		svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 18 18"><circle cx="5" cy="5" r="3.4" fill="#ffffff" stroke="#1c1e21" stroke-width="1.6"/><circle cx="13" cy="5" r="3.4" fill="#ffffff" stroke="#1c1e21" stroke-width="1.6"/><circle cx="5" cy="13" r="3.4" fill="#ffffff" stroke="#1c1e21" stroke-width="1.6"/><circle cx="13" cy="13" r="3.4" fill="#ffffff" stroke="#1c1e21" stroke-width="1.6"/></svg>'
	else:
		svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 18 18"><path d="M9 2 L16.5 15.5 L1.5 15.5 Z" fill="#ffffff" stroke="#1c1e21" stroke-width="1.8" stroke-linejoin="round"/></svg>'
	return SvgRaster.crisp("mark:%s@%d" % [key, side], svg, 18.0, side, side)

## Simge + yazı düğmenin ORTASINDA yan yana (Godot düğmesi simgeyi kenara
## yaslar). Renkleri _tint_icon_text verir.
static func _center_icon_text(button: Button) -> void:
	var tex := button.icon
	var text := button.text
	button.icon = null
	button.text = ""
	button.tooltip_text = button.tooltip_text if button.tooltip_text != "" else text
	var box := HBoxContainer.new()
	box.name = "IconText"
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 5)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.clip_contents = true
	button.add_child(box)
	if tex != null:
		var icon := TextureRect.new()
		icon.name = "Icon"
		icon.texture = tex
		var w := float(button.get_theme_constant("icon_max_width")) if button.has_theme_constant_override("icon_max_width") else float(tex.get_width())
		icon.custom_minimum_size = Vector2(w, w * float(tex.get_height()) / maxf(1.0, float(tex.get_width())))
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon)
	var label := Label.new()
	label.name = "Text"
	label.text = text
	label.add_theme_font_override("font", button.get_theme_font("font"))
	label.add_theme_font_size_override("font_size", button.get_theme_font_size("font_size"))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(label)

static func _tint_icon_text(button: Button, color: Color, tint_icon: bool) -> void:
	var box := button.get_node_or_null("IconText")
	if box == null:
		return
	(box.get_node("Text") as Label).add_theme_color_override("font_color", color)
	var icon := box.get_node_or_null("Icon") as TextureRect
	if icon != null and tint_icon:
		icon.self_modulate = color

func _view_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	button.custom_minimum_size = Vector2(0, UiTheme.d(MAP_TAB_HEIGHT))
	button.add_theme_font_override("font", UiTheme.mono(true))
	button.add_theme_font_size_override("font_size", 12)
	return button

## Klasör sekmesi: üst köşeleri yuvarlak; seçili olan deniz renginde, deniz
## yeşili çerçeveli ve alttan haritanın çerçevesine taşar (birleşik görünür).
const MAP_PILL_H := 40.0
var _view_pill_bg: Panel

func _folder_tab_style(active: bool, state: String) -> StyleBoxFlat:
	# Konsept A .lt: üst köşeleri 14 px; seçili deniz mavisi (haritaya karışır),
	# diğerleri açık mavi-gri. Kenar / gölge yok.
	# Konsept D .lt: hap biçimli; seçili lacivert, diğerleri saydam.
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(99)
	style.content_margin_left = 2
	style.content_margin_right = 2
	style.anti_aliasing = true
	if active:
		style.bg_color = UiTheme.INK
	else:
		style.bg_color = UiTheme.ROW if state == "hover" else Color(UiTheme.PANEL, 0.0)
	return style

## İşaret hapı: krem, seçiliyken koyu.
static func _pill_style(active: bool, state: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	# Konsept A .mtog: beyaz hap, seçili lacivert.
	style.set_corner_radius_all(99)
	style.bg_color = UiTheme.INK if active else (UiTheme.ROW if state == "hover" else UiTheme.PANEL)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.anti_aliasing = true
	return style

func _set_map_color(key: String) -> void:
	if key == _map_color:
		return
	_map_color = key
	saved_map_color = key
	_apply_map_layer_colors()
	_refresh_layer_bar()
	_fade_map()

## İşaret hapları birbirini dışlar; seçili olana tekrar basmak kapatır.
func _toggle_map_marks(key: String) -> void:
	_map_marks = "" if _map_marks == key else key
	saved_map_marks = _map_marks
	_apply_map_marks()
	_refresh_layer_bar()

func _fade_map() -> void:
	if map_holder == null or DisplayServer.get_name() == "headless":
		return
	if _map_layer_tween != null:
		_map_layer_tween.kill()
	map_holder.modulate.a = 0.72
	_map_layer_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_map_layer_tween.tween_property(map_holder, "modulate:a", 1.0, MAP_LAYER_FADE_DURATION)

## Sekmeler haritanın üst kenarına oturur (bkz. _map_area); haplar ve anahtar
## haritanın sea zemininin üstünde (bkz. _place_map_overlay).
func _place_layer_bar() -> void:
	if _view_box == null:
		return
	# Konsept D: sekmeler haritanın üstünde ortalı, beyaz bir hapın içinde.
	var pill := _r(Rect2(R_MAP.position.x, R_MAP.position.y, R_MAP.size.x, MAP_PILL_H))
	if _view_pill_bg == null:
		_view_pill_bg = Panel.new()
		_view_pill_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg := UiSkin.flat(UiTheme.PANEL, 99)
		_view_pill_bg.add_theme_stylebox_override("panel", bg)
		_view_pill_bg.z_index = _view_box.z_index
		add_child(_view_pill_bg)
		move_child(_view_pill_bg, _view_box.get_index())
	_set_rect(_view_pill_bg, pill)
	_view_pill_bg.visible = _view_box.visible
	_view_box.position = pill.position + Vector2(4, 4)
	_view_box.size = pill.size - Vector2(8, 8)
	_place_target_panel()

func _place_map_overlay(map_rect: Rect2) -> void:
	if _map_overlay == null:
		return
	_set_rect(_map_overlay, map_rect)
	var pad := UiTheme.d(10)
	_map_pills.reset_size()
	_map_pills.position = Vector2(map_rect.size.x - pad - _map_pills.size.x, pad)
	_map_legend_card.reset_size()
	# Konsept D: renk anahtarı haritanın sağ altında (sol altta el sayaçları).
	_map_legend_card.position = Vector2(map_rect.size.x - pad - _map_legend_card.size.x, map_rect.size.y - pad - _map_legend_card.size.y)

func _refresh_layer_bar() -> void:
	if _view_box == null:
		return
	for key in _view_color_buttons.keys():
		var button: Button = _view_color_buttons[key]
		var active: bool = key == _map_color
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			button.add_theme_stylebox_override(state, _folder_tab_style(active, state))
		for prop in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(prop, UiTheme.INK_TEXT if active else UiTheme.TEXT_MUTED)
		_tint_icon_text(button, UiTheme.INK_TEXT if active else UiTheme.TEXT_MUTED, not VoterGroups.PAIRS.has(key))
		button.custom_minimum_size.y = MAP_PILL_H - 8.0
	for key in _view_mark_buttons.keys():
		var pill: Button = _view_mark_buttons[key]
		var on: bool = key == _map_marks
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			pill.add_theme_stylebox_override(state, _pill_style(on, state))
		for prop in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			pill.add_theme_color_override(prop, UiTheme.INK_TEXT if on else UiTheme.INK)
		for prop in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
			pill.add_theme_color_override(prop, UiTheme.INK_TEXT if on else UiTheme.INK)
	_rebuild_layer_legend()
	if _map_overlay != null and _map_bg != null:
		_place_map_overlay.call_deferred(_map_area())

## Renk anahtarı: seçili renklendirmenin ölçeği ve açık işaretin şekilleri.
func _rebuild_layer_legend() -> void:
	if _view_legend == null:
		return
	for child in _view_legend.get_children():
		_view_legend.remove_child(child)
		child.queue_free()
	var me := multiplayer.get_unique_id()
	var mine: Color = PartyManager.data_of(me).get("bg_color", Color(0.5, 0.5, 0.5))
	match _map_color:
		"parti":
			# Konsept A: bayrak simgesi + parti renginde noktalar.
			var flag := UiIcons.rect("flag", 14.0, UiTheme.INK)
			flag.mouse_filter = Control.MOUSE_FILTER_PASS
			flag.tooltip_text = L.t("İlde en çok vekili alan parti")
			_view_legend.add_child(flag)
			for pid in _ordered_party_ids():
				var dot := Control.new()
				dot.custom_minimum_size = Vector2(12, 12)
				dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				dot.mouse_filter = Control.MOUSE_FILTER_PASS
				var party_data: Dictionary = PartyManager.data_of(int(pid))
				dot.tooltip_text = String(party_data.get("name", ""))
				var dot_color: Color = party_data.get("bg_color", UiTheme.TEXT_MUTED)
				dot.draw.connect(func(): dot.draw_circle(Vector2(6, 6), 6.0, dot_color, true, -1.0, true))
				_view_legend.add_child(dot)
		"guc":
			var stops: Array = []
			for c in STRENGTH_STOPS:
				stops.append(c)
			_view_legend.add_child(_legend_bar(stops, L.t("%%%d") % 0, L.t("%%%d+") % int(STRENGTH_FULL_PERCENT)))
			_view_legend.add_child(_legend_note(L.t("oy oranım")))
		"teskilat":
			var stops: Array = []
			for level in GameRules.ORG_EPIC_LEVEL + 1:
				stops.append(_map_tint(mine, float(level) / GameRules.ORG_EPIC_LEVEL))
			_view_legend.add_child(_legend_bar(stops, "0", "3", true))
		_:
			var groups: Array = VoterGroups.PAIRS.get(_map_color, [])
			if groups.size() == 2:
				_view_legend.add_child(_legend_bar([_spectrum_end(String(groups[0]), true), _spectrum_end(String(groups[0]), false),
					SPECTRUM_EVEN, _spectrum_end(String(groups[1]), false), _spectrum_end(String(groups[1]), true)],
					VoterGroups.title(String(groups[0])), VoterGroups.title(String(groups[1]))))
	if _map_marks == "teskilat":
		var shapes := HBoxContainer.new()
		shapes.add_theme_constant_override("separation", UiTheme.d(4))
		shapes.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for level in [1, 2, 3]:
			shapes.add_child(_legend_shape(level, mine))
		_view_legend.add_child(shapes)

func _legend_note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", UiTheme.body())
	label.add_theme_font_size_override("font_size", UiTheme.fs(16))
	label.add_theme_color_override("font_color", UiTheme.TEXT_MUTED.lerp(UiTheme.TEXT, 0.35))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

## Ölçek şeridi: renk durakları eşit dilimler (blocks) ya da yumuşak geçiş;
## iki uç yazısı şeridin solunda ve sağında (tek satır).
func _legend_bar(stops: Array, left_text: String, right_text: String, blocks: bool = false) -> Control:
	var holder := HBoxContainer.new()
	holder.add_theme_constant_override("separation", UiTheme.d(6))
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(UiTheme.d(150), UiTheme.d(16))
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.draw.connect(func():
		var w := bar.size.x
		var h := bar.size.y
		var n := stops.size()
		if blocks:
			for i in n:
				bar.draw_rect(Rect2(w * i / n, 0, w / n, h), stops[i])
		else:
			var steps := 40
			for i in steps:
				var t := float(i) / float(steps - 1) * float(n - 1)
				var k := mini(int(t), n - 2)
				bar.draw_rect(Rect2(w * i / steps, 0, w / steps + 1.0, h), (stops[k] as Color).lerp(stops[k + 1], t - k))
		bar.draw_rect(Rect2(0, 0, w, h), UiTheme.INK, false, 1.0))
	for i in 2:
		var label := Label.new()
		label.text = left_text if i == 0 else right_text
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", UiTheme.body())
		label.add_theme_font_size_override("font_size", UiTheme.fs(16))
		label.add_theme_color_override("font_color", UiTheme.TEXT)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(label)
		if i == 0:
			holder.add_child(bar)
	return holder

func _legend_shape(level: int, color: Color) -> Control:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", 2)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(UiTheme.d(24), UiTheme.d(24))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func():
		OrgMarkers.draw_shape(icon, icon.size * 0.5, level, icon.size.x * 0.36, Color(color, 1.0), OrgMarkers.OUTLINE, 1.6))
	item.add_child(icon)
	var label := Label.new()
	label.text = str(level)
	label.add_theme_font_override("font", UiTheme.body())
	label.add_theme_font_size_override("font_size", UiTheme.fs(16))
	label.add_theme_color_override("font_color", UiTheme.TEXT)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_child(label)
	return item

## Renklendirmeye göre il dolguları. Vurgulu il (seçim modu) koyulaştırılmış kalır.
func _apply_map_layer_colors() -> void:
	if map_holder == null:
		return
	var me := multiplayer.get_unique_id()
	var mine: Color = PartyManager.data_of(me).get("bg_color", Color(0.5, 0.5, 0.5))
	mine.a = 1.0
	var colors := {}
	map_holder.set_dark_borders(_map_color == "teskilat" or VoterGroups.PAIRS.has(_map_color))
	match _map_color:
		"parti":
			colors = _seat_layer_colors.duplicate()
		"teskilat":
			for province_id in map_holder.get_all_province_ids():
				colors[province_id] = _map_tint(mine, float(CardManager.organization_level(province_id, me)) / GameRules.ORG_EPIC_LEVEL)
		"guc":
			# GÜÇ: teşkilatlı illerde KESİN tahmin (şimdi seçim olsa).
			var gradient := Gradient.new()
			gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
			gradient.colors = PackedColorArray(STRENGTH_STOPS)
			var projection: Dictionary = CardManager.projection_all(me)
			for province_id in map_holder.get_all_province_ids():
				if projection.has(province_id):
					colors[province_id] = gradient.sample(_strength_t(projection[province_id], me))
				else:
					colors[province_id] = MAP_UNKNOWN_COLOR
		_:
			var groups: Array = VoterGroups.PAIRS.get(_map_color, [])
			for province_id in map_holder.get_all_province_ids():
				# Seçmen dağılımı yalnız teşkilatlı illerde görünür (0.0.327).
				if groups.is_empty() or not CardManager.sees_province_groups(me, province_id):
					colors[province_id] = MAP_UNKNOWN_COLOR
					continue
				colors[province_id] = _spectrum_tint(float(VoterGroups.percent(CardManager.province_profile(province_id), String(groups[0]))),
					String(groups[0]), String(groups[1]))
	_province_base_colors = colors
	map_holder.replace_province_colors(colors)
	_apply_map_marks()
	if _hovered_province_id != "":
		var selected := _hovered_province_id
		_hovered_province_id = ""
		_highlight_province(selected)

## Çiftin ilk grubunun ildeki payı: %50 tam denge; üstü ilk grubun, altı
## ikinci grubun renk tonları (%51 en açık, %75 ve üstü en koyu).
static func _spectrum_tint(first_percent: float, first: String, second: String) -> Color:
	var diff := first_percent - 50.0
	if absf(diff) < 0.5:
		return SPECTRUM_EVEN
	var t := clampf((absf(diff) - 1.0) / (SPECTRUM_FULL - 1.0), 0.0, 1.0)
	var group := first if diff > 0.0 else second
	return _spectrum_end(group, false).lerp(_spectrum_end(group, true), t)

## Grubun spektrum ucu: koyu (deep) ya da krem pano tonuna açılmış hali.
static func _spectrum_end(group: String, deep: bool) -> Color:
	var base := VoterGroups.color(group)
	base.a = 1.0
	return base.darkened(0.18) if deep else base.lerp(Color("FFF8EA"), 0.72)

## Harita işaretleri: vekil noktaları ya da teşkilat şekilleri (ya da hiçbiri).
func _apply_map_marks() -> void:
	if map_holder == null:
		return
	var seat_markers := map_holder.get_node_or_null("SeatMarkers")
	if seat_markers != null:
		seat_markers.visible = _map_marks == "vekil"
	if _org_markers == null:
		_org_markers = OrgMarkers.new()
		_org_markers.name = "OrgMarkers"
		map_holder.add_child(_org_markers)
	_org_markers.visible = _map_marks == "teskilat"
	_refresh_org_markers()

func _refresh_org_markers() -> void:
	if _org_markers == null:
		return
	var me := multiplayer.get_unique_id()
	var levels := {}
	for province_id in GameMap.province_ids():
		var level := CardManager.organization_level(province_id, me)
		if level > 0:
			levels[province_id] = level
	_org_markers.set_levels(levels, PartyManager.data_of(me).get("bg_color", Color(0.5, 0.5, 0.5)))

## Eski önizleme betikleri için: 0 parti, 1 teşkilat, 2 güç, 3 seçmen (emek).
func _set_map_layer(layer: int, _animate: bool = true) -> void:
	_set_map_color(["parti", "teskilat", "guc", "emek"][clampi(layer, 0, 3)])

## Önizleme (tools/map_view_preview.gd): "color=emek", "marks=teskilat".
func _preview_map_step(key: String, value: String) -> void:
	match key:
		"color":
			_set_map_color(value)
		"marks":
			_map_marks = ""
			_toggle_map_marks(value)
		"province":
			_on_province_clicked(GameMap.province_ids()[int(value)])
		"fx":
			# "invest:2", "organization:3", "aid"...
			var parts := value.split(":")
			var ids := GameMap.province_ids()
			var fx := {}
			if parts.size() > 1:
				fx = {"tier": int(parts[1]), "level": int(parts[1])}
			_pulse_logged_province({"kind": parts[0], "province": ids[ids.size() / 2],
				"peer_id": multiplayer.get_unique_id(), "fx": fx})

# --- HEDEF YARDIMCISI (0.0.334) ----------------------------------------------------
## Harita panosunun sağ üstünde "HEDEF" düğmesi; basınca hedef grup penceresi.
func _build_target_button() -> void:
	_target_button = Button.new()
	_target_button.text = L.t("HEDEF")
	_target_button.focus_mode = Control.FOCUS_NONE
	_target_button.z_index = 6
	_target_button.pressed.connect(_toggle_target_panel)
	add_child(_target_button)
	_refresh_target_button()

func _refresh_target_button() -> void:
	if _target_button == null:
		return
	var open := _target_panel != null and _target_panel.visible
	# Konsept A .lt.goal: altın hap, hedef simgesi + hedef grup sayısı.
	_target_button.text = "" if TargetHelper.groups.is_empty() else str(TargetHelper.groups.size())
	_target_button.tooltip_text = L.t("HEDEF")
	_target_button.icon = UiIcons.texture("target", 30)
	_target_button.add_theme_constant_override("icon_max_width", 16)
	_target_button.add_theme_constant_override("h_separation", 5)
	var key := [open]
	if _target_button.get_meta("target_skin", []) != key:
		_target_button.set_meta("target_skin", key)
		UiSkin.skin_color_button(_target_button, UiTheme.INK if open else UiTheme.GOLD)
		for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
			var box := UiSkin.chip_box(UiTheme.INK if open else UiTheme.GOLD, state)
			box.set_radius(UiTheme.RADIUS)
			box.content_margin_left = 10
			box.content_margin_right = 10
			_target_button.add_theme_stylebox_override(state, box)
		_target_button.add_theme_font_size_override("font_size", 13)
		var ink := UiTheme.INK_TEXT if open else Color("3B2A00")
		for prop in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color",
				"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
			_target_button.add_theme_color_override(prop, ink)
	TargetHelper.set_snake(_target_button, false, "")

## Karşıt çiftlerin başlıkları (pencerede iki grubun arasında).
const TARGET_PAIR_TITLES := {"emek": "EMEK", "kusak": "KUŞAK", "inanc": "İNANÇ", "yonetim": "YÖNETİM"}

func _toggle_target_panel() -> void:
	if _target_panel != null and _target_panel.visible:
		_target_panel.hide()
		_target_backdrop.hide()
		_refresh_target_button()
		return
	if _target_panel == null:
		# Arkadaki karartma: tıklayınca pencere kapanır.
		_target_backdrop = ColorRect.new()
		_target_backdrop.color = Color(0.04, 0.06, 0.1, 0.45)
		_target_backdrop.z_index = 107
		_target_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
		_target_backdrop.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed:
				_toggle_target_panel())
		add_child(_target_backdrop)
		_target_panel = PanelContainer.new()
		var style := UiSkin.board()
		style.set_content_margin_all(UiTheme.d(22))
		_target_panel.add_theme_stylebox_override("panel", style)
		_target_panel.z_index = 108
		_target_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(_target_panel)
	_fill_target_panel()
	_target_backdrop.show()
	_target_panel.show()
	_refresh_target_button()
	_place_target_panel.call_deferred()

func _fill_target_panel() -> void:
	if _target_panel == null:
		return
	for child in _target_panel.get_children():
		_target_panel.remove_child(child)
		child.queue_free()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", UiTheme.d(12))
	box.custom_minimum_size = Vector2(UiTheme.d(860), 0)
	_target_panel.add_child(box)
	# Başlık: ad + sayaç + kapat.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	box.add_child(header)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(names)
	names.add_child(UiTheme.mono_label(L.t("HEDEF YARDIMCISI"), UiTheme.fs(28), UiTheme.HEAD, true))
	var sub := PopupKit.note(L.t("Hedeflediğin seçmen gruplarını seç; istediğin kadar seçebilirsin. Grup yasasında ve mitingte işaretlenirler."), UiTheme.TEXT_MUTED, UiTheme.d(700))
	sub.add_theme_font_size_override("font_size", UiTheme.fs(15))
	names.add_child(sub)
	var count := PopupKit.chip(L.t("%d / %d grup") % [TargetHelper.groups.size(), VoterGroups.GROUP_IDS.size()], UiTheme.GOLD)
	count.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	header.add_child(count)
	var close := Button.new()
	close.text = "X"
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(UiTheme.d(36), UiTheme.d(36))
	close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UiSkin.skin_button(close)
	close.pressed.connect(_toggle_target_panel)
	header.add_child(close)
	# Her satır bir karşıt çift: sol grup · çift adı · sağ grup (karşı karşıya).
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", UiTheme.d(14))
	box.add_child(rows)
	for pair in VoterGroups.PAIR_IDS:
		var groups: Array = VoterGroups.PAIRS[pair]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", UiTheme.d(10))
		rows.add_child(row)
		row.add_child(_target_group_button(String(groups[0]), true))
		var mid := VBoxContainer.new()
		mid.alignment = BoxContainer.ALIGNMENT_CENTER
		mid.custom_minimum_size = Vector2(UiTheme.d(110), 0)
		mid.add_theme_constant_override("separation", 0)
		row.add_child(mid)
		var pair_label := UiTheme.mono_label(L.t(String(TARGET_PAIR_TITLES[pair])), UiTheme.fs(15), UiTheme.TEXT_MUTED, true)
		pair_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mid.add_child(pair_label)
		var vs := UiTheme.mono_label(L.t("karşı"), UiTheme.fs(13), UiTheme.GOLD_DIM, false)
		vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mid.add_child(vs)
		row.add_child(_target_group_button(String(groups[1]), false))
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", UiTheme.d(10))
	box.add_child(footer)
	var clear := Button.new()
	clear.text = L.t("Hedefleri temizle")
	clear.focus_mode = Control.FOCUS_NONE
	clear.custom_minimum_size = Vector2(0, UiTheme.d(48))
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.disabled = TargetHelper.groups.is_empty()
	UiSkin.skin_button(clear)
	clear.pressed.connect(TargetHelper.clear)
	footer.add_child(clear)
	var done := Button.new()
	done.text = L.t("TAMAM")
	done.focus_mode = Control.FOCUS_NONE
	done.custom_minimum_size = Vector2(0, UiTheme.d(48))
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiSkin.skin_color_button(done, UiTheme.GREEN_DARK)
	done.pressed.connect(_toggle_target_panel)
	footer.add_child(done)

## Grup kartı: simge + ad (karşıt çiftte sol kart sola, sağ kart sağa yaslı);
## hedefliyse grup renginde, yılanlı ve "HEDEF" etiketli.
func _target_group_button(group: String, left: bool) -> Button:
	var selected := TargetHelper.has(group)
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(0, UiTheme.d(80))
	if selected:
		UiSkin.skin_color_button(button, VoterGroups.color(group).darkened(0.2))
	else:
		UiSkin.skin_button(button)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = UiTheme.d(14)
	row.offset_right = -UiTheme.d(14)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN if left else BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", UiTheme.d(10))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(row)
	var icon := VoterGroupIcon.make(group, UiTheme.d(48))
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var texts := VBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = VoterGroups.title(group)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_override("font", UiTheme.mono(true))
	label.add_theme_font_size_override("font_size", UiTheme.fs(21))
	label.add_theme_color_override("font_color", UiTheme.ON_COLOR if selected else UiTheme.TEXT)
	if selected:
		UiSkin._text_shadow(label, true)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(label)
	var state := Label.new()
	state.text = L.t("HEDEF") if selected else L.t("hedefle")
	state.horizontal_alignment = label.horizontal_alignment
	state.add_theme_font_override("font", UiTheme.body())
	state.add_theme_font_size_override("font_size", UiTheme.fs(13))
	state.add_theme_color_override("font_color", Color(1, 1, 1, 0.85) if selected else UiTheme.TEXT_MUTED)
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(state)
	# Karşı karşıya: soldaki kartta simge dışta solda, sağdakinde dışta sağda.
	if left:
		row.add_child(icon)
		row.add_child(texts)
	else:
		row.add_child(texts)
		row.add_child(icon)
	button.pressed.connect(TargetHelper.toggle.bind(group))
	if selected:
		TargetHelper.attach_snake(button, group)
	return button

## Pencere ekranın tam ortasında; karartma bütün ekranı örter.
func _place_target_panel() -> void:
	if _target_panel == null or not _target_panel.visible:
		return
	var view := get_viewport_rect().size
	_target_backdrop.position = Vector2.ZERO
	_target_backdrop.size = view
	_target_panel.reset_size()
	_target_panel.position = ((view - _target_panel.size) * 0.5).round()

## Hedefler değişti: pencere, harita seçicisi, şeritler ve açık yasa sayfası tazelenir.
func _on_targets_changed() -> void:
	if _target_panel != null and _target_panel.visible:
		_fill_target_panel()
		_place_target_panel.call_deferred()
	_refresh_target_button()
	if _law_rows != null and _law_rows.is_visible_in_tree():
		_refresh_law_designer()
	if _province_actions != null and _province_actions.visible:
		_province_actions.refresh()
	_vote_target_key = "?"
	if _abstain_button != null:
		_refresh_vote_ui()



## GÜÇ HARİTASI (0.0.357, eskiden vekil sayısına göreydi): şimdi seçim olsa
## bu ildeki OY ORANIM. %0 koyu kırmızı, STRENGTH_FULL_PERCENT ve üstü koyu
## yeşil; arası doğrusal (her hamle rengi biraz kaydırır). Dönüş 0..1.
const STRENGTH_FULL_PERCENT := 40.0

func _strength_t(entry: Dictionary, me: int) -> float:
	me = CardManager.party_of(me)
	if entry.is_empty() or not entry.has(me):
		return 0.0
	return clampf(float((entry[me] as Dictionary).get("percent", 0.0)) / STRENGTH_FULL_PERCENT, 0.0, 1.0)

## Teşkilat seviyesinin getirdikleri (kısa).
static func _org_level_text(level: int) -> String:
	match level:
		1:
			return L.t("seçmen profili, il gücü ve sapmasız anket")
		2:
			return L.t("daha güçlü mitingler, daha az seçmen kaybı")
	return ""

func _build_propaganda_menu() -> void:
	_propaganda_menu = PanelContainer.new()
	UiSkin.skin_panel(_propaganda_menu)
	_propaganda_menu.z_index = 112
	_propaganda_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_propaganda_menu.hide()
	add_child(_propaganda_menu)

## Karalama kartı bir ile bırakıldı: hedef parti seçtirilir, sonra oynanır.
func _ask_propaganda_target(hand_index: int, province_id: String) -> void:
	var me := multiplayer.get_unique_id()
	if CardManager.organization_level(province_id, me) < 1 and not PartyManager.is_independent(me):
		_show_toast(L.t("%s'da teşkilatın yok: karalama teşkilat ister.") % ElectionNightSim.province_name(province_id))
		return
	var targets: Array = CardManager.smear_targets(me, province_id)
	_show_party_picker(L.t("%s: kimi karalayacaksın?") % ElectionNightSim.province_name(province_id), targets,
		func(pid: int): CardManager.play_card(hand_index, pid, province_id))

## Evrensel parti listesinde satır (logo = düğme) yüksekliği ve ad düğmesi genişliği.
const PICKER_ROW := 40.0
const PICKER_FONT := 15
const PICKER_NAME_MIN := 120.0
const PICKER_NAME_MAX := 280.0

func _show_party_picker(title: String, targets: Array, selected: Callable) -> void:
	if _party_picker != null and is_instance_valid(_party_picker):
		_party_picker.queue_free()
	if targets.is_empty():
		_show_toast(L.t("Seçilebilecek parti yok."))
		return
	_party_picker = PanelContainer.new()
	UiSkin.skin_panel(_party_picker)
	_party_picker.z_index = 120
	# EVRENSEL PARTİ LİSTESİ: logo ve düğme AYNI yükseklikte (PICKER_ROW);
	# düğme genişliği en uzun parti adına göre (gereğinden geniş değil).
	var font: Font = ThemeDB.fallback_font
	var name_width := PICKER_NAME_MIN
	for pid in targets:
		var text := String(PartyManager.data_of(int(pid)).get("name", "?"))
		name_width = maxf(name_width, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, PICKER_FONT).x + 28.0)
	name_width = minf(name_width, PICKER_NAME_MAX)
	var row_width := PICKER_ROW + 6.0 + name_width
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	_party_picker.add_child(box)
	var heading := UiTheme.mono_label(title, 14, UiTheme.TEXT, true)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.custom_minimum_size.x = row_width
	box.add_child(heading)
	var scroll := SmoothScrollContainer.new()
	var rows_height := targets.size() * PICKER_ROW + maxf(0.0, targets.size() - 1) * 6.0
	scroll.custom_minimum_size = Vector2(row_width, minf(rows_height, PICKER_ROW * 6.0 + 30.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for pid in targets:
		var party: Dictionary = PartyManager.data_of(int(pid))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var badge := PartyBadge.build(party, Vector2(PICKER_ROW, PICKER_ROW), BADGE_ICON_PIXEL_SIZE)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(badge)
		var button := Button.new()
		button.text = String(party.get("name", "?"))
		button.clip_text = true
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(name_width, PICKER_ROW)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.add_theme_font_size_override("font_size", PICKER_FONT)
		UiSkin.skin_color_button(button, Color(party.get("bg_color", UiTheme.PANEL_DARK)).darkened(0.35))
		button.pressed.connect(func():
			_party_picker.queue_free()
			_party_picker = null
			selected.call(int(pid)))
		row.add_child(button)
		list.add_child(row)
	var close := Button.new()
	close.text = L.t("İptal")
	close.focus_mode = Control.FOCUS_NONE
	close.custom_minimum_size = Vector2(row_width, PICKER_ROW)
	close.add_theme_font_size_override("font_size", PICKER_FONT)
	UiSkin.skin_button(close)
	close.pressed.connect(func():
		_party_picker.queue_free()
		_party_picker = null)
	box.add_child(close)
	add_child(_party_picker)
	_place_party_picker.call_deferred()

## 0.0.319: opak karışım. Yarı saydam boyayınca haritanın altındaki (aşağı
## kaydırılmış) karton kalınlığı katmanı illerin içinden görünüyor, renk
## birkaç piksel kaymış gibi duruyordu.
func _map_tint(color: Color, strength: float) -> Color:
	return UiTheme.MAP_BLANK.lerp(Color(color, 1.0), clampf(strength, 0.0, 1.0))

func _set_action_available(button: Button, available: bool) -> void:
	button.modulate = Color.WHITE
	UiSkin.skin_action_button(button, button.get_meta("action_color", UiTheme.PANEL_LIGHT), available)
	_sync_action_text(button)

# --- TUR AKIŞI ARAYÜZÜ (0.0.231) -------------------------------------------------------
## KART ÇEK + afet sahnesi (TurnIntro), MECLİS akışı (ParliamentFlow) ve il işlem
## paneli (ProvinceActions). Üçü de durumu CardManager'dan okur; bu ekran
## yalnız yerleştirir ve yeniler.

func _build_turn_flow_ui() -> void:
	_province_actions = ProvinceActions.new()
	_province_actions.closed.connect(_on_province_actions_closed)
	_province_actions.info_requested.connect(func(id: String):
		_show_province_info(id))
	_province_actions.toast_requested.connect(_show_toast)
	add_child(_province_actions)
	_parliament_flow = ParliamentFlow.new()
	_parliament_flow.law_tab_requested.connect(_on_flow_law_tab)
	_parliament_flow.toast_requested.connect(_show_toast)
	add_child(_parliament_flow)
	_embed_law_designer()
	_turn_intro = TurnIntro.new()
	# Gazeteler (seçim sonucu, hükümet kuruldu...) ve kongre gecesi önce; şans kartı sonra.
	_turn_intro.hold = func() -> bool: return (_event_fx != null and _event_fx.is_playing())
	_turn_intro.finished.connect(_refresh_turn_flow_ui)
	add_child(_turn_intro)
	# Ekran açılırken sıradaki gazeteler (seçim sonucu, hükümet) kuyruğa girsin, sonra bakılır.
	get_tree().create_timer(1.0).timeout.connect(func():
		if is_inside_tree():
			_refresh_turn_flow_ui())


func _refresh_turn_flow_ui() -> void:
	if _turn_intro == null:
		return
	_turn_intro.refresh()
	_parliament_flow.refresh()
	if _province_actions.visible:
		if not _can_open_province_actions():
			_province_actions.close()
		else:
			_province_actions.refresh()
	_refresh_parliament_button()

## İl işlem paneli: sıra bende, tur başı sunumu bitti, oylama yok.
func _can_open_province_actions() -> bool:
	return CardManager.can_act() and not CardManager.game_finished and (_turn_intro == null or not _turn_intro.is_busy())

## İL TIKLAMASI (0.0.232): harita paneli ikiye bölünür; harita sol yarıya
## küçülür, il hamleleri aynı alanın sağ yarısında açılır. Aynı ile tekrar
## dokunmak ya da paneldeki ✕ eski görünüme döndürür.
func _open_province_actions(province_id: String) -> void:
	if _province_actions.visible and _province_actions.province_id == province_id:
		_province_actions.close()
		return
	_parliament_flow.close_flow()
	_close_law_page()
	# 0.0.269: harita bölünmez; tıklanan yerin yanında bağlam menüsü açılır
	# (orta panonun içinde kalır).
	var board := _r(R_MAP).grow(-UiTheme.d(10))
	_province_actions.place_at(get_viewport().get_mouse_position(), board)
	_province_actions.open(province_id)
	_highlight_province(province_id)
	# 0.0.355: sağdaki il bilgisi bir sonraki karede kurulur; menü açılırken
	# iki ağır arayüz aynı karede kurulup takılma yaratmasın.
	_show_province_info_next_frame(province_id)
	# İl bilgisi odak yakınlaşması başlatır; menü açıkken harita yerinde kalır.
	if _focus_tween != null and _focus_tween.is_running():
		_focus_tween.kill()
	map_holder.scale = Vector2(_map_fit_scale, _map_fit_scale)
	map_holder.position = Vector2.ZERO

func _on_province_actions_closed() -> void:
	_highlight_province("")

## MECLİS düğmesi: açık aşamayı gösterir, yapılacak iş varken nabız gibi parlar.
func _refresh_parliament_button() -> void:
	if _parl_button == null:
		return
	var me := multiplayer.get_unique_id()
	var stage := CardManager.parliament_stage(me) if CardManager.can_act() else ""
	var sub := ""
	if stage != "":
		# Sekmeler sırasız: açık olanların hepsi yazar.
		var open: PackedStringArray = []
		for id in CardManager.PARL_STAGES:
			if CardManager.parliament_stage_available(me, String(id)):
				open.append({"censure": L.t("gensoru"), "law": L.t("yasa")}[id])
		sub = L.t("açık: %s") % ", ".join(open)
	elif not CardManager.can_act():
		sub = L.t("sıra sende değil")
	elif not CardManager.parliament_closed_stages(me).is_empty():
		sub = L.t("bu tur tamamlandı")
	elif CardManager.last_seats.is_empty():
		sub = L.t("ilk seçimden sonra açılır")
	elif not CardManager.has_seats(me):
		sub = L.t("mecliste vekilin yok")
	elif CardManager.is_party_member(me):
		sub = L.t("genel başkan yürütür")
	else:
		sub = L.t("bu tur yapılacak iş yok")
	var live := stage != ""
	# 0.0.300: MECLİS düğmesi hiç sönmez; iş yoksa pencere görüntüleme için açılır.
	UiSkin.skin_action_button(_parl_button, ACTION_COLOR_LAW, true)
	_set_action_text(_parl_button, L.t("MECLİS"), sub)
	var open_count := 0
	if stage != "":
		for id in CardManager.PARL_STAGES:
			if CardManager.parliament_stage_available(me, String(id)):
				open_count += 1
	_set_action_badge(_parl_button, str(open_count) if open_count > 0 else "", "bank")
	if live and _parl_pulse == null:
		_parl_pulse = create_tween().set_loops()
		_parl_pulse.tween_property(_parl_button, "modulate", Color(1.35, 1.25, 1.6), 0.6).set_trans(Tween.TRANS_SINE)
		_parl_pulse.tween_property(_parl_button, "modulate", Color.WHITE, 0.6).set_trans(Tween.TRANS_SINE)
	elif not live and _parl_pulse != null:
		_parl_pulse.kill()
		_parl_pulse = null
		_parl_button.modulate = Color.WHITE

func _on_parliament_button_pressed() -> void:
	if CardManager.is_turn_blocked():
		_show_toast(L.t("Mecliste oylama sürüyor."))
		return
	if _turn_intro != null and _turn_intro.is_busy():
		return
	if _province_actions.visible:
		_province_actions.close()
	_deselect_hand_card()
	_parliament_flow.open_flow()

## YASA sekmesinden grup / vergi / anayasa: gömülü yasa alanında o sayfa açılır.
func _on_flow_law_tab(tab: int) -> void:
	_law_tax_selected = -1
	_law_tab = tab
	_select_law_tab(tab)

