class_name MapShape
extends RefCounted
## Le terrain fin d'une carte générée, sans nœud : hauteurs tous les 1,25 m, chemins taillés à une pente
## praticable, lits des cours d'eau, couleurs. Coordonnées du monde : la place est en (0, 0, 0).

const FINE: int = 4 ## points par case
const STEP: float = MapBase.CELL_M / FINE
const RAMP_SLOPE: float = 0.55 ## pente la plus raide d'un chemin
const ROAD_HALF: Array[float] = [0.0, 1.8, 1.1] ## m : route, sentier
const ROAD_FADE: float = 3.2 ## m, talus de chaque côté
const SQUARE_R: float = 20.0 ## m, place plate
const RIVER_DEPTH: float = 0.9

var map: MapGenerator
var wide: int ## points fins en largeur
var deep: int
var heights := PackedFloat32Array() ## m, au-dessus de la place
var road_gap := PackedFloat32Array() ## m jusqu'au bord du chemin le plus proche, négatif dessus, INF au loin
var deck_gap := PackedFloat32Array() ## pareil pour les passerelles
var deck_y := PackedFloat32Array() ## hauteur de la passerelle au-dessus de ce point
var cells := PackedFloat32Array() ## m, une valeur par case
var levels: Dictionary[int, float] = {} ## hauteur du chemin dans chaque case qu'il traverse
var lake_level: float
var pond_level: float
var river_line: Array[Vector3] = [] ## surface de l'eau, de la source au lac
var decks: Array[Array] = [] ## ponts et passerelles : [début, fin]
var river_gap := PackedFloat32Array() ## m jusqu'au lit de la rivière
var river_top := PackedFloat32Array() ## hauteur de la rivière là où elle coule, -INF ailleurs
var site_gap := PackedFloat32Array() ## m jusqu'au bâtiment le plus proche, négatif dessous
var sites: Array[Dictionary] = [] ## tout ce qui est posé : voir MapSites
var cut_off: Array[String] = [] ## lieux de ronde où aucun sentier ne mène
var green_square: bool = false ## des carrés d'herbe entre les maisons de la place : voir MapDecor
var homeless: Array[String] = [] ## lieux de la carte restés sans bâtiment, faute de place

var _base: float
var _tint := FastNoiseLite.new()


func _init(from: MapGenerator) -> void:
	map = from
	wide = (map.w - 1) * FINE + 1
	deep = (map.h - 1) * FINE + 1
	_tint.seed = map.o.map_seed
	_tint.frequency = 0.06
	_tint.fractal_octaves = 3
	_base = map.hm[map.at(map.cx, map.cy)]
	cells.resize(map.n)
	for i: int in map.n:
		cells[i] = (map.hm[i] - _base) * smoothstep(SQUARE_R, SQUARE_R * 1.6, map.from_c[i] * MapBase.CELL_M)
	_level_water()
	_level_roads()
	_refine()
	_carve()
	_mark_decks()
	MapSites.place(self)
	MapFootpath.lead_everywhere(self)


func world_x(cell: float) -> float:
	return (cell - map.cx) * MapBase.CELL_M


func world_z(cell: float) -> float:
	return (cell - map.cy) * MapBase.CELL_M


func cell_at(x: float, z: float) -> int:
	return map.at(clampi(roundi(x / MapBase.CELL_M) + map.cx, 0, map.w - 1), clampi(roundi(z / MapBase.CELL_M) + map.cy, 0, map.h - 1))


func fine_at(x: float, z: float) -> int:
	return clampi(roundi((z / MapBase.CELL_M + map.cy) * FINE), 0, deep - 1) * wide + clampi(roundi((x / MapBase.CELL_M + map.cx) * FINE), 0, wide - 1)


## Assez loin du bord de la carte, en cases.
func is_inside(at: Vector3, cells_away: float) -> bool:
	return at.x > world_x(cells_away) and at.x < world_x(map.w - 1 - cells_away) and at.z > world_z(cells_away) and at.z < world_z(map.h - 1 - cells_away)


func fine_point(i: int) -> Vector3:
	@warning_ignore("integer_division")
	return Vector3(world_x(float(i % wide) / FINE), heights[i], world_z(float(i / wide) / FINE))


## Hauteur du sol, comme le maillage et la collision : deux triangles par carreau.
func ground(x: float, z: float) -> float:
	var fx := clampf((x / MapBase.CELL_M + map.cx) * FINE, 0.0, wide - 1.001)
	var fz := clampf((z / MapBase.CELL_M + map.cy) * FINE, 0.0, deep - 1.001)
	var i := int(fz) * wide + int(fx)
	fx -= int(fx)
	fz -= int(fz)
	var a := heights[i]
	var b := heights[i + 1]
	var c := heights[i + wide]
	var d := heights[i + wide + 1]
	return a + (b - a) * fx + (c - a) * fz if fx + fz < 1.0 else d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)


func normal(i: int) -> Vector3:
	var x := i % wide
	@warning_ignore("integer_division")
	var z := i / wide
	var left := heights[i - 1] if x > 0 else heights[i]
	var right := heights[i + 1] if x < wide - 1 else heights[i]
	var up := heights[i - wide] if z > 0 else heights[i]
	var down := heights[i + wide] if z < deep - 1 else heights[i]
	return Vector3(left - right, STEP * 2.0, up - down).normalized()


## La roche du mont : pas de terrain, un mesh à part.
func is_massif(i: int) -> bool:
	return map.bio[i] == MapBase.Bio.ROCK and not map.wall[i]


# --- Eau -----------------------------------------------------------------

## Lac et étang : un fond creusé, une rive un peu plus haute que l'eau.
func _level_water() -> void:
	lake_level = INF
	pond_level = INF
	for i: int in map.n:
		if map.water[i] == MapBase.Water.LAKE:
			lake_level = minf(lake_level, cells[i])
		elif map.water[i] == MapBase.Water.POND:
			pond_level = minf(pond_level, cells[i])
	var before := cells.duplicate()
	for i: int in map.n:
		var kind := map.water[i]
		@warning_ignore("integer_division")
		var y := i / map.w
		if kind == MapBase.Water.LAKE or kind == MapBase.Water.POND:
			var shore := map.near(i % map.w, y, 1, func(j: int) -> bool: return map.water[j] != kind)
			cells[i] = (lake_level if kind == MapBase.Water.LAKE else pond_level) - (0.9 if shore else 2.6)
		elif kind == MapBase.Water.NONE:
			for shore: Array in [[MapBase.Water.LAKE, lake_level], [MapBase.Water.POND, pond_level]]:
				if before[i] < shore[1] + 0.5 and map.near(i % map.w, y, 1, func(j: int) -> bool: return map.water[j] == shore[0]):
					cells[i] = maxf(cells[i], shore[1] + 0.5)
	if map.places.has("lac"): # une petite plage au bout de la route, pour descendre au ponton
		var pier := map.places["lac"]
		for y: int in range(maxi(0, pier.y - 6), mini(map.h, pier.y + 7)):
			for x: int in range(maxi(0, pier.x - 6), mini(map.w, pier.x + 7)):
				var i := map.at(x, y)
				var away := smoothstep(1.6, 5.5, Vector2(x - pier.x, y - pier.y).length())
				if map.water[i] == MapBase.Water.NONE and cells[i] > lake_level + 0.7:
					cells[i] = lerpf(lake_level + 0.7, cells[i], away)


# --- Chemins -------------------------------------------------------------

## Le long du réseau, la hauteur est ramenée à RAMP_SLOPE au plus : la moyenne des deux enveloppes,
## celle qui creuse et celle qui remblaie. Un chemin traverse ainsi un à-pic en tranchée.
func _level_roads() -> void:
	var links: Dictionary[int, Dictionary] = {}
	for path: PackedInt32Array in map.roads + map.trails:
		var last := -1
		var walked := 0.0
		for k: int in path.size():
			var c := path[k]
			if k > 0:
				walked += _cell_gap(path[k - 1], c)
			if map.bio[c] == MapBase.Bio.WATER:
				continue
			if not links.has(c):
				links[c] = {}
			if last >= 0:
				links[last][c] = walked
				links[c][last] = walked
				if walked > MapBase.CELL_M * 1.5:
					_add_deck(last, c)
			last = c
			walked = 0.0
	for c: int in links: # deux chemins côte à côte se raccordent aussi
		for d: int in 8:
			var x := c % map.w + MapBase.DX[d]
			@warning_ignore("integer_division")
			var y := c / map.w + MapBase.DY[d]
			if map.inside(x, y) and links.has(map.at(x, y)):
				links[c][map.at(x, y)] = MapBase.DL[d] * MapBase.CELL_M
	for deck: Array in decks: # un palier plat à chaque bout
		for k: int in 2:
			for other: int in links[deck[k]]:
				if other != deck[1 - k] and _cell_gap(other, deck[k]) < MapBase.CELL_M * 1.5:
					links[deck[k]][other] = 0.0
					links[other][deck[k]] = 0.0
	var low := _spread(links, 1.0)
	var top := _spread(links, -1.0)
	for c: int in links:
		levels[c] = (low[c] - top[c]) * 0.5
	var ends := decks
	decks = []
	for deck: Array in ends:
		decks.append([_road_point(deck[0]), _road_point(deck[1])])


func _add_deck(a: int, b: int) -> void:
	if not decks.has([a, b]) and not decks.has([b, a]):
		decks.append([a, b])


func _road_point(c: int) -> Vector3:
	@warning_ignore("integer_division")
	return Vector3(world_x(c % map.w), levels[c], world_z(c / map.w))


func _cell_gap(a: int, b: int) -> float:
	@warning_ignore("integer_division")
	return DetMath.hypot(a % map.w - b % map.w, a / map.w - b / map.w) * MapBase.CELL_M


## Plus petite valeur de `sens * hauteur + pente * distance` le long du réseau.
func _spread(links: Dictionary[int, Dictionary], way: float) -> Dictionary[int, float]:
	var best: Dictionary[int, float] = {}
	map.heap_clear()
	for c: int in links:
		best[c] = cells[c] * way
		map.heap_push(c, best[c])
	while map._heap_n > 0:
		var cost := map._heap_p[1]
		var c := map.heap_pop()
		if cost > best[c]:
			continue
		for other: int in links[c]:
			var reached: float = cost + links[c][other] * RAMP_SLOPE
			if reached < best[other]:
				best[other] = reached
				map.heap_push(other, reached)
	return best


# --- Hauteurs fines ------------------------------------------------------

## Courbe de Catmull-Rom, retenue entre les deux cases voisines : lisse, sans bosse inventée.
func _refine() -> void:
	var weights: Array[PackedFloat64Array] = []
	for k: int in FINE:
		var t := float(k) / FINE
		weights.append(PackedFloat64Array([0.5 * (-t + 2.0 * t * t - t * t * t), 0.5 * (2.0 - 5.0 * t * t + 3.0 * t * t * t),
			0.5 * (t + 4.0 * t * t - 3.0 * t * t * t), 0.5 * (t * t * t - t * t)]))
	var rows := PackedFloat32Array() # d'abord en largeur
	rows.resize(wide * map.h)
	for y: int in map.h:
		for x: int in wide:
			rows[y * wide + x] = _curve(cells, y * map.w, 1, x, map.w, weights)
	heights.resize(wide * deep)
	for y: int in deep:
		for x: int in wide:
			heights[y * wide + x] = _curve(rows, x, wide, y, map.h, weights)


static func _curve(from: PackedFloat32Array, start: int, jump: int, fine: int, count: int, weights: Array[PackedFloat64Array]) -> float:
	var k := fine >> 2
	var b := from[start + k * jump]
	if fine & 3 == 0:
		return b
	var c := from[start + (k + 1) * jump]
	var a := from[start + maxi(k - 1, 0) * jump]
	var d := from[start + mini(k + 2, count - 1) * jump]
	var w := weights[fine & 3]
	return clampf(a * w[0] + b * w[1] + c * w[2] + d * w[3], minf(b, c), maxf(b, c))


## Taille les chemins et le lit de la rivière dans le terrain fin.
func _carve() -> void:
	road_gap.resize(wide * deep)
	road_gap.fill(INF)
	var target := PackedFloat32Array()
	target.resize(wide * deep)
	river_gap.resize(wide * deep)
	river_gap.fill(INF)
	var points: Array[Vector3] = []
	for c: int in map.river:
		@warning_ignore("integer_division")
		points.append(Vector3(world_x(c % map.w), maxf(cells[c], lake_level - 0.3), world_z(c / map.w)))
	river_line = smooth(points)
	for k: int in river_line.size() - 1:
		mark(river_line[k], river_line[k + 1], 1.6, 2.6, river_gap, target)
	river_top.resize(heights.size())
	for i: int in heights.size():
		river_top[i] = target[i] + RIVER_DEPTH if river_gap[i] < 1.7 else -INF
		if river_gap[i] < 2.6:
			heights[i] = minf(heights[i], lerpf(target[i], heights[i], smoothstep(0.0, 2.6, river_gap[i])))
	for k: int in river_line.size():
		river_line[k].y += RIVER_DEPTH
		var left := Vector2(river_line[k].x - river_line[-1].x, river_line[k].z - river_line[-1].z).length()
		river_line[k].y = lerpf(lake_level - 0.05, river_line[k].y, smoothstep(4.0, 16.0, left)) # elle glisse sous le lac, sans marche
	# Après la rivière : un chemin au bord de l'eau reste entier.
	var done := {}
	for kind: int in [1, 2]:
		for path: PackedInt32Array in (map.roads if kind == 1 else map.trails):
			for run: Array in dry_runs(path):
				var line := smooth(run)
				for k: int in line.size() - 1:
					var key := "%s%s" % [line[k], line[k + 1]]
					if not done.has(key):
						done[key] = true
						mark(line[k], line[k + 1], ROAD_HALF[kind], ROAD_FADE, road_gap, target)
	for i: int in heights.size():
		if road_gap[i] < ROAD_FADE:
			heights[i] = lerpf(target[i], heights[i], smoothstep(0.0, ROAD_FADE, road_gap[i]))


func _mark_decks() -> void:
	deck_gap.resize(wide * deep)
	deck_gap.fill(INF)
	deck_y.resize(wide * deep)
	for deck: Array in decks:
		var way: Vector3 = (deck[1] - deck[0]).normalized() * 1.5
		mark(deck[0] + way, deck[1] - way, 1.1, 5.0, deck_gap, deck_y)
	for i: int in heights.size():
		if deck_gap[i] < 3.0 and road_gap[i] > 0.0: # le sol ne dépasse pas du tablier
			heights[i] = minf(heights[i], lerpf(deck_y[i] - 0.4, heights[i], maxf(smoothstep(0.3, 3.0, deck_gap[i]), 1.0 - smoothstep(0.0, 2.0, road_gap[i]))))


## Le chemin coupé à chaque pont ou passerelle.
func dry_runs(path: PackedInt32Array) -> Array[Array]:
	var runs: Array[Array] = [[]]
	for k: int in path.size():
		if not levels.has(path[k]) or (k > 0 and _cell_gap(path[k - 1], path[k]) > MapBase.CELL_M * 1.5):
			runs.append([])
		if levels.has(path[k]):
			runs[-1].append(_road_point(path[k]))
	return runs


## Le point de chemin (ou de place) le plus proche, passerelles exclues.
func nearest_road(from: Vector3) -> Vector3:
	var best := Vector3(0, ground(0, 0), 0)
	var best_gap := INF
	for i: int in road_gap.size():
		if road_gap[i] > -0.5 or deck_gap[i] < 3.0:
			continue
		var at := fine_point(i)
		var gap := Vector2(at.x - from.x, at.z - from.z).length_squared()
		if gap < best_gap:
			best_gap = gap
			best = at
	return best


## Arrondit les angles en coupant deux fois chaque coin.
static func smooth(points: Array) -> Array[Vector3]:
	var line: Array[Vector3] = []
	line.assign(points)
	for _pass: int in 2:
		if line.size() < 3:
			return line
		var cut: Array[Vector3] = [line[0]]
		for k: int in line.size() - 1:
			if k > 0:
				cut.append(line[k].lerp(line[k + 1], 0.25))
			if k < line.size() - 2:
				cut.append(line[k].lerp(line[k + 1], 0.75))
		cut.append(line[-1])
		line = cut
	return line


## Note, pour chaque point fin proche du segment, l'écart à son bord et sa hauteur.
func mark(a: Vector3, b: Vector3, half: float, fade: float, gap: PackedFloat32Array, target: PackedFloat32Array) -> void:
	var reach := half + fade
	var ox := map.cx * MapBase.CELL_M
	var oz := map.cy * MapBase.CELL_M
	var x0 := maxi(0, ceili((minf(a.x, b.x) - reach + ox) / STEP))
	var x1 := mini(wide - 1, floori((maxf(a.x, b.x) + reach + ox) / STEP))
	var z0 := maxi(0, ceili((minf(a.z, b.z) - reach + oz) / STEP))
	var z1 := mini(deep - 1, floori((maxf(a.z, b.z) + reach + oz) / STEP))
	var wx := b.x - a.x
	var wz := b.z - a.z
	var long := maxf(wx * wx + wz * wz, 0.0001)
	for z: int in range(z0, z1 + 1):
		for x: int in range(x0, x1 + 1):
			var px := x * STEP - ox - a.x
			var pz := z * STEP - oz - a.z
			var t := clampf((px * wx + pz * wz) / long, 0.0, 1.0)
			px -= wx * t
			pz -= wz * t
			var d := sqrt(px * px + pz * pz) - half
			var i := z * wide + x
			if d < gap[i]:
				gap[i] = d
				target[i] = a.y + (b.y - a.y) * t


# --- Milieux -------------------------------------------------------------

## Le milieu en ce point, avec un bord irrégulier et pas un carré de 5 m.
func bio_at(x: float, z: float) -> int:
	return map.bio[cell_at(x + _tint.get_noise_2d(x, z) * 7.0, z + _tint.get_noise_2d(x + 300.0, z) * 7.0)]


## Pour `sols.gdshader` : part de sous-bois, forêt profonde, berge, marais. Le reste est de la prairie.
func soil(i: int) -> Color:
	var at := fine_point(i)
	var made := Color(0, 0, 0, 0)
	for corner: Vector2 in [Vector2(-1.8, -1.8), Vector2(1.8, -1.8), Vector2(-1.8, 1.8), Vector2(1.8, 1.8)]:
		match bio_at(at.x + corner.x, at.z + corner.y):
			MapBase.Bio.FOREST, MapBase.Bio.FIELD, MapBase.Bio.VILLAGE: made.r += 0.25
			MapBase.Bio.DEEP, MapBase.Bio.ROCK: made.g += 0.25
			MapBase.Bio.WATER: made.b += 0.25
			MapBase.Bio.MARSH: made.a += 0.25
	return made.lerp(Color(0, 0, 1, 0), smoothstep(3.0, 1.0, river_gap[i]))


## Un coin d'herbe de la place : loin du milieu, des chemins et des murs.
func is_green(x: float, z: float) -> bool:
	var i := fine_at(x, z)
	return green_square and minf(road_gap[i], site_gap[i]) > 0.7 and Vector2(x, z).length() + _tint.get_noise_2d(x * 3.0, z * 3.0) * 7.0 > 12.5


## Pour `sols.gdshader` : terre battue des chemins et des cours, puis roche nue des pentes.
func wear(i: int, up: float) -> Vector2:
	var at := fine_point(i)
	var kind := bio_at(at.x, at.z)
	var trodden := 1.0 - smoothstep(0.0, 1.3, minf(road_gap[i], site_gap[i]) + _tint.get_noise_2d(at.x, at.z))
	if (kind == MapBase.Bio.VILLAGE and not is_green(at.x, at.z)) or kind == MapBase.Bio.FIELD:
		trodden = 1.0
	return Vector2(trodden, smoothstep(0.86, 0.7, up))
