extends Node
## Autoload. Hükümet görevlerinin (koltukların) katalogu ve puan değerleri.
##
## Dağıtılan 10 görev: 1 başbakanlık, 9 bakanlık (0.0.336: Tarım; 0.0.373:
## Çalışma ve Sosyal Güvenlik Bakanlığı eklendi).
## BAŞBAKAN YARDIMCILIĞI (0.0.374) seçilmez: başbakanlık partisi dışındaki her
## koalisyon ortağı otomatik alır. Hükümet sözlüğünde "deputy_pm:<parti>"
## anahtarıyla durur (bkz. with_deputies); puanı ve hazine payı buna göre.
## Hükümetin BAŞI başbakanlıktır — birinci parti başbakanlığı ortağına
## verirse, ANA İKTİDAR PARTİSİ o ortak sayılır (bkz.
## GovernmentManager.main_gov_peer_id).

const POST_PM := "pm"
const POST_DEPUTY_PM := "deputy_pm"

## MAKAM PUANLARI: bakanlık 1, ortaklık (başbakan yardımcılığı) 2, başbakanlık 3.
## 0.0.374'ten beri HER TUR BAŞINDA puan tablosuna yazılır (bkz.
## GovernmentManager.award_round_scores); geçen yasa 5 puan (GameRules.LAW_PASS_SCORE).
const PM_POINTS := 3
## Başkanlık sisteminde başkanın makam puanı (0.0.380).
const PRESIDENT_POINTS := 4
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

## Ortağın başbakan yardımcılığı anahtarı.
static func deputy_key(pid: int) -> String:
	return "%s:%d" % [POST_DEPUTY_PM, pid]

## Başbakan yardımcılığı mı? (eski kayıtlardaki tek "deputy_pm" anahtarı dahil)
static func is_deputy(post_id: String) -> bool:
	return post_id == POST_DEPUTY_PM or post_id.begins_with(POST_DEPUTY_PM + ":")

## Görev dağılımına ortakların başbakan yardımcılıklarını yazar: eski
## yardımcılıklar silinir, başbakanlığı tutan parti dışındaki her ortağa (görevi
## olan ya da önceden yardımcı olan) bir yardımcılık verilir.
static func with_deputies(assignments: Dictionary) -> Dictionary:
	var out := {}
	var partners: Array = []
	for post_id in assignments.keys():
		var pid := int(assignments[post_id])
		if pid != -1 and not partners.has(pid):
			partners.append(pid)
		if not is_deputy(String(post_id)):
			out[post_id] = pid
	var head := int(out.get(POST_PM, -1))
	for pid in partners:
		if int(pid) != head and head != -1:
			out[deputy_key(int(pid))] = int(pid)
	return out

## Koalisyonun toplam makam puanı (ortak sayısıyla birlikte).
static func total_points(partner_count: int, presidential: bool = false) -> int:
	var total := partner_count * DEPUTY_PM_POINTS
	for post in POSTS:
		total += int(post["points"])
	if presidential:
		total += PRESIDENT_POINTS - PM_POINTS
	return total

func post_title(post_id: String) -> String:
	if get_node("/root/CardManager").president != -1 and post_id == POST_PM:
		return L.t("Başkan")
	if is_deputy(post_id):
		return L.t("Başkan yardımcısı") if get_node("/root/CardManager").president != -1 else L.t("Başbakan Yardımcılığı")
	for post in POSTS:
		if post["id"] == post_id:
			return L.t(post["title"])
	return post_id

func post_points(post_id: String) -> int:
	if is_deputy(post_id):
		return DEPUTY_PM_POINTS
	if post_id == POST_PM and get_node("/root/CardManager").president != -1:
		return PRESIDENT_POINTS
	for post in POSTS:
		if post["id"] == post_id:
			return int(post["points"])
	return 0

func is_valid_post(post_id: String) -> bool:
	if is_deputy(post_id):
		return true
	for post in POSTS:
		if post["id"] == post_id:
			return true
	return false
