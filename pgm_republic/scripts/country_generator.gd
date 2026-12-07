class_name CountryGenerator
extends RefCounted
## ÜLKE ÜRETİCİSİ (0.0.261): gerçek bir ülke haritası gibi, birbirine yapboz
## gibi oturan, şekli serbest iller.
##
## YÖNTEM (Azgaar tarzı):
##   1. Harita binlerce küçük hücreye bölünür: sarsılmış ızgara noktaları ve
##      onların Voronoi hücreleri (Delaunay üçgenlemesinin çevrel merkezleri).
##   2. Kara: gürültü (fbm) + eliptik düşüş + birkaç yarımada tümseği + ince
##      kıyı gürültüsü; eşik, karanın payı LAND_FRACTION olacak şekilde seçilir.
##      Küçük adacıklar en yakın ile bağlanır, büyük adalar kendi ilidir; iç
##      kesimlere birkaç GÖL oyulur.
##   3. İller: tohumlar bir YOĞUNLUK alanına göre dağılır (kıyıda ve haritanın
##      bir yakasında sık: küçük iller; içerde ve öbür yakada seyrek: büyük
##      iller). Çok kaynaklı Dijkstra ile
##      büyürler; kenar maliyeti "sırt" ve "arazi" gürültüsüyle değişir:
##      sınırlar doğal çizgilere oturur, iller vadiler boyunca uzar.
##   4. Çizim (geometry, 0.0.387): her il kendi merkezinden büyüyen düz
##      kenarlı bir hücredir; kıyı illerin dış kenarlarından oluşur (küçük il
##      beşgen, büyük il altıgen; bkz. _cellmap).
##
## AĞDA GİDEN VERİ: noktalar (0,01'e yuvarlanmış), her noktanın ili (-1 deniz)
## ve il listesi. Üçgenleme ve yumuşatma herkesin cihazında aynı girdiden,
## aynı sonuçla yeniden hesaplanır (bkz. geometry).

const KIND := "country"
const WIDTH := 900.0
const HEIGHT := 410.0
## Küçük hücrelerin aralığı (harita birimi). Küçüldükçe sınırlar incelir ama
## üretim ve çizim yavaşlar.
const SPACING := 6.0
## Kenar payı: bu kadar hücre ülkeye ait olamaz (deniz çerçevesi).
const MARGIN_CELLS := 3
const LAND_FRACTION := 0.5
## Kırpılan haritada karanın çevresinde kalan deniz payı.
const CROP_PAD := SPACING * 2.5
## Varsayılan il sayısı (province_scale 1); her 0.25 ölçek adımı 15 il.
## 0.0.329: az 30, orta 45, çok 60 il. 0.0.351: az 25, orta 40, çok 55 il.
## 0.0.365: az 20, orta 35, çok 50 il.
const PROVINCES := 35
const PROVINCE_STEP := 60.0
const MIN_PROVINCE_CELLS := 20
## Bu kadar hücreden büyük ada kendi ilidir; daha küçükleri en yakın ile bağlanır.
const MIN_ISLAND_CELLS := 160
## Bundan küçük adacıklar silinir.
const MIN_ISLET_CELLS := 3
## İç kesimlere oyulan göllerin sayısı ve boyu (hücre).
const LAKES := Vector2i(1, 3)
const LAKE_CELLS := Vector2i(12, 45)
const METRO_COUNT := 5
const VOTERS_PER_SEAT := 10000

static var _generation_mutex := Mutex.new()

static func generate(seed_value: int, province_scale: float = 1.0, seat_total: int = 300) -> Dictionary:
	_generation_mutex.lock()
	var result := _generate(seed_value, province_scale, seat_total)
	_generation_mutex.unlock()
	return result

static func _generate(seed_value: int, province_scale: float = 1.0, seat_total: int = 300) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var points := _points(rng)
	var topo := topology(points)
	var land := _land(points, topo, rng)
	var open_sea := _open_sea(points, land, topo)
	# 0.0.269: her il sayısı ayarında ortalama 5 il daha az; 0.0.276: bir il daha az.
	# 0.0.279: ölçek ÇARPAN (Fazla 1.25 = daha çok il); önceden bölüyordu, ters çalışıyordu.
	# 0.0.329: az 30, orta 45, çok 60 il (ölçek 0.75 / 1.0 / 1.25).
	var count := maxi(6, int(roundf(PROVINCES + (province_scale - 1.0) * PROVINCE_STEP)))
	# Büyüme bazı illeri yutabilir: sayı tutmazsa fark kadar düzeltilmiş
	# tohumla yeniden büyütülür (en çok 5 deneme); hedefe en yakın sonuç kalır.
	var target := count
	var labels := PackedInt32Array()
	var best := -1
	for attempt in 5:
		var trial := _grow(points, topo, land, open_sea, count, rng)
		var got := _compact(trial, points)
		if best == -1 or absi(got - target) < absi(best - target):
			best = got
			labels = trial
		if got == target:
			break
		count = maxi(6, count + target - got)
	count = best
	var coastal := _coastal(labels, topo, count, open_sea)
	var population := _population(points, topo, labels, count, rng)
	var seats := ProvinceLayout.allocate_seats(population, seat_total)
	# Seçmen (oy ağırlığı) vekil sayısından bağımsız tutulur (0.0.351): il
	# vekili 0'a inse ya da anayasayla değişse de illerin seçmeni aynı kalır.
	var voters := seats if seat_total >= ProvinceLayout.MIN_SEATS * count else ProvinceLayout.allocate_seats(population, 300)
	var names := _names(points, labels, count, coastal, population, rng)
	var regions: Array = []
	for i in count:
		regions.append({"id": "b%02d" % (i + 1), "name": names[i], "seats": int(seats[i]), "coastal": bool(coastal[i]),
			"electorate": maxi(1, int(voters[i])) * VOTERS_PER_SEAT})
	# Harita karaya göre kırpılır: ülke çerçeveyi doldursun (etrafta ince deniz).
	var box := Rect2()
	var first := true
	for i in points.size():
		if labels[i] < 0:
			continue
		if first:
			box = Rect2(points[i], Vector2.ZERO)
			first = false
		else:
			box = box.expand(points[i])
	box = box.grow(CROP_PAD)
	var flat: Array = []
	var shifted := PackedVector2Array()
	for p in points:
		var q := Vector2(snappedf(p.x - box.position.x, 0.01), snappedf(p.y - box.position.y, 0.01))
		flat.append(q.x)
		flat.append(q.y)
		shifted.append(q)
	# Üçgenleme kaydırmayla değişmez: çizim (geometry) aynı haritayı yeniden
	# üçgenlemesin diye önbellek kırpılmış koordinatlara taşınır.
	var moved := topo.duplicate()
	var centers: PackedVector2Array = (topo["centers"] as PackedVector2Array).duplicate()
	for t in centers.size():
		centers[t] -= box.position
	moved["centers"] = centers
	_topo_cache_points = shifted
	_topo_cache = moved
	return {"kind": KIND, "seed": seed_value, "width": ceilf(box.size.x), "height": ceilf(box.size.y), "points": flat,
		"labels": Array(labels), "regions": regions}

# --- 1. Noktalar ve üçgenleme ------------------------------------------------------

## Sarsılmış, satırları kaydırılmış nokta dizilimi (Voronoi hücreleri
## düzensiz). Haritanın dışında da bir halka nokta vardır: kenar hücreleri kapanır.
static func _points(rng: RandomNumberGenerator) -> PackedVector2Array:
	var out := PackedVector2Array()
	var row_h := SPACING * 0.866
	var rows := int(ceil(HEIGHT / row_h)) + 4
	var cols := int(ceil(WIDTH / SPACING)) + 4
	for r in rows:
		for c in cols:
			var x := (c - 2 + (0.5 if r % 2 == 1 else 0.0)) * SPACING + rng.randf_range(-0.38, 0.38) * SPACING
			var y := (r - 2) * row_h + rng.randf_range(-0.38, 0.38) * row_h
			out.append(Vector2(snappedf(x, 0.01), snappedf(y, 0.01)))
	return out

## Delaunay üçgenlemesi ve Voronoi köşeleri.
##   tris     : PackedInt32Array (üçlüler)
##   centers  : PackedVector2Array, üçgen -> çevrel merkez (Voronoi köşesi)
##   adj      : Array[PackedInt32Array], nokta -> komşu noktalar
##   ptris    : Array[PackedInt32Array], nokta -> üçgenler (açıya göre sıralı)
##   edge_tris: Dictionary, a * n + b (a < b) -> Vector2i(t1, t2) (t2 = -1: dış kenar)
static var _topo_cache_points := PackedVector2Array()
static var _topo_cache: Dictionary = {}

static func topology(points: PackedVector2Array) -> Dictionary:
	# Aynı noktalar (üretimden hemen sonra çizim) için yeniden hesaplanmaz.
	if not _topo_cache.is_empty() and points == _topo_cache_points:
		return _topo_cache
	var topo := _topology(points)
	_topo_cache_points = points
	_topo_cache = topo
	return topo

static func _topology(points: PackedVector2Array) -> Dictionary:
	var n := points.size()
	var tris := Geometry2D.triangulate_delaunay(points)
	var tcount := tris.size() / 3
	var centers := PackedVector2Array()
	centers.resize(tcount)
	var mids := PackedVector2Array()  # üçgen ağırlık merkezleri (halka sırası)
	mids.resize(tcount)
	var adj_sets: Array = []
	var ptris: Array = []
	for i in n:
		adj_sets.append({})
		ptris.append([])
	var edge_tris := {}
	for t in tcount:
		var a := tris[t * 3]
		var b := tris[t * 3 + 1]
		var c := tris[t * 3 + 2]
		# Neredeyse çember üstündeki üçgenlerin çevrel merkezi uzağa düşer ve
		# hücreyi büker: o zaman ağırlık merkezi kullanılır.
		var mid := (points[a] + points[b] + points[c]) / 3.0
		var cc := _circumcenter(points[a], points[b], points[c])
		centers[t] = cc if cc.distance_to(mid) < SPACING * 0.75 else mid
		mids[t] = mid
		for pair in [[a, b], [b, c], [c, a]]:
			var u: int = mini(pair[0], pair[1])
			var v: int = maxi(pair[0], pair[1])
			adj_sets[u][v] = true
			adj_sets[v][u] = true
			var key := u * n + v
			if edge_tris.has(key):
				var e: Vector2i = edge_tris[key]
				edge_tris[key] = Vector2i(e.x, t)
			else:
				edge_tris[key] = Vector2i(t, -1)
		for p in [a, b, c]:
			(ptris[p] as Array).append(t)
	var adj: Array = []
	for i in n:
		adj.append(PackedInt32Array((adj_sets[i] as Dictionary).keys()))
		# Halka sırası üçgenlerin AĞIRLIK merkezinin açısıyla (çevrel merkez
		# üçgenin dışına düşebilir ve sırayı bozar; ağırlık merkezi bozmaz).
		var origin := points[i]
		var ring: Array = ptris[i]
		# Küçük halka: açılar bir kez hesaplanır, araya sokarak sıralanır.
		var angles: Array = []
		for t in ring:
			angles.append((mids[int(t)] - origin).angle())
		for x in range(1, ring.size()):
			var key_t: int = ring[x]
			var key_a: float = angles[x]
			var y := x - 1
			while y >= 0 and float(angles[y]) > key_a:
				ring[y + 1] = ring[y]
				angles[y + 1] = angles[y]
				y -= 1
			ring[y + 1] = key_t
			angles[y + 1] = key_a
		var sorted := ring
		ptris[i] = PackedInt32Array(sorted)
	return {"tris": tris, "centers": centers, "adj": adj, "ptris": ptris, "edge_tris": edge_tris, "n": n}

static func _centroid(points: PackedVector2Array, tris: PackedInt32Array, t: int) -> Vector2:
	return (points[tris[t * 3]] + points[tris[t * 3 + 1]] + points[tris[t * 3 + 2]]) / 3.0

static func _circumcenter(a: Vector2, b: Vector2, c: Vector2) -> Vector2:
	var d := 2.0 * (a.x * (b.y - c.y) + b.x * (c.y - a.y) + c.x * (a.y - b.y))
	if absf(d) < 0.000001:
		return (a + b + c) / 3.0
	var a2 := a.length_squared()
	var b2 := b.length_squared()
	var c2 := c.length_squared()
	return Vector2((a2 * (b.y - c.y) + b2 * (c.y - a.y) + c2 * (a.y - b.y)) / d,
		(a2 * (c.x - b.x) + b2 * (a.x - c.x) + c2 * (b.x - a.x)) / d)

static func _inside(p: Vector2) -> bool:
	var m := SPACING * MARGIN_CELLS
	return p.x > m and p.y > m and p.x < WIDTH - m and p.y < HEIGHT - m

# --- 2. Kara ----------------------------------------------------------------------

static func _land(points: PackedVector2Array, topo: Dictionary, rng: RandomNumberGenerator) -> PackedByteArray:
	var n := points.size()
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 6
	noise.frequency = 0.0055
	var crinkle := FastNoiseLite.new()
	crinkle.seed = rng.randi()
	crinkle.frequency = 0.045
	var warp := FastNoiseLite.new()
	warp.seed = rng.randi()
	warp.frequency = 0.004
	var center := Vector2(WIDTH * rng.randf_range(0.45, 0.55), HEIGHT * rng.randf_range(0.45, 0.55))
	var radius := Vector2(WIDTH * rng.randf_range(0.36, 0.44), HEIGHT * rng.randf_range(0.34, 0.42))
	# Yarımada ve körfez tümsekleri: kıyı çizgisini çeşitlendirir.
	var bumps: Array = []
	for k in rng.randi_range(3, 6):
		var angle := rng.randf() * TAU
		var at := center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y) * rng.randf_range(0.6, 1.05)
		bumps.append([at, rng.randf_range(40.0, 90.0), rng.randf_range(-0.45, 0.55)])
	var height := PackedFloat32Array()
	height.resize(n)
	var inside_values: Array = []
	for i in n:
		var p := points[i]
		if not _inside(p):
			height[i] = -9.0
			continue
		var q := p + Vector2(warp.get_noise_2d(p.x, p.y), warp.get_noise_2d(p.x + 913.0, p.y - 377.0)) * 60.0
		var d := ((q - center) / radius).length()
		var h := (1.0 - d) + noise.get_noise_2d(p.x, p.y) * 0.75 + crinkle.get_noise_2d(p.x, p.y) * 0.07
		for bump in bumps:
			var dist: float = (p - (bump[0] as Vector2)).length()
			h += float(bump[2]) * exp(-(dist * dist) / (2.0 * float(bump[1]) * float(bump[1])))
		# Kenara yaklaştıkça deniz: çerçeveye değen kara kalmasın.
		var edge := minf(minf(p.x, WIDTH - p.x) / WIDTH, minf(p.y, HEIGHT - p.y) / HEIGHT)
		h -= maxf(0.0, 0.09 - edge) * 6.0
		height[i] = h
		inside_values.append(h)
	inside_values.sort()
	var threshold: float = inside_values[int((1.0 - LAND_FRACTION) * (inside_values.size() - 1))]
	var land := PackedByteArray()
	land.resize(n)
	for i in n:
		land[i] = 1 if height[i] > threshold else 0
	# Adacıklar: çok küçükleri silinir (kalanlar bir ile bağlanır, bkz. _grow).
	for comp in _components(land, 1, topo):
		if (comp as Array).size() < MIN_ISLET_CELLS:
			for i in comp:
				land[i] = 0
	# Göller: dış denize bağlı olmayan su doldurulur.
	for comp in _components(land, 0, topo):
		var open := false
		for i in comp:
			if not _inside(points[i]):
				open = true
				break
		if not open:
			for i in comp:
				land[i] = 1
	_carve_lakes(points, land, topo, rng)
	return land

## İç kesimlere gürültülü kıyılı birkaç göl oyulur (denizden uzak hücrelerden
## büyür; göl kıyısı da ince koyu çizgiyle çizilir).
static func _carve_lakes(points: PackedVector2Array, land: PackedByteArray, topo: Dictionary, rng: RandomNumberGenerator) -> void:
	var depth := _coast_depth(land, topo)
	var deep: Array = []
	for i in land.size():
		if land[i] == 1 and depth[i] >= 7:
			deep.append(i)
	if deep.is_empty():
		return
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.08
	for _k in rng.randi_range(LAKES.x, LAKES.y):
		var start: int = deep[rng.randi_range(0, deep.size() - 1)]
		if land[start] == 0:
			continue
		var target := rng.randi_range(LAKE_CELLS.x, LAKE_CELLS.y)
		var lake: Array = [start]
		var seen := {start: true}
		var frontier: Array = [start]
		while lake.size() < target and not frontier.is_empty():
			# Gürültüsü en düşük sınır hücresi göle katılır: kıyı girintili olur.
			var best := 0
			var best_v := INF
			for k in frontier.size():
				var p := points[int(frontier[k])]
				var v := noise.get_noise_2d(p.x, p.y) * 0.6 + p.distance_to(points[start]) * 0.035
				if v < best_v:
					best_v = v
					best = k
			var cur: int = frontier[best]
			frontier.remove_at(best)
			if cur != start:
				lake.append(cur)
			for nb in (topo["adj"][cur] as PackedInt32Array):
				if not seen.has(nb) and land[nb] == 1 and depth[nb] >= 4:
					seen[nb] = true
					frontier.append(nb)
		for i in lake:
			land[i] = 0

## Kara hücrelerinin suya uzaklığı (hücre adımı; su 0).
static func _coast_depth(land: PackedByteArray, topo: Dictionary) -> PackedInt32Array:
	var depth := PackedInt32Array()
	depth.resize(land.size())
	depth.fill(-1)
	var queue: Array = []
	for i in land.size():
		if land[i] == 0:
			depth[i] = 0
			queue.append(i)
	var head := 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		for nb in (topo["adj"][cur] as PackedInt32Array):
			if depth[nb] < 0:
				depth[nb] = depth[cur] + 1
				queue.append(nb)
	return depth

## Açık deniz (çerçeveye bağlı su); göller değil.
static func _open_sea(points: PackedVector2Array, land: PackedByteArray, topo: Dictionary) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(land.size())
	for comp in _components(land, 0, topo):
		var open := false
		for i in comp:
			if not _inside(points[i]):
				open = true
				break
		if open:
			for i in comp:
				out[i] = 1
	return out

static func _components(land: PackedByteArray, value: int, topo: Dictionary) -> Array:
	var seen := PackedByteArray()
	seen.resize(land.size())
	var out: Array = []
	for start in land.size():
		if land[start] != value or seen[start] == 1:
			continue
		var comp: Array = [start]
		seen[start] = 1
		var head := 0
		while head < comp.size():
			var cur: int = comp[head]
			head += 1
			for nb in (topo["adj"][cur] as PackedInt32Array):
				if land[nb] == value and seen[nb] == 0:
					seen[nb] = 1
					comp.append(nb)
		out.append(comp)
	return out

# --- 3. İller ---------------------------------------------------------------------

static func _grow(points: PackedVector2Array, topo: Dictionary, land: PackedByteArray, open_sea: PackedByteArray, count: int, rng: RandomNumberGenerator) -> PackedInt32Array:
	var n := points.size()
	var labels := PackedInt32Array()
	labels.resize(n)
	labels.fill(-1)
	# Kara parçaları: ana kara ve büyük adalar tohum alır; küçük adalar sonra
	# en yakın ile bağlanır.
	var comps := _components(land, 1, topo)
	comps.sort_custom(func(a, b): return a.size() > b.size())
	var seeded: Array = []
	var seeded_cells := 0
	for k in comps.size():
		if k == 0 or (comps[k] as Array).size() >= MIN_ISLAND_CELLS:
			seeded.append(comps[k])
			seeded_cells += (comps[k] as Array).size()
	# YOĞUNLUK: kıyıda ve haritanın bir yakasında sık tohum (küçük iller).
	var depth := _coast_depth(land, topo)
	var axis := Vector2.from_angle(rng.randf() * TAU)
	var dense_noise := FastNoiseLite.new()
	dense_noise.seed = rng.randi()
	dense_noise.frequency = 0.006
	var density := PackedFloat32Array()
	density.resize(n)
	for i in n:
		if land[i] == 0:
			continue
		var p := points[i]
		var along := ((p - Vector2(WIDTH, HEIGHT) * 0.5).dot(axis) / (WIDTH * 0.5) + 1.0) * 0.5
		var shore := 0.55 * exp(-float(maxi(0, depth[i] - 1)) / 5.0) if open_sea.size() > 0 else 0.0
		density[i] = (0.75 + 0.75 * clampf(along, 0.0, 1.0)) * (1.0 + shore) * (0.85 + 0.3 * (dense_noise.get_noise_2d(p.x, p.y) + 1.0) * 0.5)
	var seeds: Array = []
	for comp in seeded:
		var arr: Array = comp
		var share := maxi(1, int(roundf(float(count) * arr.size() / seeded_cells)))
		for k in share:
			seeds.append(_best_candidate(arr, seeds, points, density, rng))
	var ridge_noise := FastNoiseLite.new()
	ridge_noise.seed = rng.randi()
	ridge_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ridge_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge_noise.fractal_octaves = 3
	ridge_noise.frequency = 0.011
	# ARAZİ: büyük ölçekli düz ova / engebe; iller ovalarda uzar.
	var terrain := FastNoiseLite.new()
	terrain.seed = rng.randi()
	terrain.fractal_octaves = 3
	terrain.frequency = 0.008
	var speed: Array = []
	for k in seeds.size():
		speed.append(rng.randf_range(0.7, 1.45) / sqrt(density[int(seeds[k])]))
	var dist := PackedFloat32Array()
	dist.resize(n)
	dist.fill(INF)
	var heap := _Heap.new()
	for k in seeds.size():
		var s: int = seeds[k]
		dist[s] = 0.0
		labels[s] = k
		heap.push(0.0, s)
	while not heap.empty():
		var top := heap.pop()
		var cost: float = top[0]
		var cur: int = top[1]
		if cost > dist[cur]:
			continue
		var lab := labels[cur]
		for nb in (topo["adj"][cur] as PackedInt32Array):
			if land[nb] == 0:
				continue
			var mid := (points[cur] + points[nb]) * 0.5
			var ridge := (ridge_noise.get_noise_2d(mid.x, mid.y) + 1.0) * 0.5
			var rough := 0.55 + 0.9 * (terrain.get_noise_2d(mid.x, mid.y) + 1.0) * 0.5
			var step := points[cur].distance_to(points[nb]) * (0.4 + 2.8 * ridge * ridge * ridge) * rough / float(speed[lab])
			if cost + step < dist[nb]:
				dist[nb] = cost + step
				labels[nb] = lab
				heap.push(cost + step, nb)
	_attach_islets(points, labels, land, topo)
	_merge_small(labels, topo)
	return labels

## Tohum almamış küçük adalar en yakın ilin parçası olur (Yunan adaları gibi).
static func _attach_islets(points: PackedVector2Array, labels: PackedInt32Array, land: PackedByteArray, topo: Dictionary) -> void:
	for comp in _components(land, 1, topo):
		var arr: Array = comp
		if labels[int(arr[0])] >= 0:
			continue
		var probe := points[int(arr[0])]
		var best := -1
		var best_d := INF
		for i in points.size():
			if labels[i] >= 0:
				var d := points[i].distance_squared_to(probe)
				if d < best_d:
					best_d = d
					best = labels[i]
		for i in arr:
			labels[int(i)] = best

## En iyi aday: rastgele adaylardan mevcut tohumlara (yoğunlukla ölçeklenmiş)
## uzaklığı en büyük olan. Yoğun yerde aynı uzaklık "daha uzak" sayılır.
static func _best_candidate(cells: Array, seeds: Array, points: PackedVector2Array, density: PackedFloat32Array, rng: RandomNumberGenerator) -> int:
	var best: int = cells[rng.randi_range(0, cells.size() - 1)]
	if seeds.is_empty():
		return best
	var best_d := -1.0
	for _k in 16:
		var c: int = cells[rng.randi_range(0, cells.size() - 1)]
		var d := INF
		for s in seeds:
			d = minf(d, points[c].distance_squared_to(points[int(s)]))
		d *= density[c] * density[c]
		if d > best_d:
			best_d = d
			best = c
	return best

## Çok küçük iller en çok sınır paylaştıkları komşuya katılır.
static func _merge_small(labels: PackedInt32Array, topo: Dictionary) -> void:
	for _pass in 4:
		var sizes := {}
		for v in labels:
			if v >= 0:
				sizes[v] = int(sizes.get(v, 0)) + 1
		var changed := false
		for lab in sizes.keys():
			if int(sizes[lab]) >= MIN_PROVINCE_CELLS:
				continue
			var votes := {}
			for i in labels.size():
				if labels[i] != lab:
					continue
				for nb in (topo["adj"][i] as PackedInt32Array):
					var o := labels[nb]
					if o >= 0 and o != lab:
						votes[o] = int(votes.get(o, 0)) + 1
			if votes.is_empty():
				continue  # tek hücreli ada: kalsın
			var target: int = votes.keys()[0]
			for o in votes.keys():
				if int(votes[o]) > int(votes[target]):
					target = o
			for i in labels.size():
				if labels[i] == lab:
					labels[i] = target
			changed = true
		if not changed:
			return

## İl numaraları 0..k-1, batıdan doğuya sıralı. Dönüş: il sayısı.
static func _compact(labels: PackedInt32Array, points: PackedVector2Array) -> int:
	var sums := {}
	var counts := {}
	for i in labels.size():
		var v := labels[i]
		if v < 0:
			continue
		sums[v] = sums.get(v, Vector2.ZERO) + points[i]
		counts[v] = int(counts.get(v, 0)) + 1
	var order: Array = sums.keys()
	order.sort_custom(func(a, b):
		var ca: Vector2 = sums[a] / float(counts[a])
		var cb: Vector2 = sums[b] / float(counts[b])
		return ca.x + ca.y * 0.15 < cb.x + cb.y * 0.15)
	var remap := {}
	for k in order.size():
		remap[order[k]] = k
	for i in labels.size():
		if labels[i] >= 0:
			labels[i] = int(remap[labels[i]])
	return order.size()

static func _coastal(labels: PackedInt32Array, topo: Dictionary, count: int, open_sea: PackedByteArray) -> Array:
	var out: Array = []
	out.resize(count)
	out.fill(false)
	for i in labels.size():
		var v := labels[i]
		if v < 0 or out[v]:
			continue
		for nb in (topo["adj"][i] as PackedInt32Array):
			if labels[nb] < 0 and open_sea[nb] == 1:
				out[v] = true
				break
	return out

# --- 4. Nüfus ve adlar ------------------------------------------------------------------

static func _population(points: PackedVector2Array, topo: Dictionary, labels: PackedInt32Array, count: int, rng: RandomNumberGenerator) -> Array:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.01
	var land_cells: Array = []
	for i in labels.size():
		if labels[i] >= 0:
			land_cells.append(i)
	var metros: Array = []
	for m in METRO_COUNT:
		metros.append({"at": points[int(land_cells[rng.randi_range(0, land_cells.size() - 1)])],
			"amp": rng.randf_range(2.5, 7.0) if m > 0 else 9.0})
	var sigma := SPACING * 3.6
	var pop: Array = []
	pop.resize(count)
	pop.fill(0.0)
	for i in land_cells:
		var p := points[i]
		# Nüfus yoğunluğu örnekleme alanına göre ölçeklenir.
		var density := 0.6 + (noise.get_noise_2d(p.x, p.y) + 1.0) * 0.4
		for nb in (topo["adj"][i] as PackedInt32Array):
			if labels[nb] < 0:
				density += 0.35
				break
		for m in metros:
			var d: float = p.distance_to(m["at"])
			density += float(m["amp"]) * exp(-(d * d) / (2.0 * sigma * sigma))
		pop[labels[i]] = float(pop[labels[i]]) + density
	return pop

static func _names(points: PackedVector2Array, labels: PackedInt32Array, count: int, coastal: Array, population: Array, rng: RandomNumberGenerator) -> Array:
	var sums: Array = []
	var sizes: Array = []
	for r in count:
		sums.append(Vector2.ZERO)
		sizes.append(0)
	for i in labels.size():
		var r := labels[i]
		if r >= 0:
			sums[r] += points[i]
			sizes[r] += 1
	var order: Array = range(count)
	order.sort_custom(func(a, b): return float(population[a]) > float(population[b]))
	var metros := {}
	for k in mini(3, count):
		metros[order[k]] = true
	var used := {}
	var used_parts := {}
	var names: Array = []
	names.resize(count)
	for r in count:
		# Yön adı için ülke içindeki normalize konum kullanılır.
		var c: Vector2 = sums[r] / maxf(1.0, float(sizes[r]))
		var center := Vector2(c.x / WIDTH, c.y / HEIGHT)
		var best := {}
		var best_overlap := 999
		for _try in 60:
			var candidate := ProvinceLayout.make_name(rng, bool(coastal[r]), metros.has(r), center)
			if used.has(candidate["name"]):
				continue
			var overlap := 0
			for part in candidate["parts"]:
				if used_parts.has(part):
					overlap += 1
			if overlap < best_overlap:
				best_overlap = overlap
				best = candidate
			if overlap == 0:
				break
		var name := String(best.get("name", ""))
		if name == "" or used.has(name):
			name = "%s %d" % [ProvinceLayout.pick(rng, ProvinceLayout.STANDALONE), r + 1]
		used[name] = true
		for part in best.get("parts", []):
			used_parts[part] = true
		names[r] = name
	return names

# --- 5. Çizim geometrisi (herkes kendi cihazında hesaplar) ------------------------------

## Ağdan gelen veriden çizim ve sorgu geometrisi:
##   tris     : Array[PackedVector2Array] il -> dolgu üçgenleri (köşeli çokgen)
##   boxes    : Array[Rect2] il -> çokgenin sınır kutusu (nokta sorgusu)
##   segments : Array[[Vector2, Vector2, il_a, il_b]] (il_b -1 = kıyı); her sınır bir kez
##   neighbors: Array[Array] il -> komşu iller
##   centers  : Array[Vector2] il -> en geniş yerin ortası (vekil noktaları)
##   points, labels: hücreler (testler ve komşuluk)
static func geometry(map_data: Dictionary) -> Dictionary:
	_generation_mutex.lock()
	var result := _geometry(map_data)
	_generation_mutex.unlock()
	return result

static func _geometry(map_data: Dictionary) -> Dictionary:
	var flat: Array = map_data["points"]
	var points := PackedVector2Array()
	points.resize(flat.size() / 2)
	for i in points.size():
		points[i] = Vector2(float(flat[i * 2]), float(flat[i * 2 + 1]))
	var labels := PackedInt32Array(map_data["labels"])
	var count: int = (map_data["regions"] as Array).size()
	var topo := topology(points)
	var shapes := _cellmap(points, labels, count, topo, _centers(points, labels, topo, count))
	return {"points": points, "labels": labels, "tris": shapes["tris"], "boxes": shapes["boxes"], "segments": shapes["segments"],
		"neighbors": shapes["neighbors"], "centers": shapes["centers"]}

## HÜCRE HARİTA (0.0.387): her il kendi merkezinden büyüyen DÜZ kenarlı bir
## hücredir (il merkezlerinin Voronoi hücreleri; konseptteki altıgen harita
## gibi). Kıyı önceden çizilmez: denize il aralığında "deniz tohumları"
## serpilir, kıyı çizgisi illerin dış kenarlarından kendiliğinden oluşur.
##   1. İl tohumları: ilin en geniş yeri; iki tur hücre ağırlık merkezine
##      doğru yarı yarıya kaydırılır (daha düzgün, petek gibi hücreler).
##   2. Kenar sayısı ilin boyuna göre hedeflenir (küçük beşgen, büyük altıgen):
##      fazlaysa en kısa kenarlar noktaya çekilir, azsa bir kenar (önce kıyı)
##      ortasından kırılır.
## Komşu iller aynı köşeleri paylaşır; her cihazda aynı girdiden aynı sonuç.
## 0.0.389: dörtgen il yok; küçük yarı beşgen, büyük yarı altıgen.
const SIDES_BY_SIZE := [5, 6]
const RELAX_STEPS := 2

static func _cellmap(points: PackedVector2Array, cell_labels: PackedInt32Array, count: int, topo: Dictionary, deep: Array) -> Dictionary:
	var labels := _fill_lakes(cell_labels, topo)
	var n := points.size()
	var adj: Array = topo["adj"]
	# Denizin karaya uzaklığı (hücre adımı).
	var hop := PackedInt32Array()
	hop.resize(n)
	hop.fill(-1)
	var queue: Array = []
	for i in n:
		if labels[i] >= 0:
			hop[i] = 0
			queue.append(i)
	var head := 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		for nb in (adj[cur] as PackedInt32Array):
			if hop[nb] < 0:
				hop[nb] = hop[cur] + 1
				queue.append(nb)
	var seeds := PackedVector2Array()
	for r in count:
		seeds.append(deep[r])
	# İl aralığı: tohumların en yakın komşu uzaklıklarının ortalaması.
	var spacing := 0.0
	for r in count:
		var best := INF
		for o in count:
			if o != r:
				best = minf(best, seeds[r].distance_to(seeds[o]))
		spacing += best if best < INF else 60.0
	spacing /= float(maxi(1, count))
	# Deniz tohumları: kıyıdan il aralığının ~yarısı açıkta, aralıklı.
	var sea := PackedVector2Array()
	var lo := spacing * 0.4
	var hi := spacing * 0.75
	var gap2 := pow(spacing * 0.55, 2.0)
	for i in n:
		if labels[i] >= 0 or hop[i] < 0:
			continue
		var dist := float(hop[i]) * SPACING
		if dist < lo or dist > hi:
			continue
		var ok := true
		for q in sea:
			if q.distance_squared_to(points[i]) < gap2:
				ok = false
				break
		if ok:
			sea.append(points[i])
	# Çerçeve: dış hücreler kapansın.
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	box = box.grow(spacing * 1.5)
	var steps := maxi(2, int(ceil(maxf(box.size.x, box.size.y) / spacing)))
	for k in steps + 1:
		var t := float(k) / float(steps)
		sea.append(box.position + Vector2(box.size.x * t, 0))
		sea.append(box.position + Vector2(box.size.x * t, box.size.y))
		sea.append(box.position + Vector2(0, box.size.y * t))
		sea.append(box.position + Vector2(box.size.x, box.size.y * t))
	var vor := {}
	for step in RELAX_STEPS + 1:
		var all := seeds.duplicate()
		all.append_array(sea)
		vor = _voronoi(all)
		if step == RELAX_STEPS:
			break
		for r in count:
			var ring := _cell_ring(vor, r)
			if ring.size() >= 3:
				seeds[r] = seeds[r].lerp(_ring_centroid(ring), 0.5)
	var cc: PackedVector2Array = vor["cc"]
	var all_points: PackedVector2Array = vor["points"]
	# Kenarlar: [üçgen a, üçgen b, il, komşu il (-1 deniz)].
	var edges: Array = []
	var neighbor_sets: Array = []
	var area := PackedFloat32Array()
	area.resize(count)
	for r in count:
		neighbor_sets.append({})
		area[r] = absf(_ring_area(_cell_ring(vor, r)))
	var edge_tris: Dictionary = vor["edges"]
	var total := all_points.size()
	for key in edge_tris.keys():
		var u: int = int(key) / total
		var v: int = int(key) % total
		var ru := u if u < count else -1
		var rv := v if v < count else -1
		if ru < 0 and rv < 0:
			continue
		var e: Vector2i = edge_tris[key]
		if e.y < 0:
			continue
		var ra := maxi(ru, rv)
		var rb := mini(ru, rv)
		if rb >= 0:
			neighbor_sets[ra][rb] = true
			neighbor_sets[rb][ra] = true
		edges.append({"a": e.x, "b": e.y, "ra": ra, "rb": rb, "mid": PackedVector2Array(), "collapsed": false,
			"length": cc[e.x].distance_to(cc[e.y])})
	# Hedef kenar sayısı: hücre alanına göre üçte birlik dilimler.
	var order: Array = range(count)
	order.sort_custom(func(a, b): return area[a] < area[b] or (area[a] == area[b] and a < b))
	var target := PackedInt32Array()
	target.resize(count)
	for k in count:
		target[order[k]] = SIDES_BY_SIZE[mini(1, k * 2 / maxi(1, count))]
	var parent := {}
	var npos := {}
	var sides := PackedInt32Array()
	sides.resize(count)
	for e in edges:
		for t in [int(e["a"]), int(e["b"])]:
			parent[t] = t
			npos[t] = cc[t]
		if float(e["length"]) < 0.01:
			e["collapsed"] = true
			parent[int(e["b"])] = int(e["a"])
			continue
		sides[int(e["ra"])] += 1
		if int(e["rb"]) >= 0:
			sides[int(e["rb"])] += 1
	var by_length: Array = range(edges.size())
	by_length.sort_custom(func(a, b): return float(edges[a]["length"]) < float(edges[b]["length"]) or (edges[a]["length"] == edges[b]["length"] and a < b))
	# Kenar düzeltme turları: önce yumuşak (yalnız hedefin üstündekiler, kısa
	# kenarlar), sonra her il 5..6 kenara girene kadar daha kararlı.
	for round_i in 8:
		for level in [0, 1, 2]:
			while _collapse_once(edges, by_length, parent, npos, sides, target, spacing, level):
				pass
		var guard := 0
		while _bend_once(edges, parent, npos, sides, target, seeds, count, round_i >= 2) and guard < 400:
			guard += 1
		var ok := true
		for r in count:
			if sides[r] < SIDES_BY_SIZE[0] or sides[r] > SIDES_BY_SIZE[-1]:
				ok = false
				break
		if ok:
			break
	# Çizgiler ve il çokgenleri.
	var segments: Array = []
	var pieces: Array = []
	for r in count:
		pieces.append([])
	for e in edges:
		if e["collapsed"]:
			continue
		var a := _find(parent, int(e["a"]))
		var b := _find(parent, int(e["b"]))
		var line := PackedVector2Array([npos[a]])
		line.append_array(e["mid"])
		line.append(npos[b])
		for k in range(1, line.size()):
			segments.append([line[k - 1], line[k], e["ra"], e["rb"]])
		for r in [int(e["ra"]), int(e["rb"])]:
			if r >= 0:
				(pieces[r] as Array).append({"line": line, "a": a, "b": b, "cycle": false})
	var region_tris: Array = []
	var boxes: Array = []
	var centers: Array = []
	for r in count:
		var loops := _assemble_loops(pieces[r])
		region_tris.append(_fill_loops(loops))
		var big := PackedVector2Array()
		for ring in loops:
			if absf(_ring_area(ring)) > absf(_ring_area(big)):
				big = ring
		centers.append(_ring_centroid(big) if big.size() >= 3 else seeds[r])
		var cbox := Rect2()
		var first := true
		for ring in loops:
			for p in ring:
				cbox = Rect2(p, Vector2.ZERO) if first else cbox.expand(p)
				first = false
		boxes.append(cbox)
	var neighbors: Array = []
	for r in count:
		var list: Array = (neighbor_sets[r] as Dictionary).keys()
		list.sort()
		neighbors.append(list)
	return {"tris": region_tris, "segments": segments, "boxes": boxes, "centers": centers, "neighbors": neighbors}

## Bir kenarı noktaya çeker (ilk uygun, en kısadan). level 0: iki yan da
## hedefin üstünde, kısa kenar; 1: 6'yı aşan il, karşısı deniz ya da 5'in
## üstünde; 2: 6'yı aşan il, karşısı ne olursa olsun.
static func _collapse_once(edges: Array, by_length: Array, parent: Dictionary, npos: Dictionary, sides: PackedInt32Array,
		target: PackedInt32Array, spacing: float, level: int) -> bool:
	var top: int = SIDES_BY_SIZE[-1]
	var low: int = SIDES_BY_SIZE[0]
	for ei in by_length:
		var e: Dictionary = edges[ei]
		if e["collapsed"]:
			continue
		var ra: int = e["ra"]
		var rb: int = e["rb"]
		var a := _find(parent, int(e["a"]))
		var b := _find(parent, int(e["b"]))
		if a == b:
			continue
		var dist: float = (npos[a] as Vector2).distance_to(npos[b])
		match level:
			0:
				if sides[ra] <= target[ra] or (rb >= 0 and sides[rb] <= target[rb]) or dist > spacing * 0.6:
					continue
			1:
				var over_a := sides[ra] > top
				var over_b := rb >= 0 and sides[rb] > top
				if not (over_a or over_b):
					continue
				if sides[ra] <= low or (rb >= 0 and sides[rb] <= low):
					continue
			_:
				if not (sides[ra] > top or (rb >= 0 and sides[rb] > top)):
					continue
				if sides[ra] <= 3 or (rb >= 0 and sides[rb] <= 3):
					continue
		var blocked := false
		for oi in by_length:
			var o: Dictionary = edges[oi]
			if oi == ei or o["collapsed"]:
				continue
			var oa := _find(parent, int(o["a"]))
			var ob := _find(parent, int(o["b"]))
			if (oa == a and ob == b) or (oa == b and ob == a):
				blocked = true
				break
		if blocked:
			continue
		parent[b] = a
		npos[a] = (npos[a] + npos[b]) * 0.5
		e["collapsed"] = true
		sides[ra] -= 1
		if rb >= 0:
			sides[rb] -= 1
		return true
	return false

## Kenarı eksik bir ilin en uzun kenarını ortasından kırar (kıyı dışa, iç
## kenar komşuya doğru hafifçe). overflow: komşu 7 kenara çıkabilir (sonraki
## tur onu düzeltir).
static func _bend_once(edges: Array, parent: Dictionary, npos: Dictionary, sides: PackedInt32Array, target: PackedInt32Array,
		seeds: PackedVector2Array, count: int, overflow: bool) -> bool:
	for r in count:
		if sides[r] >= target[r]:
			continue
		var best_i := -1
		var best_len := 0.0
		for pass_kind in [0, 1, 2, 3]:
			if pass_kind == 3 and not (overflow and sides[r] < SIDES_BY_SIZE[0]):
				break
			for ei in edges.size():
				var e: Dictionary = edges[ei]
				if e["collapsed"] or (e["mid"] as PackedVector2Array).size() >= 2:
					continue
				if int(e["ra"]) != r and int(e["rb"]) != r:
					continue
				var other: int = int(e["rb"]) if int(e["ra"]) == r else int(e["ra"])
				if pass_kind == 0 and other >= 0:
					continue
				if pass_kind == 1 and (other < 0 or sides[other] >= target[other]):
					continue
				if pass_kind == 2 and (other < 0 or sides[other] >= SIDES_BY_SIZE[-1]):
					continue
				if pass_kind == 3 and other < 0:
					continue
				var elen: float = (npos[_find(parent, int(e["a"]))] as Vector2).distance_to(npos[_find(parent, int(e["b"]))])
				if elen > best_len:
					best_len = elen
					best_i = ei
			if best_i >= 0:
				break
		if best_i < 0 or best_len < SPACING * 0.5:
			continue
		var e: Dictionary = edges[best_i]
		var pa: Vector2 = npos[_find(parent, int(e["a"]))]
		var pb: Vector2 = npos[_find(parent, int(e["b"]))]
		var other: int = int(e["rb"]) if int(e["ra"]) == r else int(e["ra"])
		var mids: PackedVector2Array = e["mid"]
		var bump := 0.2 if other < 0 else 0.12
		if mids.is_empty():
			var mid := (pa + pb) * 0.5
			mids = PackedVector2Array([mid + (mid - seeds[r]).normalized() * best_len * bump])
		else:
			# İkinci kırık: kenar üçe bölünür.
			var m0 := pa.lerp(pb, 1.0 / 3.0)
			var m1 := pa.lerp(pb, 2.0 / 3.0)
			var out := ((m0 + m1) * 0.5 - seeds[r]).normalized() * best_len * bump
			mids = PackedVector2Array([m0 + out, m1 + out])
		e["mid"] = mids
		sides[r] += 1
		if other >= 0:
			sides[other] += 1
		return true
	return false

## Delaunay üçgenlemesi -> Voronoi köşeleri (çevrel merkezler), nokta -> üçgen
## yelpazesi ve kenar -> iki üçgen.
static func _voronoi(all: PackedVector2Array) -> Dictionary:
	var idx := Geometry2D.triangulate_delaunay(all)
	var tcount := idx.size() / 3
	var total := all.size()
	var cc := PackedVector2Array()
	cc.resize(tcount)
	var fans: Array = []
	for i in total:
		fans.append([])
	var edges := {}
	for t in tcount:
		var a := idx[t * 3]
		var b := idx[t * 3 + 1]
		var c := idx[t * 3 + 2]
		cc[t] = _circumcenter(all[a], all[b], all[c])
		for p in [a, b, c]:
			(fans[p] as Array).append(t)
		for pair in [[a, b], [b, c], [c, a]]:
			var key: int = mini(pair[0], pair[1]) * total + maxi(pair[0], pair[1])
			if edges.has(key):
				edges[key] = Vector2i((edges[key] as Vector2i).x, t)
			else:
				edges[key] = Vector2i(t, -1)
	return {"points": all, "cc": cc, "fans": fans, "edges": edges}

## Bir tohumun Voronoi hücresi (köşeler açıya göre sıralı).
static func _cell_ring(vor: Dictionary, i: int) -> PackedVector2Array:
	var p: Vector2 = (vor["points"] as PackedVector2Array)[i]
	var cc: PackedVector2Array = vor["cc"]
	var fan: Array = (vor["fans"][i] as Array).duplicate()
	fan.sort_custom(func(a, b): return (cc[a] - p).angle() < (cc[b] - p).angle())
	var ring := PackedVector2Array()
	for t in fan:
		ring.append(cc[t])
	return ring

static func _ring_centroid(ring: PackedVector2Array) -> Vector2:
	var a := 0.0
	var c := Vector2.ZERO
	for i in ring.size():
		var p := ring[i]
		var q := ring[(i + 1) % ring.size()]
		var cr := p.cross(q)
		a += cr
		c += (p + q) * cr
	if absf(a) < 0.0001:
		var m := Vector2.ZERO
		for p in ring:
			m += p
		return m / float(maxi(1, ring.size()))
	return c / (3.0 * a)

static func _find(parent: Dictionary, t: int) -> int:
	while int(parent[t]) != t:
		t = int(parent[t])
	return t

## Çizimde göl yoktur: denize bağlı olmayan su hücreleri komşu ile katılır
## (köşeli haritada göl kıyısı ince bir çizgiye dönüşüyordu).
static func _fill_lakes(cell_labels: PackedInt32Array, topo: Dictionary) -> PackedInt32Array:
	var labels := cell_labels.duplicate()
	var n := labels.size()
	var adj: Array = topo["adj"]
	var sea := PackedByteArray()
	sea.resize(n)
	var queue: Array = []
	var edge_tris: Dictionary = topo["edge_tris"]
	for key in edge_tris.keys():
		if (edge_tris[key] as Vector2i).y >= 0:
			continue
		for i in [int(key) / n, int(key) % n]:
			if labels[i] < 0 and not sea[i]:
				sea[i] = 1
				queue.append(i)
	var head := 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		for nb in (adj[cur] as PackedInt32Array):
			if labels[nb] < 0 and not sea[nb]:
				sea[nb] = 1
				queue.append(nb)
	queue.clear()
	for i in n:
		if labels[i] >= 0:
			queue.append(i)
	head = 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		for nb in (adj[cur] as PackedInt32Array):
			if labels[nb] < 0 and not sea[nb]:
				labels[nb] = labels[cur]
				queue.append(nb)
	return labels

## Bir ilin parçalarını (zincir çizgileri) kapalı halkalara bağlar.
static func _assemble_loops(pieces: Array) -> Array:
	var loops: Array = []
	var open: Array = []
	for p in pieces:
		if p["cycle"]:
			var ring: PackedVector2Array = p["line"]
			loops.append(ring.slice(0, ring.size() - 1))
		else:
			open.append(p)
	var taken := PackedByteArray()
	taken.resize(open.size())
	for s in open.size():
		if taken[s]:
			continue
		taken[s] = 1
		var ring: PackedVector2Array = (open[s]["line"] as PackedVector2Array).duplicate()
		var head: int = open[s]["a"]
		var tail: int = open[s]["b"]
		var guard := 0
		while tail != head and guard < open.size():
			guard += 1
			var found := false
			for k in open.size():
				if taken[k]:
					continue
				var p: Dictionary = open[k]
				var line: PackedVector2Array = p["line"]
				if int(p["a"]) == tail:
					ring.append_array(line.slice(1))
					tail = p["b"]
				elif int(p["b"]) == tail:
					var rev := line.duplicate()
					rev.reverse()
					ring.append_array(rev.slice(1))
					tail = p["a"]
				else:
					continue
				taken[k] = 1
				found = true
				break
			if not found:
				break
		if ring.size() > 1 and ring[0].is_equal_approx(ring[-1]):
			ring.resize(ring.size() - 1)
		if ring.size() >= 3:
			loops.append(ring)
	return loops

## Halkalar üçgenlenir; başka bir halkanın içindeki halka DELİKTİR (göl ya da
## ilin içinde kalan başka il): köprüyle dış halkaya bağlanıp birlikte üçgenlenir.
static func _fill_loops(loops: Array) -> PackedVector2Array:
	var outers: Array = []
	var holes: Array = []
	for i in loops.size():
		var ring: PackedVector2Array = loops[i]
		var inside := false
		for j in loops.size():
			if j != i and absf(_ring_area(loops[j])) > absf(_ring_area(ring)) and Geometry2D.is_point_in_polygon(_ring_mid(ring), loops[j]):
				inside = true
				break
		if inside:
			holes.append(ring)
		else:
			outers.append(ring)
	var out := PackedVector2Array()
	for outer in outers:
		var poly: PackedVector2Array = outer.duplicate()
		if Geometry2D.is_polygon_clockwise(poly):
			poly.reverse()
		for hole in holes:
			if not Geometry2D.is_point_in_polygon(_ring_mid(hole), outer):
				continue
			var h: PackedVector2Array = hole.duplicate()
			if not Geometry2D.is_polygon_clockwise(h):
				h.reverse()
			var bi := 0
			var bj := 0
			var bd := INF
			for i in poly.size():
				for j in h.size():
					var dd := poly[i].distance_squared_to(h[j])
					if dd < bd:
						bd = dd
						bi = i
						bj = j
			var merged := poly.slice(0, bi + 1)
			for k in h.size() + 1:
				merged.append(h[(bj + k) % h.size()])
			merged.append_array(poly.slice(bi))
			poly = merged
		var idx := Geometry2D.triangulate_polygon(poly)
		if idx.is_empty():
			idx = Geometry2D.triangulate_polygon(outer)
			poly = outer
		for k in idx:
			out.append(poly[k])
	return out

static func _ring_area(ring: PackedVector2Array) -> float:
	var area := 0.0
	for i in ring.size():
		area += ring[i].cross(ring[(i + 1) % ring.size()])
	return area * 0.5

## Halkanın içinde kalan bir nokta (ilk kenarın ortasından hafifçe içeri).
static func _ring_mid(ring: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	for p in ring:
		c += p
	c /= float(ring.size())
	if Geometry2D.is_point_in_polygon(c, ring):
		return c
	return (ring[0] + ring[1] + ring[2]) / 3.0


## İlin EN GENİŞ yeri: sınıra en uzak hücreler (BFS derinliği), aralarından
## ağırlık merkezine en yakını.
static func _centers(points: PackedVector2Array, labels: PackedInt32Array, topo: Dictionary, count: int) -> Array:
	var depth := PackedInt32Array()
	depth.resize(points.size())
	depth.fill(-1)
	var queue: Array = []
	var sums: Array = []
	var sizes: Array = []
	for r in count:
		sums.append(Vector2.ZERO)
		sizes.append(0)
	for i in points.size():
		var r := labels[i]
		if r < 0:
			continue
		sums[r] += points[i]
		sizes[r] += 1
		for nb in (topo["adj"][i] as PackedInt32Array):
			if labels[nb] != r:
				depth[i] = 0
				queue.append(i)
				break
	var head := 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		for nb in (topo["adj"][cur] as PackedInt32Array):
			if labels[nb] == labels[cur] and depth[nb] < 0:
				depth[nb] = depth[cur] + 1
				queue.append(nb)
	var best: Array = []
	best.resize(count)
	best.fill(-1)
	for i in points.size():
		var r := labels[i]
		if r < 0:
			continue
		var mean: Vector2 = sums[r] / maxf(1.0, float(sizes[r]))
		var b: int = best[r]
		if b < 0 or depth[i] > depth[b] or (depth[i] == depth[b] and points[i].distance_squared_to(mean) < points[b].distance_squared_to(mean)):
			best[r] = i
	var out: Array = []
	for r in count:
		out.append(points[int(best[r])] if int(best[r]) >= 0 else Vector2.ZERO)
	return out

## İlin ANA KARA parçası sayısı (başka bir ile değen parçalar; adalar sayılmaz).
## Yapboz denetimi: her il için 1 olmalı (testler ve önizleme).
static func mainland_parts(labels: PackedInt32Array, topo: Dictionary, region: int) -> int:
	var seen := {}
	var parts := 0
	for start in labels.size():
		if labels[start] != region or seen.has(start):
			continue
		var touches := false
		seen[start] = true
		var queue: Array = [start]
		while not queue.is_empty():
			var cur: int = queue.pop_back()
			for nb in (topo["adj"][cur] as PackedInt32Array):
				if labels[nb] == region:
					if not seen.has(nb):
						seen[nb] = true
						queue.append(nb)
				elif labels[nb] >= 0:
					touches = true
		if touches:
			parts += 1
	return parts

## Küçük ikili yığın (Dijkstra için): [maliyet, düğüm].
class _Heap:
	var keys := PackedFloat32Array()
	var vals := PackedInt32Array()

	func empty() -> bool:
		return keys.is_empty()

	func push(key: float, value: int) -> void:
		keys.append(key)
		vals.append(value)
		var i := keys.size() - 1
		while i > 0:
			var parent := (i - 1) / 2
			if keys[parent] <= keys[i]:
				break
			_swap(i, parent)
			i = parent

	func pop() -> Array:
		var out := [keys[0], vals[0]]
		var last := keys.size() - 1
		keys[0] = keys[last]
		vals[0] = vals[last]
		keys.resize(last)
		vals.resize(last)
		var i := 0
		while true:
			var l := i * 2 + 1
			var r := l + 1
			var m := i
			if l < last and keys[l] < keys[m]:
				m = l
			if r < last and keys[r] < keys[m]:
				m = r
			if m == i:
				break
			_swap(i, m)
			i = m
		return out

	func _swap(a: int, b: int) -> void:
		var k := keys[a]
		keys[a] = keys[b]
		keys[b] = k
		var v := vals[a]
		vals[a] = vals[b]
		vals[b] = v
