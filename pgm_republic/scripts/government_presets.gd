extends Node
## Autoload. Hükümet görevlerinin (koltukların) katalogu ve puan değerleri.
##
## Toplam 11 görev: 1 başbakanlık, 1 başbakan yardımcılığı, 9 bakanlık
## (0.0.336: Tarım; 0.0.373: Çalışma ve Sosyal Güvenlik Bakanlığı eklendi).
## Hükümetin BAŞI başbakanlıktır — birinci parti başbakanlığı ortağına
## verirse, ANA İKTİDAR PARTİSİ o ortak sayılır (bkz.
## GovernmentManager.main_gov_peer_id).

const POST_PM := "pm"
const POST_DEPUTY_PM := "deputy_pm"

## MAKAM PUANLARI (0.0.300): bakanlık 1, yardımcılık 2, başbakanlık 3; geçen
## yasa 5 puan (GameRules.LAW_PASS_SCORE).
const PM_POINTS := 3
const DEPUTY_PM_POINTS := 2
const MINISTRY_POINTS := 1

## Koalisyondan çekilmenin PUAN cezası yok: etki sadece ulusal puanda
## (bkz. PublicOpinion.WITHDRAW_NATIONAL_*).
## Ortağı çekildiği için TEK BAŞINA kalan ana iktidar partisi gensoruyla
## düşerse: çok daha büyük puan cezası.
const ABANDONED_FALL_PENALTY := 8

## Sıra ÖNEMLİ: hükümet kurma ekranında bu sırayla listelenir.
const POSTS: Array[Dictionary] = [
	{"id": POST_PM, "title": "Başbakanlık", "points": PM_POINTS},
	{"id": POST_DEPUTY_PM, "title": "Başbakan Yardımcılığı", "points": DEPUTY_PM_POINTS},
	{"id": "ministry_interior", "title": "İçişleri Bakanlığı", "points": MINISTRY_POINTS},
	{"id": "ministry_foreign", "title": "Dışişleri Bakanlığı", "points": MINISTRY_POINTS},
	{"id": "ministry_finance", "title": "Maliye Bakanlığı", "points": MINISTRY_POINTS},
	{"id": "ministry_justice", "title": "Adalet Bakanlığı", "points": MINISTRY_POINTS},
	{"id": "ministry_education", "title": "Milli Eğitim Bakanlığı", "points": MINISTRY_POINTS},
	{"id": "ministry_health", "title": "Sağlık Bakanlığı", "points": MINISTRY_POINTS},
	{"id": "ministry_defense", "title": "Milli Savunma Bakanlığı", "points": MINISTRY_POINTS},
	{"id": "ministry_agriculture", "title": "Tarım Bakanlığı", "points": MINISTRY_POINTS},
	{"id": "ministry_labor", "title": "Çalışma ve Sosyal Güvenlik Bakanlığı", "points": MINISTRY_POINTS},
]

func post_ids() -> Array:
	var ids: Array = []
	for post in POSTS:
		ids.append(post["id"])
	return ids

func post_title(post_id: String) -> String:
	if get_node("/root/CardManager").president != -1 and post_id == POST_PM:
		return L.t("Başkan")
	if get_node("/root/CardManager").president != -1 and post_id == POST_DEPUTY_PM:
		return L.t("Başkan yardımcısı")
	for post in POSTS:
		if post["id"] == post_id:
			return L.t(post["title"])
	return post_id

func post_points(post_id: String) -> int:
	for post in POSTS:
		if post["id"] == post_id:
			return int(post["points"])
	return 0

func is_valid_post(post_id: String) -> bool:
	for post in POSTS:
		if post["id"] == post_id:
			return true
	return false
