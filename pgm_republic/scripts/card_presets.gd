extends Node
## Autoload. Kart ve hamle katalogu. Görseller normal PNG'ler (assets/cards/).
##
## KARTLAR (ŞANS KARTLARI): sırası gelen oyuncu bir kart çeker. 0.0.232: kartların
## fiyatı yok, kart bozdurma (satma) yok.
## YATIRIM ve GENSORU da artık hamle (bkz. CardManager.invest / censure).
##   - POPÜLİZM BONUSU : ele girer; oynanınca POPULISM_ROUNDS tur kendi hamlelerinin
##     iyi etkisi artar, kötüsü azalır.
##   - OLUMSUZ (0.0.232): PARA CEZASI kasanın PENALTY_SHARE'ini siler; PARTİ İÇİ
##     KARIŞIKLIK oyuncunun kendi partisinde iç karışıklık çıkarır.
##   - BAĞIŞ KAMPANYASI: tek kart, kasaya FUNDS_BONUS_AMOUNT ekler.
## MİTİNG, YATIRIM, GENSORU kart değil, hamle; türleri hamlenin kimliği olarak durur.
##   - MİTİNG    : seçilen ilde seçmen kazandırır.
##   - YATIRIM   : sadece hükümet partilerine gelir; seçilen ile yatırım.
##   - KARALAMA  : bir ilde bir partiyi karalar: ona eksi, oynayana artı.
##   - VEKİL ÇALMA / GENSORU : koşullu özel kartlar.
## YASA bir kart DEĞİL, bir hamle türüdür (bkz. CardManager.propose_law): bir
## SEÇMEN GRUBU seçilir. Meclis akışı metin tabanlı olduğu için yasa "law:grup"
## biçiminde bir metinle taşınır (bkz. law_type / law_data).
## Hangi kartın ne olasılıkla çekileceği CardManager._draw_weights'te.

## Bir başka partiden milletvekili çalar. Kullanılırken HEDEF parti seçilir.
const STEAL_WEAK_CARD_TYPE := "steal_weak"
const STEAL_STRONG_CARD_TYPE := "steal_strong"
const STEAL_CARD_TYPES: Array[String] = [
	STEAL_WEAK_CARD_TYPE,
	STEAL_STRONG_CARD_TYPE,
]

## Hedef PARTİ seçilen diğer saldırı kartları.
## Kaset: hedefin ulusal desteğini doğrudan düşürür, partide biraz KARIŞIKLIK çıkarır.
## İç karışıklık (isyan): hedefin ulusal desteği düşer ve partide çok KARIŞIKLIK
## çıkar (gizli değer; çok birikirse parti bölünür, bkz. CardManager.turmoil).
const REPUTATION_CARD_TYPE := "kaset"
const REBELLION_CARD_TYPE := "isyan"

## Hükümeti düşürmek için meclise getirilen teklif.
const CENSURE_CARD_TYPE := "gensoru"
const MITING_CARD_TYPE := "miting"
const INVEST_CARD_TYPE := "yatirim"
const PROPAGANDA_CARD_TYPE := "karalama"
## ERKEN SEÇİM: meclise getirilir, kabul edilirse dönem sonunda sandığa gidilir
## ve seçim takvimi o tarihten itibaren yeniden işler.
const EARLY_ELECTION_CARD_TYPE := "erken_secim"

## Hedefsiz kartlar: çift tıkla oynanır (0.0.323).
const POPULISM_CARD_TYPE := "populizm"
const FUNDS_BONUS_CARD_TYPE := "bagis_kampanyasi"
## Şans kartının olumsuz türleri (çekildiği an uygulanır).
const PENALTY_CARD_TYPE := "para_cezasi"
const SELF_TURMOIL_CARD_TYPE := "parti_ici_karisiklik"
## ANKET (0.0.300): elde bekleyen kart; oynanınca ülke geneli oy oranlarının
## anlık görüntüsü. Yalnız oynayan görür ("Son anket"). Seçimde sıfırlanır.
const POLL_CARD_TYPE := "anket"
## Para cezası kasadaki paranın bu oranını siler.
const PENALTY_SHARE := 0.2

const PARTY_BARRIER := "parti_engeli"
const EPIC_ORGANIZATION := "destansi_teskilat"
const ORGANIZATION_BONUS := "teskilat_bonusu"
const LOCAL_ORGANIZING := "yerel_orgutlenme"
const RARITY_NAMES := ["Yaygın", "Nadir", "Destansı", "Efsanevi"]
const RARITY_COLORS := [Color("319656"), Color("297bc3"), Color("884bbb"), Color("db792c")]
const RARITY_PRICES := [7.5, 15.0, 30.0, 60.0]
const RARITY_POOLS := [
	["anket", "steal_weak", LOCAL_ORGANIZING],
	["karalama", "populizm", ORGANIZATION_BONUS],
	["isyan", "bagis_kampanyasi", EPIC_ORGANIZATION],
	["kaset", "steal_strong", PARTY_BARRIER],
]
const PACK_BASIC := "temel_paket"
const PACK_ORDER := [PACK_BASIC, "guclu_paket", "mistik_paket"]
const PACKS := {
	PACK_BASIC: {"title": "Temel Paket", "price": 15.0, "color": Color("89583b"),
		"slots": [[75, 20, 5, 0]], "bonus": [50, 30, 15, 5]},
	"guclu_paket": {"title": "Güçlü Paket", "price": 30.0, "color": Color("297bc3"),
		"slots": [[50, 30, 15, 5], [50, 30, 15, 5]], "bonus": [25, 40, 25, 10]},
	"mistik_paket": {"title": "Mistik Paket", "price": 45.0, "color": Color("884bbb"),
		"slots": [[25, 40, 25, 10], [25, 40, 25, 10]], "bonus": [10, 40, 30, 20]},
}

func rarity(card_type: String) -> int:
	for i in RARITY_POOLS.size():
		if RARITY_POOLS[i].has(card_type):
			return i
	return -1

func rarity_color(card_type: String, fallback: Color) -> Color:
	var tier := rarity(card_type)
	return RARITY_COLORS[tier] if tier >= 0 else fallback

func pack_details(pack_id: String) -> String:
	var pack: Dictionary = PACKS[pack_id]
	var lines: PackedStringArray = []
	var slots: Array = pack["slots"]
	for i in slots.size():
		lines.append(L.t("Kart %d") % (i + 1) + " · " + _pack_odds(slots[i]))
	lines.append(L.t("Bonus kart (%50)") + " · " + _pack_odds(pack["bonus"]))
	return "\n".join(lines)

func _pack_odds(weights: Array) -> String:
	var total := 0.0
	for weight in weights:
		total += float(weight)
	var parts: PackedStringArray = []
	for i in weights.size():
		if weights[i] > 0:
			parts.append("%s %s" % [L.t(RARITY_NAMES[i]), L.pct(100.0 * float(weights[i]) / total, 1)])
	return " / ".join(parts)

var _placeholder_art: Dictionary = {}

func _placeholder(card_type: String) -> Texture2D:
	if not _placeholder_art.has(card_type):
		var color: Color = PACKS[card_type]["color"] if PACKS.has(card_type) else rarity_color(card_type, Color.GRAY)
		var img := Image.create(2, 3, false, Image.FORMAT_RGBA8)
		img.fill(color)
		_placeholder_art[card_type] = ImageTexture.create_from_image(img)
	return _placeholder_art[card_type]

## GÜNDEMLER: her seçmen grubu için bir sıcak konu (bkz. GameRules gündem
## takvimi). Gündem bir grubun derdidir ama yasa o grubun ÇİFTİNDEKİ iki
## gruptan biri için sunulabilir (ör. "Hayat Pahalılığı": işçi ya da işveren).
const AGENDAS := {
	"gundem_isci": {"group": "isci", "title": "Hayat Pahalılığı",
		"text": "Maaşlar eriyor, çalışanlar ücret artışı bekliyor."},
	"gundem_isveren": {"group": "isveren", "title": "Vergi ve Bürokrasi Yükü",
		"text": "Esnaf ve sanayici vergi ve kırtasiyeden bunaldı."},
	"gundem_genc": {"group": "genc", "title": "Genç İşsizliği",
		"text": "Mezunlar iş bulamıyor, yurtlar dolu."},
	"gundem_emekli": {"group": "emekli", "title": "Emekli Maaşları",
		"text": "Emekliler aylıkların geçinmeye yetmediğini söylüyor."},
	"gundem_dindar": {"group": "dindar", "title": "İnanç ve Eğitim Tartışması",
		"text": "Din eğitimi ve inanç özgürlüğü ülkenin gündeminde."},
	"gundem_ilerici": {"group": "ilerici", "title": "Ayrımcılık Tartışması",
		"text": "Eşit yurttaşlık ve ayrımcılık yasağı tartışılıyor."},
	"gundem_ozerkci": {"group": "ozerkci", "title": "Yerelden Yönetim Talebi",
		"text": "Şehirler kendi kararlarını kendileri vermek istiyor."},
	"gundem_milliyetci": {"group": "milliyetci", "title": "Güvenlik ve Birlik",
		"text": "Güvenlik kaygısı güçlü bir merkez talebini büyüttü."},
}

const CARD_TYPES: Array[String] = [
	PARTY_BARRIER, EPIC_ORGANIZATION, ORGANIZATION_BONUS, LOCAL_ORGANIZING,
	PACK_BASIC, "guclu_paket", "mistik_paket",
	"steal_weak",
	"steal_strong",
	"kaset",
	"isyan",
	"gensoru",
	"miting",
	"yatirim",
	"karalama",
	"populizm",
	"bagis_kampanyasi",
	"para_cezasi",
	"parti_ici_karisiklik",
	"anket",
]

const LAW_PREFIX := "law:"
## VERGİ YASASI: "tax:dusuk" / "tax:normal" / "tax:yuksek" (bkz. Economy).
## Grup yasası değildir (law_data boş); meclis akışı aynı.
const TAX_PREFIX := "tax:"

const CARD_NATIVE_SIZE := Vector2(72, 96)

## VEKİL ÇALMA FORMÜLÜ (0.0.323): çalınabilecek en çok vekil meclisin
## büyüklüğüne ve iki partinin hitap ettiği seçmen gruplarının eşleşmesine
## (VoterGroups.party_closeness, 0..1) bağlıdır:
##   en çok = toplam vekil × STEAL_SHARE[kart] × (STEAL_FLOOR + (1 − STEAL_FLOOR) × yakınlık²)
##   en az  = en çok × STEAL_MIN_RATIO
## Birebir aynı gruplara hitap eden iki parti arasında GÜÇLÜ kart meclisin
## beşte birine kadar çalar (300 kişilik mecliste 60). ZAYIF kart aynı mantıkla
## bunun STEAL_WEAK_SHARE'i kadar. Gruplar hiç uyuşmuyorsa güçlü kart bile,
## birebir eşleşen iki parti arasındaki zayıf karttan az çalar.
const STEAL_SHARE := {"steal_weak": 0.06, "steal_strong": 0.2}
const STEAL_FLOOR := 0.08
const STEAL_MIN_RATIO := 0.6

## closeness: 0 (hiç uyuşmuyor) .. 1 (birebir aynı) -> {"min", "max"}.
func steal_range(card_type: String, closeness: float, total_seats: int = 300) -> Dictionary:
	if not STEAL_SHARE.has(card_type):
		return {}
	var match_factor := STEAL_FLOOR + (1.0 - STEAL_FLOOR) * pow(clampf(closeness, 0.0, 1.0), 2.0)
	var most := maxi(1, int(round(float(total_seats) * float(STEAL_SHARE[card_type]) * match_factor)))
	return {"min": maxi(1, int(round(most * STEAL_MIN_RATIO))), "max": most}

## Kendi görseli olmayan kartlar geçici olarak başka bir kartın görselini kullanır.
const CARD_ART_ALIAS := {
	"kaset": "steal_medium",
	"isyan": "gensoru",
	"erken_secim": "gensoru",
	"para_cezasi": "steal_medium",
	"parti_ici_karisiklik": "gensoru",
}

var _card_textures: Dictionary = {}
## TAM KART GÖRSELİ (0.0.173): el kartlarının resimli yüzü
## (assets/cards/art/card_<tür>.png, 2:3). Olan kartta eski piksel çizim ve
## CardFace yerine bu görsel kartı kaplar; kenar çizgisi görselin ortalama rengi.
const FULL_ART_PATH := "res://assets/cards/art/card_%s.png"
## Kendi tam görseli olmayan yeni kartlar akraba kartın görselini kullanır.
const FULL_ART_ALIAS := {"parti_ici_karisiklik": "isyan"}
var _full_art: Dictionary = {}
var _art_edge: Dictionary = {}
var _art_color: Dictionary = {}

func _ready() -> void:
	for card_type in CARD_TYPES:
		var full := FULL_ART_PATH % String(FULL_ART_ALIAS.get(card_type, card_type))
		if ResourceLoader.exists(full):
			var tex: Texture2D = load(full)
			_full_art[card_type] = tex
			_card_textures[card_type] = tex
			_art_edge[card_type] = _average_color(tex)
			_art_color[card_type] = _vivid_color(tex)
			continue
		var path := "res://assets/cards/politic_card_%s.png" % String(CARD_ART_ALIAS.get(card_type, card_type))
		if ResourceLoader.exists(path):
			_card_textures[card_type] = load(path)
		elif rarity(card_type) >= 0 or PACKS.has(card_type):
			_card_textures[card_type] = _placeholder(card_type)
		else:
			push_warning("Kart görseli bulunamadı: %s" % path)

## Kartın tam görseli var mı? (Varsa kart yüzü görselin kendisidir.)
func has_full_art(card_type: String) -> bool:
	return _full_art.has(card_type)

## KART RENGİ (0.0.328): kartın kendi görselinin baskın canlı tonu. Kurdele,
## köşe taşları ve simge pulu bu renkte; tür (saldırı / destek...) ayrımı yok.
func art_color(card_type: String) -> Color:
	return _art_color.get(card_type, Color("#8a8aa8"))

## Görselin baskın tonu: pikseller doygunluk × parlaklıkla ağırlıklanır (gri
## ve karanlık alanlar rengi bulandırmasın); sonuç okunaklı bir doygunluk ve
## parlaklığa getirilir (beyaz yazı üstünde okunur).
static func _vivid_color(tex: Texture2D) -> Color:
	var img := tex.get_image()
	if img == null or img.is_empty():
		return Color("#8a8aa8")
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.resize(24, 36, Image.INTERPOLATE_BILINEAR)
	var sum := Vector3.ZERO
	var weight := 0.0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			var w := c.s * c.s * c.v
			sum += Vector3(c.r, c.g, c.b) * w
			weight += w
	if weight <= 0.0001:
		return Color("#8a8aa8")
	var avg := Color(sum.x / weight, sum.y / weight, sum.z / weight)
	return Color.from_hsv(avg.h, clampf(avg.s * 1.25, 0.55, 0.85), clampf(avg.v, 0.6, 0.78))

## Kart kenar çizgisinin rengi: görselin ortalama rengi (biraz açılmış).
func art_edge_color(card_type: String) -> Color:
	return _art_edge.get(card_type, Color("#8a8aa8"))

static func _average_color(tex: Texture2D) -> Color:
	var img := tex.get_image()
	if img == null or img.is_empty():
		return Color("#8a8aa8")
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.resize(12, 18, Image.INTERPOLATE_BILINEAR)
	var sum := Color(0, 0, 0, 0)
	for y in img.get_height():
		for x in img.get_width():
			sum += img.get_pixel(x, y)
	var n := float(img.get_width() * img.get_height())
	var avg := Color(sum.r / n, sum.g / n, sum.b / n)
	# Koyu görsellerde çizgi zemine karışmasın: rengi koru, parlaklığı yükselt.
	return Color.from_hsv(avg.h, minf(1.0, avg.s * 1.2), maxf(avg.v, 0.75))

func get_card_texture(card_type: String) -> Texture2D:
	return _card_textures.get(card_type, _card_textures.get(MITING_CARD_TYPE))

## Bu kart oynanırken hedef PARTİ seçilmesi gerekiyor mu? (vekil çalma)
func needs_target(card_type: String) -> bool:
	return STEAL_CARD_TYPES.has(card_type)

## Hedef parti seçilen TÜM kartlar: vekil çalma + kaset + iç karışıklık.
func needs_party_target(card_type: String) -> bool:
	return needs_target(card_type) or card_type in [REPUTATION_CARD_TYPE, REBELLION_CARD_TYPE, PARTY_BARRIER]

## Bu kart oynanırken haritadan İL seçilmesi gerekiyor mu? (Karalamada ilden
## sonra hedef parti de seçilir.)
func needs_province_target(card_type: String) -> bool:
	return card_type in [MITING_CARD_TYPE, INVEST_CARD_TYPE, PROPAGANDA_CARD_TYPE, EPIC_ORGANIZATION]

## Hedef gerektirmeyen bonus kart mı? (popülizm, bağış kampanyası)
func is_self_card(card_type: String) -> bool:
	return card_type in [POPULISM_CARD_TYPE, FUNDS_BONUS_CARD_TYPE,
		EARLY_ELECTION_CARD_TYPE, POLL_CARD_TYPE, ORGANIZATION_BONUS, LOCAL_ORGANIZING]

## Meclise sunulan (oylanan) kart mı?
func is_parliament_card(card_type: String) -> bool:
	return card_type == EARLY_ELECTION_CARD_TYPE or is_law_card(card_type)

## KRİZLER: bir seçmen grubunun acil talebi (bkz. CardManager.crisis).
## Gündemle birlikte açılır, gündemdeki çiftten bir grubu seçer.
const CRISES := {
	"kriz_isci": {"group": "isci", "title": "Fabrika Kapanmaları",
		"text": "Fabrikalar kapanıyor, işçiler meydanlarda."},
	"kriz_isveren": {"group": "isveren", "title": "İflas Dalgası",
		"text": "Küçük işletmeler peş peşe kepenk kapatıyor."},
	"kriz_genc": {"group": "genc", "title": "Gençlik Protestoları",
		"text": "Öğrenciler barınma ve iş talebiyle sokakta."},
	"kriz_emekli": {"group": "emekli", "title": "Sağlık Sistemi Krizi",
		"text": "Hastaneler doldu, emekliler ilaç bulamıyor."},
	"kriz_dindar": {"group": "dindar", "title": "İnanç Gerginliği",
		"text": "İbadet yerlerine yönelik kısıtlamalar tepki çekiyor."},
	"kriz_ilerici": {"group": "ilerici", "title": "Nefret Saldırıları",
		"text": "Ayrımcı saldırılar eşit yurttaşlık talebini büyüttü."},
	"kriz_ozerkci": {"group": "ozerkci", "title": "Bölgesel Ayaklanma",
		"text": "Bölgeler yerinden yönetim talebiyle sokakta."},
	"kriz_milliyetci": {"group": "milliyetci", "title": "Güvenlik Krizi",
		"text": "Olaylar güçlü bir devlet talebini artırdı."},
}

## {"group", "title", "text", "group_title", "opposite", "pair"} ya da boş sözlük.
func crisis_data(crisis_type: String) -> Dictionary:
	if not CRISES.has(crisis_type):
		return {}
	return L.tr_dict(_with_group_info(CRISES[crisis_type]))

## Süren siyasi krizin verisi (eski kayıtların "gundem_<grup>" türü de olur).
func agenda_data(agenda_type: String) -> Dictionary:
	if CRISES.has(agenda_type):
		return L.tr_dict(_with_group_info(CRISES[agenda_type]))
	if not AGENDAS.has(agenda_type):
		return {}
	return L.tr_dict(_with_group_info(AGENDAS[agenda_type]))

func _with_group_info(source: Dictionary) -> Dictionary:
	var data: Dictionary = source.duplicate()
	var group := String(data["group"])
	data["group_title"] = VoterGroups.title(group)
	data["opposite"] = VoterGroups.opposite(group)
	data["pair"] = VoterGroups.pair_of(group)
	return data

## Gündemde yasa sunulabilecek iki grup (gündemin çifti).
func agenda_groups(agenda_type: String) -> Array:
	var data := agenda_data(agenda_type)
	if data.is_empty():
		return []
	return (VoterGroups.PAIRS[data["pair"]] as Array).duplicate()

## Gündemin ödülünü anlatan kısa metin (0.0.182: yasa her grup için serbest).
func agenda_effect_text(agenda_type: String) -> String:
	var data := agenda_data(agenda_type)
	if data.is_empty():
		return ""
	return L.t("%s için yasa çok daha etkili") % data["group_title"]

func is_censure_card(card_type: String) -> bool:
	return card_type == CENSURE_CARD_TYPE

## Yasa hamlesinin türü: "law:isci".
func law_type(group: String) -> String:
	return LAW_PREFIX + group

func is_law_card(card_type: String) -> bool:
	return not law_data(card_type).is_empty() or is_tax_law(card_type)

func tax_law_type(level: int) -> String:
	return TAX_PREFIX + Economy.tax_id(level)

func is_tax_law(card_type: String) -> bool:
	return tax_law_level(card_type) != -1

## Vergi yasasının getireceği kademe (-1: vergi yasası değil).
func tax_law_level(card_type: String) -> int:
	if not card_type.begins_with(TAX_PREFIX):
		return -1
	return Economy.tax_level_of_id(card_type.substr(TAX_PREFIX.length()))

## {"group", "title", "group_title", "opposite", "problem"} ya da (yasa değilse) boş sözlük.
func law_data(card_type: String) -> Dictionary:
	if not card_type.begins_with(LAW_PREFIX):
		return {}
	var group := card_type.substr(LAW_PREFIX.length())
	if not VoterGroups.is_group(group):
		return {}
	var info := VoterGroups.data(group)
	return {"group": group, "title": String(info["law_title"]), "group_title": VoterGroups.title(group),
		"opposite": VoterGroups.opposite(group), "problem": String(info["law_problem"])}

## weights: card_type -> ağırlık (>0). Ağırlıkla orantılı rastgele seçim.
func weighted_pick(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for card_type in weights.keys():
		total += maxf(0.0, float(weights[card_type]))
	if total <= 0.0:
		return MITING_CARD_TYPE
	var roll := rng.randf() * total
	for card_type in weights.keys():
		roll -= maxf(0.0, float(weights[card_type]))
		if roll <= 0.0:
			return card_type
	return weights.keys().back()

## Kartın görselinin üstüne yazılan kısa başlık (her kartta).
func card_short_title(card_type: String) -> String:
	match card_type:
		"populizm":
			return L.t("POPÜLİZM\nBONUSU")
		"bagis_kampanyasi":
			return L.t("BAĞIŞ\nKAMPANYASI")
		"para_cezasi":
			return L.t("PARA\nCEZASI")
		"parti_ici_karisiklik":
			return L.t("PARTİ İÇİ\nKARIŞIKLIK")
		"anket":
			return L.t("ANKET")
		"isyan":
			return L.t("İÇ\nKARIŞIKLIK")
		"erken_secim":
			return L.t("ERKEN\nSEÇİM")
		"steal_weak":
			return L.t("VEKİL ÇALMA\nZAYIF")
		"steal_medium":
			return L.t("VEKİL ÇALMA\nORTA")
		"steal_strong":
			return L.t("VEKİL ÇALMA\nGÜÇLÜ")
	return card_title(card_type).to_upper()

func card_title(card_type: String) -> String:
	if PACKS.has(card_type):
		return L.t(PACKS[card_type]["title"])
	match card_type:
		PARTY_BARRIER: return L.t("Parti Engeli")
		EPIC_ORGANIZATION: return L.t("Destansı Teşkilat")
		ORGANIZATION_BONUS: return L.t("Teşkilat Bonusu")
		LOCAL_ORGANIZING: return L.t("Yerel Örgütlenme")
	# Grup yasalarıyla (ör. işverenlerin "Vergi İndirimi ve Yatırım Teşvik
	# Yasası") karışmasın diye BÜTÇE yasası adını taşır.
	if is_tax_law(card_type):
		return L.t("Bütçe Yasası: %s Vergi") % Economy.tax_title(tax_law_level(card_type))
	if is_law_card(card_type):
		return String(law_data(card_type)["title"])
	match card_type:
		"steal_weak":
			return L.t("Vekil Çalma")
		"steal_strong":
			return L.t("Vekil Çalma (Güçlü)")
		"kaset":
			return L.t("Kaset / İtibar Suikastı")
		"isyan":
			return L.t("İç Karışıklık")
		"para_cezasi":
			return L.t("Para Cezası")
		"parti_ici_karisiklik":
			return L.t("Parti İçi Karışıklık")
		"anket":
			return L.t("Anket")
		"gensoru":
			return L.t("Gensoru")
		"miting":
			return L.t("Miting")
		"yatirim":
			return L.t("Yatırım")
		"karalama":
			return L.t("Karalama")
		"populizm":
			return L.t("Popülizm Bonusu")
		"bagis_kampanyasi":
			return L.t("Bağış Kampanyası")
		"erken_secim":
			return L.t("Erken Seçim")
	return card_type

## Yasanın hedef grubu: "İşçiler ve Sendikalar".
func law_direction_text(card_type: String) -> String:
	if is_tax_law(card_type):
		return L.t("vergi %s") % Economy.tax_title(tax_law_level(card_type))
	var law := law_data(card_type)
	if law.is_empty():
		return ""
	return String(law["group_title"])

## Yasanın kabul / ret etkisini anlatan kısa metin (büyüklükler gerçek
## kurallardan, nitel dille).
func law_description(card_type: String) -> String:
	var law := law_data(card_type)
	if law.is_empty():
		return ""
	var group := String(law["group"])
	var backlash := float(VoterGroups.data(group).get("law_backlash", 0.4))
	return L.t("Sorun: %s.\nKabul edilirse %s arasında %s, %s arasında %s. Reddedilse de vaat olarak küçük bir kazanç kalır.") % [
		law["problem"], law["group_title"], EffectWords.change(PublicOpinion.LAW_GROUP_GAIN_PASSED, "group"),
		VoterGroups.title(String(law["opposite"])), EffectWords.change(-PublicOpinion.LAW_GROUP_GAIN_PASSED * backlash, "group")]

## Karta dokununca gösterilen açıklama (kısa ve somut). Kartların fiyatı yok.
func card_description(card_type: String) -> String:
	if PACKS.has(card_type):
		return L.t("En fazla %d kart") % (PACKS[card_type]["slots"].size() + 1)
	return _card_effect_text(card_type)

## Kartın ETKİSİ: ne olur, ne kadar güçlü (nitel), kritik kısıt. Kesin
## formüller kartta yazmaz; büyüklükler EffectWords ile sözcüğe çevrilir.
func _card_effect_text(card_type: String) -> String:
	match card_type:
		PARTY_BARRIER: return L.t("Seçilen rakip parti bir sonraki seçime katılamaz ve seçim yardımı alamaz.")
		EPIC_ORGANIZATION: return L.t("Bir teşkilatını 2. seviyeden 3. seviyeye çıkar. Bu ilde eşit parti payın korunur, oy kazancın artar ve teşkilat her tur +8,5 milyon getirir.")
		ORGANIZATION_BONUS: return L.t("Teşkilatın olmayan en fazla üç rastgele ilde ücretsiz teşkilat kur.")
		LOCAL_ORGANIZING: return L.t("Rastgele bir ilde rastgele hedef gruplarla ücretsiz küçük miting yap.")
		REBELLION_CARD_TYPE: return L.t("Rakip oy kaybeder. Vekillerinin bir kısmı, seçmen yakınlığına göre diğer partilere dağılır.")
	if is_law_card(card_type):
		return law_description(card_type)
	if needs_target(card_type):
		var cost_line := L.t("Bedeli: biraz seçmen kaybedersin.") if card_type == STEAL_STRONG_CARD_TYPE \
			else L.t("Çalınan parti mağduriyetten biraz destek kazanır.")
		return L.t("Seçtiğin partiden vekil çal: hitap ettiğiniz seçmen grupları ne kadar benzerse o kadar çok.\n%s\nSeç, sonra soldaki bir partiye tıkla.") % cost_line
	match card_type:
		REPUTATION_CARD_TYPE:
			return L.t("Seçtiğin partinin itibarını sarsan bir kaset sızar: %s ve parti içi karışıklık.\nSeç, sonra soldaki bir partiye tıkla.") % \
				EffectWords.change(-PublicOpinion.REPUTATION_NATIONAL_DAMAGE)
		PENALTY_CARD_TYPE:
			return L.t("OLUMSUZ, ANINDA ETKİ: para cezası. Parti kasandaki paranın beşte biri hemen silinir.")
		SELF_TURMOIL_CARD_TYPE:
			return L.t("OLUMSUZ, ANINDA ETKİ: kendi partinde iç karışıklık çıkar; ulusal desteğin düşer, karışıklık birikirse parti bölünebilir.")
		POLL_CARD_TYPE:
			return L.t("Ülke geneli anket: kullandığın an partilerin oy oranlarını yalnız sen görürsün; partilere dokunup \"Son anket\"e bak. Seçime kadar kalır.\nSeçmek için dokun, tekrar dokun: kullan.")
		EARLY_ELECTION_CARD_TYPE:
			return L.t("Meclise erken seçim önerisi sunarsın; kabul edilirse dönem sonunda sandığa gidilir.\nSeçmek için dokun, tekrar dokun: kullan.")
		CENSURE_CARD_TYPE:
			return L.t("Hükümeti düşürmek için gensoru ver.\nSeçmek için dokun, tekrar dokun: kullan.")
		MITING_CARD_TYPE:
			return L.t("Seçtiğin ilde hedef seçmen gruplarından seçmen kazanırsın; partin bu gruplara yaklaşır.")
		INVEST_CARD_TYPE:
			return L.t("Hükümet: seçtiğin ile devlet hazinesinden %s yatırım. İldeki bütün gruplardan seçmen kazanırsın.") % \
				Economy.money_full(Economy.INVEST_COST)
		PROPAGANDA_CARD_TYPE:
			return L.t("SAKLANABİLİR: miting hazırlarken kullanılır. Mitingin yapıldığı ilde seçtiğin partiyi karalarsın: ona eksi, sana artı. İlde güçlü olan partiye az işler; ayrı miting hakkı harcamaz, bedeli yok.")
		POPULISM_CARD_TYPE:
			return L.t("Kullandığın an başlar: bu dönem boyunca hamlelerin çok daha etkili, kötü sonuçlar hafifler.")
		FUNDS_BONUS_CARD_TYPE:
			return L.t("ANINDA ETKİ: bağış kampanyası, kasana hemen %s girer.") % GameRules.cost_text(GameRules.FUNDS_BONUS_AMOUNT)
	return ""
