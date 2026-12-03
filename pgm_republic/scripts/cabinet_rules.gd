class_name CabinetRules
extends RefCounted
## KABİNE TOPLANTISI KURALLARI (0.0.360) — saf fonksiyonlar, durum CardManager'da.
##
## Her tur başında hükümet ortakları, hükümetteki her koltuk (başbakanlık ve
## yardımcılık dahil, hepsi 1 koltuk) için CABINET_POINTS_PER_SEAT puanı seçmen
## gruplarına BİRBİRİNDEN HABERSİZ dağıtır. Sonra dört eksen açılır; her eksende
## iki uca giden toplam puanlar A ve B ise kararlılık = |A − B| / (A + B):
##   - NET YÖN (tek uç) / AZ ZITLIK (kararlılık > 1/3): puan verilen uç çok oy
##     getirir (her parti kendi puanı kadar + hükümetin net farkından ortak pay),
##     karşı uçtan bir miktar kaybedilir; net sonuç kazançtır.
##   - KARARSIZLIK (kararlılık <= 1/3): eksenin İKİ ucundan da oy kaybı; verilen
##     puanlar boşa gider.
## Sayılar PublicOpinion.CABINET_* sabitlerinde.

const KIND_NONE := "none"
const KIND_CLEAR := "clear"
const KIND_MILD := "mild"
const KIND_SPLIT := "split"

static func kind_of(pa: int, pb: int) -> String:
	var total := pa + pb
	if total <= 0:
		return KIND_NONE
	if pa == 0 or pb == 0:
		return KIND_CLEAR
	var decisiveness := absf(float(pa - pb)) / float(total)
	return KIND_MILD if decisiveness > PublicOpinion.CABINET_SPLIT_BAND else KIND_SPLIT

## Bir partinin dağıtımını kurala uydurur: geçersiz grup ve eksi değer atılır,
## bütçeyi aşan kısım kırpılır, artan puan en çok puan verilen gruba (hiç yoksa
## fallback grubuna) eklenir. Dönen toplam her zaman budget'tır.
static func normalize(picks: Dictionary, budget: int, fallback: String) -> Dictionary:
	var clean := {}
	var used := 0
	for group in VoterGroups.GROUP_IDS:
		var n := clampi(int(picks.get(group, 0)), 0, budget - used)
		if n > 0:
			clean[group] = n
			used += n
	if used < budget:
		var best := fallback
		var best_n := -1
		for group in clean.keys():
			if int(clean[group]) > best_n:
				best_n = int(clean[group])
				best = String(group)
		if best != "":
			clean[best] = int(clean.get(best, 0)) + budget - used
	return clean

## Toplantı sonucu. picks: parti -> {grup: puan}. Dönen:
## {"axes": [{"pair", "a", "b", "pa", "pb", "kind", "winner", "by": {parti: [a, b]}}],
##  "effects": {parti: {grup: grup etkisi (+/−)}}}
static func resolve(picks: Dictionary) -> Dictionary:
	var parties: Array = picks.keys()
	parties.sort()
	var n := float(maxi(1, parties.size()))
	var gain := PublicOpinion.CABINET_POINT_GAIN
	var effects := {}
	for pid in parties:
		effects[pid] = {}
	var axes: Array = []
	for pair in VoterGroups.PAIR_IDS:
		var a := String(VoterGroups.PAIRS[pair][0])
		var b := String(VoterGroups.PAIRS[pair][1])
		var by := {}
		var pa := 0
		var pb := 0
		for pid in parties:
			var own: Dictionary = picks[pid]
			var xa := int(own.get(a, 0))
			var xb := int(own.get(b, 0))
			if xa > 0 or xb > 0:
				by[pid] = [xa, xb]
			pa += xa
			pb += xb
		var kind := kind_of(pa, pb)
		var winner := ""
		if kind == KIND_CLEAR or kind == KIND_MILD:
			winner = a if pa > pb else b
			var loser := b if winner == a else a
			var margin := float(absi(pa - pb))
			for pid in parties:
				var own: Dictionary = picks[pid]
				var mine_w := float(own.get(winner, 0))
				var mine_l := float(own.get(loser, 0))
				_add(effects[pid], winner, gain * mine_w + PublicOpinion.CABINET_SHARED * gain * margin / n)
				_add(effects[pid], loser, PublicOpinion.CABINET_DISSENT_GAIN * gain * mine_l
					- PublicOpinion.CABINET_BACKLASH * gain * margin / n)
		elif kind == KIND_SPLIT:
			var loss := PublicOpinion.CABINET_SPLIT_LOSS * gain * float(pa + pb) / n * 0.5
			for pid in parties:
				_add(effects[pid], a, -loss)
				_add(effects[pid], b, -loss)
		axes.append({"pair": pair, "a": a, "b": b, "pa": pa, "pb": pb, "kind": kind, "winner": winner, "by": by})
	return {"axes": axes, "effects": effects}

static func _add(target: Dictionary, group: String, amount: float) -> void:
	if is_zero_approx(amount):
		return
	target[group] = float(target.get(group, 0.0)) + amount

## Kararsız eksen sayısı (tutanak ve log için).
static func split_count(result: Dictionary) -> int:
	var count := 0
	for axis in result.get("axes", []):
		if String(axis["kind"]) == KIND_SPLIT:
			count += 1
	return count
