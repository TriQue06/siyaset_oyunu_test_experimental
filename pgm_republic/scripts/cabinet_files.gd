class_name CabinetFiles
extends RefCounted
## KABİNE: BAKAN DOSYALARI (0.0.373; konseptler/kabine_bakan_dosyalari.html).
##
## Her toplantıda dokuz bakanlıktan sıradaki ÜÇÜ (ROTATION, 3 + 3 + 3, sonra
## başa döner) birer proje dosyası getirir; dosya o bakanlığın dört dosyasından
## rastgele seçilir. Dosyaları BAKANLIĞI TUTAN PARTİ imzalar ya da reddeder;
## başbakan (başkan) koalisyonda ortağın imzaladığı bir dosyayı toplantı başına
## bir kez veto edebilir. Süre dolunca karar verilmemiş dosyalar reddedilir.
##   - İmza: bedel devlet hazinesinden düşer; etki bakanın partisine tam,
##     diğer hükümet ortaklarına FILE_PARTNER_SHARE oranında.
##   - Ret (süre dolması dahil): dosyanın kazandıracağı grupların yarısı
##     REDDEDEN partiden gider (veto edilirse başbakanın partisinden).
## Saf veri ve hesaplar; durum CardManager.cabinet'te.

## Bakanlıkların dosya getirme sırası (her toplantıda sıradaki üçü).
const ROTATION := [
	"ministry_interior", "ministry_finance", "ministry_education",
	"ministry_health", "ministry_labor", "ministry_agriculture",
	"ministry_justice", "ministry_foreign", "ministry_defense",
]
const PER_MEETING := 3

## Etki basamağı başına grup etkisi (CardManager._vb_national_group puanı).
const FILE_LEVEL := 3.0
## Hükümet ortağının, başka partinin bakanlığından gelen dosyadaki payı.
const FILE_PARTNER_SHARE := 0.3
## Reddedilen dosyanın kazandıracağı etkinin kaybedilen oranı.
const REJECT_LOSS := 0.5
## Veto: hükümet onayına yazılan olay puanı.
const VETO_APPROVAL := -3.0

## Her bakanlığın dört dosyası. fx: grup -> basamak (+ kazanç, − kayıp).
## cost: milyon ¤ (devlet hazinesi).
const FILES := {
	"ministry_interior": [
		{"title": "Yerel yönetimlere yetki devri", "text": "Belediyeler kendi bütçesini yönetir. Merkezi devleti savunanlar tepkili.", "cost": 30, "fx": {"ozerkci": 2, "ilerici": 1, "milliyetci": -1}},
		{"title": "Sınır güvenliğine ek bütçe", "text": "Yeni karakollar ve gözetleme kuleleri. Bütçe yerel yönetimlerden kesiliyor.", "cost": 70, "fx": {"milliyetci": 2, "emekli": 1, "ozerkci": -1}},
		{"title": "Mahalle polisi uygulaması", "text": "Her mahalleye tanıdık bir polis. Yaşlılar güvende hisseder, gençler sık kimlik sorulmasından yakınır.", "cost": 50, "fx": {"emekli": 2, "dindar": 1, "genc": -1}},
		{"title": "Gösteri yürüyüşlerine kolaylık", "text": "Toplantı ve gösteri izinleri hızlanır. Milliyetçi kesim düzenin bozulacağını söylüyor.", "cost": 20, "fx": {"genc": 2, "ilerici": 1, "milliyetci": -1}},
	],
	"ministry_finance": [
		{"title": "Küçük esnafa vergi indirimi", "text": "Bakkal, berber, terzi: küçük işletmelerin vergi yükü hafifler.", "cost": 70, "fx": {"isveren": 2, "isci": 1}},
		{"title": "Emekli maaşlarına ek artış", "text": "Enflasyonun üstünde zam. Gençler kendilerine pay kalmadığını söylüyor.", "cost": 90, "fx": {"emekli": 3, "genc": -1}},
		{"title": "Yatırım teşvik paketi", "text": "Fabrika kuranlara arsa ve vergi desteği. Sendikalar ücretlerin baskılandığını söylüyor.", "cost": 60, "fx": {"isveren": 2, "milliyetci": 1, "isci": -1}},
		{"title": "Asgari ücretten vergi kaldırma", "text": "Asgari ücretli net maaşın tamamını alır. İşveren örgütleri açığı kimin kapatacağını soruyor.", "cost": 80, "fx": {"isci": 3, "isveren": -1}},
	],
	"ministry_education": [
		{"title": "Okullarda ücretsiz öğle yemeği", "text": "Bütün ilkokullarda. Çalışan aileler rahatlar; işveren vergi yükünden şikâyetçi.", "cost": 70, "fx": {"isci": 2, "genc": 1, "isveren": -1}},
		{"title": "Din kültürü derslerinin artırılması", "text": "Haftalık ders saati ikiye çıkar. Laik kesim müfredatın değiştiğini söylüyor.", "cost": 20, "fx": {"dindar": 2, "milliyetci": 1, "ilerici": -1}},
		{"title": "Üniversitelere ücretsiz yurt", "text": "Her öğrenciye yurt yatağı. Emekliler bütçenin kendilerinden kısıldığını düşünüyor.", "cost": 80, "fx": {"genc": 3, "emekli": -1}},
		{"title": "Meslek liselerine staj desteği", "text": "Öğrenciler fabrikada çalışarak öğrenir, maaşın bir kısmını devlet öder.", "cost": 50, "fx": {"isveren": 1, "genc": 1, "isci": 1}},
	],
	"ministry_health": [
		{"title": "Yeni şehir hastaneleri", "text": "Büyük şehirlere yüzlerce yataklı hastaneler. Yaşlılar ve çalışanlar memnun.", "cost": 90, "fx": {"emekli": 2, "isci": 1}},
		{"title": "İlaç katkı payının kaldırılması", "text": "Eczanede ilaç parası ödenmez. İlaç firmaları zarardan yakınıyor.", "cost": 60, "fx": {"emekli": 2, "isci": 1, "isveren": -1}},
		{"title": "Aile hekimliğine ek bütçe", "text": "Köy ve kasabalardaki sağlık ocakları güçlenir.", "cost": 50, "fx": {"emekli": 1, "dindar": 1, "ozerkci": 1}},
		{"title": "Gençlere ücretsiz ruh sağlığı desteği", "text": "Üniversitelerde ve gençlik merkezlerinde ücretsiz danışmanlık.", "cost": 40, "fx": {"genc": 2, "ilerici": 1}},
	],
	"ministry_labor": [
		{"title": "Asgari ücrete ara zam", "text": "Yıl ortasında ek zam. Maliyeti işveren üstlenir.", "cost": 20, "fx": {"isci": 3, "isveren": -2}},
		{"title": "Emeklilikte yaşa takılanlara düzenleme", "text": "Milyonlarca kişi erken emekli olur. Gençler sistemin yükünün kendilerine kaldığını söylüyor.", "cost": 90, "fx": {"emekli": 3, "genc": -1}},
		{"title": "Esnek çalışma modeli", "text": "Yarı zamanlı ve uzaktan çalışma kolaylaşır. Sendikalar güvencenin azaldığını söylüyor.", "cost": 10, "fx": {"isveren": 2, "genc": 1, "isci": -1}},
		{"title": "Genç istihdamına prim desteği", "text": "İlk işini bulan gencin sigorta primini bir yıl devlet öder.", "cost": 60, "fx": {"genc": 2, "isveren": 1}},
	],
	"ministry_agriculture": [
		{"title": "Çiftçiye mazot desteği", "text": "Ekim döneminde litre başına destek. Kırsal illerde güçlü etki.", "cost": 60, "fx": {"dindar": 1, "milliyetci": 1, "ozerkci": 1}},
		{"title": "Organik tarım ve iklim fonu", "text": "Kimyasal gübreyi bırakan üreticiye hibe. Büyük tarım şirketleri tepkili.", "cost": 50, "fx": {"ilerici": 2, "genc": 1, "isveren": -1}},
		{"title": "Taban fiyatlarının artırılması", "text": "Buğday ve fındıkta devlet alım fiyatı yükselir. Gıda sanayicileri maliyetten yakınıyor.", "cost": 70, "fx": {"dindar": 2, "isci": 1, "isveren": -1}},
		{"title": "Kooperatiflere düşük faizli kredi", "text": "Köy ve üretici kooperatifleri ucuz krediyle büyür.", "cost": 40, "fx": {"ozerkci": 2, "isci": 1}},
	],
	"ministry_justice": [
		{"title": "Yargı reformu paketi", "text": "Tutukluluk süreleri kısalır, ifade özgürlüğü genişler. Milliyetçiler güvenliğin zayıfladığını söylüyor.", "cost": 30, "fx": {"ilerici": 2, "ozerkci": 1, "milliyetci": -1}},
		{"title": "Cezaların ağırlaştırılması", "text": "Ağır suçlarda indirim kalkar. İnsan hakları örgütleri tepkili.", "cost": 30, "fx": {"milliyetci": 2, "dindar": 1, "ilerici": -1}},
		{"title": "Kadına şiddete karşı özel mahkemeler", "text": "Her ilde uzman mahkeme ve hızlı koruma kararı.", "cost": 40, "fx": {"ilerici": 2, "genc": 1}},
		{"title": "Ticari davalarda arabuluculuk", "text": "Şirket davaları aylar yerine haftalarda biter. İşçi davaları da arabulucuya gider.", "cost": 20, "fx": {"isveren": 2, "isci": -1}},
	],
	"ministry_foreign": [
		{"title": "Komşu ülkelerle serbest ticaret", "text": "Gümrükler kalkar, ihracat artar. Milliyetçiler yerli üreticinin zarar göreceğini söylüyor.", "cost": 30, "fx": {"isveren": 2, "ozerkci": 1, "milliyetci": -1}},
		{"title": "Yurt dışındaki vatandaşlara konsolosluk ağı", "text": "Yeni konsolosluklar ve hızlı pasaport işlemleri.", "cost": 40, "fx": {"milliyetci": 1, "emekli": 1, "dindar": 1}},
		{"title": "Öğrenci değişim programı", "text": "Her yıl binlerce öğrenci yurt dışında okur. Muhafazakâr kesim kültürel etkiden çekiniyor.", "cost": 50, "fx": {"genc": 2, "ilerici": 1, "dindar": -1}},
		{"title": "Kutsal topraklara hac kolaylığı", "text": "Hac ve umre için devlet destekli ucuz seyahat.", "cost": 40, "fx": {"dindar": 2, "emekli": 1, "ilerici": -1}},
	],
	"ministry_defense": [
		{"title": "Yerli savunma sanayii projesi", "text": "Yerli tank ve insansız hava aracı üretimi. Barış yanlıları bütçenin silaha gitmesine karşı.", "cost": 90, "fx": {"milliyetci": 2, "isveren": 1, "ilerici": -1}},
		{"title": "Bedelli askerlik düzenlemesi", "text": "Ücret karşılığında kısa askerlik. Milliyetçiler eşitliğin bozulduğunu söylüyor.", "cost": 10, "fx": {"genc": 2, "isveren": 1, "milliyetci": -1}},
		{"title": "Şehit ve gazi ailelerine destek", "text": "Maaş, konut ve iş önceliği.", "cost": 50, "fx": {"milliyetci": 2, "dindar": 1}},
		{"title": "Askerlik süresinin kısaltılması", "text": "Zorunlu askerlik altı aya iner. Ordu çevreleri tepkili.", "cost": 30, "fx": {"genc": 2, "ilerici": 1, "milliyetci": -1}},
	],
}

static func file_data(ministry: String, index: int) -> Dictionary:
	var list: Array = FILES.get(ministry, [])
	if index < 0 or index >= list.size():
		return {}
	return list[index]

static func cost_of(ministry: String, index: int) -> float:
	return float(file_data(ministry, index).get("cost", 0))

## İmza etkisi: grup -> puan (mult: bakanın partisi 1, ortak FILE_PARTNER_SHARE).
static func sign_effects(ministry: String, index: int, mult: float = 1.0) -> Dictionary:
	var out := {}
	var fx: Dictionary = file_data(ministry, index).get("fx", {})
	for group in fx.keys():
		out[String(group)] = float(fx[group]) * FILE_LEVEL * mult
	return out

## Ret kaybı: kazandıracağı grupların REJECT_LOSS oranı, eksi olarak.
static func reject_effects(ministry: String, index: int) -> Dictionary:
	var out := {}
	var fx: Dictionary = file_data(ministry, index).get("fx", {})
	for group in fx.keys():
		if int(fx[group]) > 0:
			out[String(group)] = -float(fx[group]) * FILE_LEVEL * REJECT_LOSS
	return out

## Bir toplantının bakanlıkları (cursor: ROTATION içindeki başlangıç).
static func ministries_at(cursor: int) -> Array:
	var out: Array = []
	for i in PER_MEETING:
		out.append(ROTATION[(cursor + i) % ROTATION.size()])
	return out

## Dosyanın partiye değeri (bot kararları): grup yakınlığıyla ağırlıklı toplam.
static func value_for(pid: int, effects: Dictionary) -> float:
	var affinity := PartyManager.groups_of(pid)
	var value := 0.0
	for group in effects.keys():
		var w := 0.5 + clampf(float(affinity.get(group, 0.0)) / 20.0, 0.0, 2.5)
		value += float(effects[group]) * w
	return value
