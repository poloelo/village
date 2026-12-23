class_name MapBiomes
extends MapTerrain
## Forêt, clairières, roche, marais.

var _clear: Array[Dictionary] = []
var _clear_fields: Dictionary
var _clear_walnut: Dictionary
var _clear_far: Dictionary


func _add_clearing(r0: float, r1: float, rad: float, min_turn: float) -> Dictionary:
	for _try: int in 60:
		var a := dice.next() * PI * 2.0
		var r := rr(r0, r1)
		var x := cx + DetMath.cosine(a) * r
		var y := cy + DetMath.sine(a) * r
		if x < 5.0 or y < 5.0 or x > w - 6 or y > h - 6 or rel_of(x, y) > rock_line - 0.15:
			continue
		if _clear.any(func(c: Dictionary) -> bool: return turn_between(DetMath.angle(c.y - cy, c.x - cx), a) < min_turn):
			continue
		var made := {"x": x, "y": y, "r": rad, "d": r}
		_clear.append(made)
		return made
	return {}


func _paint_biomes() -> void:
	_clear_fields = _add_clearing(o.fields_min * k_far, o.fields_max * k_far, rr(6.5, 8) * k_size, 0.0)
	_clear_walnut = _add_clearing(o.walnut_min * k_far, o.walnut_max * k_far, rr(4, 5.2) * k_size, 1.4)
	_clear_far = _add_clearing(o.far_min * k_far, o.far_max * k_far, rr(5, 6.5) * k_size, 0.9)
	var rank := PackedFloat32Array() # ordre des cases dans leur anneau
	rank.resize(n)
	var depth := PackedFloat32Array()
	depth.resize(n)
	var land := PackedInt32Array()
	for y: int in h:
		for x: int in w:
			var i := y * w + x
			if water[i]:
				bio[i] = Bio.WATER
				continue
			var rel := rel_of(x, y)
			var rock := rock_line + 0.14 * nc.fbm(x / (14.0 * k_far), y / (14.0 * k_far), 3)
			if wall[i] or rel > rock or (o.strata <= 0.0 and slope[i] > 1.05):
				bio[i] = Bio.ROCK
				continue
			var sum := 0.0
			var count := 0
			for ny: int in range(y - 3, y + 4, 3):
				for nx: int in range(x - 3, x + 4, 3):
					if inside(nx, ny):
						sum += high[ny * w + nx]
						count += 1
			var hollow := clampf((sum / count - high[i]) * 40.0, -1.0, 1.0)
			var forced := rel > rock - 0.05
			for c: Dictionary in _clear:
				if DetMath.hypot(x - c.x, y - c.y) / (c.r * (1.0 + 0.3 * nc.at(x / 4.0 + 9.0, y / 4.0 + 3.0))) < 1.0:
					forced = true
			rank[i] = -9.0 if forced else nb.fbm(x / (11.0 * k_size) + 31.0, y / (11.0 * k_size) + 17.0, 4) \
				+ 0.2 * clampf(side * lat_of(x, y), -1.0, 1.0) + 0.25 * hollow + 0.15 * smoothstep(0.05, 0.4, slope[i])
			depth[i] = nd.fbm(x / (10.0 * k_size) + 5.0, y / (10.0 * k_size) + 11.0, 3) \
				+ 0.75 * smoothstep(12.0 * k_far, 46.0 * k_far, from_c[i]) + 0.2 * hollow
			land.append(i)
	_grow_forest(land, rank, depth)
	for y: int in h:
		for x: int in w:
			if DetMath.hypot(x - _pond.x, y - _pond.y) < _pond_r + 2.2 and bio[at(x, y)] != Bio.WATER:
				bio[at(x, y)] = Bio.MARSH
	if o.strata > 0.0 or o.ridges > 0:
		for y: int in h:
			for x: int in w:
				var here := hm[at(x, y)]
				if near(x, y, 1, func(j: int) -> bool: return absf(hm[j] - here) > 5.5):
					bare[at(x, y)] = 1


## Densité voulue à cette distance de la place, avant réglage du total.
func _density(d: float) -> float:
	return 0.0 if d < o.forest_start * k_far else DetMath.power(smoothstep(o.forest_start * k_far, o.forest_full * k_far, d), 0.6)


## La densité de chaque anneau est fixée ; le bruit choisit seulement quelles cases y sont boisées.
func _grow_forest(land: PackedInt32Array, rank: PackedFloat32Array, depth: PackedFloat32Array) -> void:
	var rings: Dictionary[int, PackedInt32Array] = {}
	for i: int in land:
		var b := int(floorf(from_c[i] / 3.0))
		if not rings.has(b):
			rings[b] = PackedInt32Array()
		rings[b].append(i)
	var wish: Array[float] = []
	var top: Array[float] = []
	var size: Array[int] = []
	for b: int in rings:
		wish.append(_density(b * 3 + 1.5))
		top.append(0.995 if b * 3 > 21.0 * k_far else 0.96)
		size.append(rings[b].size())
	var low := 0.3
	var high_k := 4.0
	var k := 1.0
	for _step: int in 30:
		k = (low + high_k) / 2.0
		var total := 0.0
		for r: int in wish.size():
			total += size[r] * minf(top[r], k * wish[r])
		if total / land.size() < o.forest:
			low = k
		else:
			high_k = k
	var wooded := PackedByteArray()
	wooded.resize(n)
	var bits := rank.to_byte_array().to_int32_array()
	var r := 0
	for b: int in rings:
		# Tri décroissant et stable : la valeur d'abord, puis l'ordre des cases.
		var keys := PackedInt64Array()
		for i: int in rings[b]:
			var order := bits[i] if bits[i] >= 0 else -(bits[i] & 0x7FFFFFFF)
			keys.append(-order * 0x100000 + i)
		keys.sort()
		for j: int in DetMath.round_up(size[r] * minf(top[r], k * wish[r])):
			var i := keys[j] & 0xFFFFF
			if rank[i] > -9.0:
				wooded[i] = 1
		r += 1
	var depths := PackedFloat32Array()
	for i: int in land:
		if wooded[i]:
			depths.append(depth[i])
	depths.sort()
	var limit := INF
	if not depths.is_empty():
		var wanted := mini(depths.size(), DetMath.round_up(o.deep_forest * land.size()))
		limit = depths[clampi(depths.size() - wanted, 0, depths.size() - 1)]
	for i: int in land:
		if wooded[i]:
			bio[i] = Bio.DEEP if depth[i] >= limit else Bio.FOREST
		else:
			@warning_ignore("integer_division")
			bio[i] = Bio.ALPAGE if rel_of(i % w, i / w) > rock_line - 0.2 else Bio.MEADOW
