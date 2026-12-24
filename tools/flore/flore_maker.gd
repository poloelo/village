class_name FloreMaker
extends RefCounted
## Formes des nouvelles plantes : arbres en tubes et plans, touffes en plans croisés.
## Règle : 64 pixels par mètre partout (128 px = 2 m).

const TILE: float = 2.0 ## m couverts par une image de 128 px

var rng := RandomNumberGenerator.new()
var simple: bool = false ## même arbre, trois à cinq fois moins de triangles, pour ceux qu'on voit de loin
var _count: int = 0
var _wood := SurfaceTool.new()
var _leaf := SurfaceTool.new()


func _init(seed_value: int) -> void:
	rng.seed = seed_value
	_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)


## Chêne : tronc épais aux racines évasées, maîtresses branches qui sortent du tronc, houppier large fait de masses séparées.
func oak(tall: float) -> ArrayMesh:
	var fork := tall * 0.27
	_limb([Vector3(0, -0.3, 0), Vector3(0, 0.1, 0), Vector3(0.04, 0.6, 0), Vector3(0.14, fork * 0.75, 0.05), Vector3(0.08, fork * 1.15, 0), Vector3(-0.15, tall * 0.55, 0.1), Vector3(0.1, tall * 0.78, 0)],
		[0.95, 0.66, 0.46, 0.42, 0.36, 0.2, 0.05], 9, 2)
	for k: int in 5:
		var around := k * TAU / 5.0 + 0.4
		_limb([Vector3(0, 0.55, 0), Vector3(cos(around) * 0.6, 0.18, sin(around) * 0.6), Vector3(cos(around) * 1.25, -0.25, sin(around) * 1.25)], [0.24, 0.19, 0.06], 5, 1)
	var core := Vector3(0, tall * 0.58, 0)
	for k: int in 7:
		var around := k * TAU / 7.0 + rng.randf_range(-0.2, 0.2)
		var reach := tall * rng.randf_range(0.25, 0.33)
		var high := tall * (rng.randf_range(0.46, 0.52) if k % 2 else rng.randf_range(0.6, 0.67))
		var end := Vector3(cos(around) * reach, high, sin(around) * reach)
		var from := fork * rng.randf_range(0.72, 1.05)
		_limb([Vector3(0.1, from, 0.03), Vector3(end.x * 0.4, lerpf(from, high, 0.5), end.z * 0.4), end * Vector3(0.88, 1, 0.88)], [0.26, 0.16, 0.05], 6, 1)
		_mass(end + Vector3.UP * 0.3, Vector3(1.75, 1.25, 1.75) * tall * 0.1, 12, core)
	for k: int in 3:
		var around := k * TAU / 3.0 + 0.9
		_mass(Vector3(cos(around) * tall * 0.13, tall * 0.76, sin(around) * tall * 0.13), Vector3(1.6, 1.15, 1.6) * tall * 0.1, 10, core)
	_mass(Vector3(0.1, tall * 0.88, 0), Vector3(1.35, 0.95, 1.35) * tall * 0.1, 8, core)
	_wood.generate_normals()
	return _leaf.commit(_wood.commit())


## Feuillu : un tronc qui monte, des branches qui se divisent deux fois, et des rameaux au bout.
## `clear` : part du tronc sans branche. `spread` : demi-largeur du houppier, en part de la hauteur. `limbs` : maîtresses branches.
func broadleaf(tall: float, clear: float, spread: float, limbs: int, stout: float = 0.025) -> ArrayMesh:
	var thick := tall * stout
	var trunk: Array[Vector3] = [Vector3(0, -0.4, 0), Vector3(0, 0.12, 0), Vector3(0, 0.8, 0)]
	var drift := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * tall * 0.012
	for k: int in range(1, 9): # il ondule, de plus en plus vers le haut
		drift = drift.rotated(Vector3.UP, rng.randf_range(-1.3, 1.3))
		trunk.append(Vector3(trunk[-1].x, 0.8 + (tall * 0.95 - 0.8) * k / 8.0, trunk[-1].z) + drift * (0.6 + k * 0.22))
	var radii: Array[float] = [thick * 2.0, thick * 1.45, thick]
	for k: int in range(1, 9):
		radii.append(maxf(0.02, thick * 0.92 * pow(1.0 - k / 8.4, 0.8)))
	_limb(trunk, radii, 9, 1)
	for k: int in 5: # racines
		var out := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 5.0 + rng.randf_range(-0.3, 0.3))
		_limb([Vector3(0, thick * 1.05, 0), out * thick * 1.45 + Vector3(0, thick * 0.4, 0), out * thick * rng.randf_range(3.2, 4.6) + Vector3(0, -0.2, 0)], [thick * 0.62, thick * 0.42, 0.04], 5, 1)
	var crown := Vector3(trunk[6].x, tall * (clear + 1.0) * 0.5, trunk[6].z)
	var size := Vector3(tall * spread, tall * (1.0 - clear) * 0.55, tall * spread)
	var turn := rng.randf() * TAU
	for k: int in limbs:
		var up := (k + rng.randf_range(0.2, 0.8)) / limbs # 0 en bas du houppier, 1 à la cime
		turn += 2.4 + rng.randf_range(-0.35, 0.35)
		var from := _along(trunk, (tall * lerpf(clear, 0.93, up) - 0.8) / (tall * 0.95 - 0.8))
		var long := tall * spread * pow(sin(PI * lerpf(0.2, 0.93, up)), 0.7) * rng.randf_range(0.8, 1.15)
		var rise := lerpf(0.12, 1.05, up) + rng.randf_range(-0.12, 0.12)
		var way := Vector3.RIGHT.rotated(Vector3.UP, turn) * cos(rise) + Vector3.UP * sin(rise)
		var limb := _grow(from, way, long, 5, 0.17, 0.1)
		var base := maxf(0.035, thick * 0.52 * (1.0 - up * 0.6))
		_limb(limb, [base, base * 0.78, base * 0.58, base * 0.4, base * 0.24, 0.012], 5, 1)
		_spray(limb[5], (limb[5] - limb[4]).normalized(), 1.0, crown, size)
		var count := clampi(roundi(long * 1.5), 3, 7)
		for n: int in count: # branches secondaires, d'un côté puis de l'autre
			var at := lerpf(0.26, 0.92, float(n) / (count - 1))
			var root := _along_all(limb, at)
			var ahead := (_along_all(limb, minf(at + 0.1, 1.0)) - _along_all(limb, at - 0.1)).normalized()
			var side := ahead.rotated(Vector3.UP, (1.0 if n % 2 else -1.0) * rng.randf_range(0.7, 1.25)) + Vector3.UP * rng.randf_range(-0.25, 0.45)
			var reach := maxf(0.9, long * rng.randf_range(0.42, 0.62) * (1.2 - at * 0.6))
			var twig := _grow(root, side.normalized(), reach, 2, 0.25, 0.08)
			_limb(twig, [base * 0.36, base * 0.2, 0.006], 3, 1)
			_spray(twig[2], (twig[2] - twig[1]).normalized(), 0.95, crown, size)
			for m: int in 4: # rameaux de part et d'autre, dessus et dessous
				var half := 1.0 if m % 2 else -1.0
				_spray(_along_all(twig, 0.3 + m * 0.18), ((twig[2] - twig[0]).normalized().rotated(Vector3.UP, half * rng.randf_range(0.6, 1.15)) + Vector3.UP * rng.randf_range(-0.35, 0.45)).normalized(), 0.85, crown, size)
	_spray(trunk[-1], Vector3.UP, 0.9, crown, size)
	_wood.generate_normals()
	return _leaf.commit(_wood.commit())


## Buisson : des tiges qui partent du pied, garnies jusqu'en bas.
func shrub(tall: float, stems: int) -> ArrayMesh:
	var crown := Vector3(0, tall * 0.35, 0)
	var size := Vector3(tall * 0.8, tall * 0.75, tall * 0.8)
	for k: int in stems:
		var out := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / stems + rng.randf_range(-0.4, 0.4))
		var stem := _grow(out * 0.1 + Vector3.DOWN * 0.1, (out * rng.randf_range(0.3, 1.0) + Vector3.UP).normalized(), tall * rng.randf_range(0.6, 0.8), 3, 0.25, 0.0)
		_limb(stem, [0.035, 0.026, 0.016, 0.004], 3, 1)
		_spray(stem[3], (stem[3] - stem[2]).normalized(), tall * 0.32, crown, size)
		for n: int in 4:
			_spray(_along_all(stem, 0.15 + n * 0.22), (out.rotated(Vector3.UP, rng.randf_range(-1.4, 1.4)) + Vector3.UP * rng.randf_range(0.0, 0.7)).normalized(), tall * 0.34, crown, size)
	_wood.generate_normals()
	return _leaf.commit(_wood.commit())


## Branche qui serpente et finit par chercher la lumière.
func _grow(from: Vector3, way: Vector3, long: float, steps: int, wander: float, light: float) -> Array[Vector3]:
	var made: Array[Vector3] = [from]
	for k: int in steps:
		made.append(made[-1] + way * long / steps)
		way = (way + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.7, 0.7), rng.randf_range(-1, 1)) * wander + Vector3.UP * light).normalized()
	return made


func _along_all(points: Array[Vector3], at: float) -> Vector3:
	var place := clampf(at, 0.0, 1.0) * (points.size() - 1)
	var k := mini(int(place), points.size() - 2)
	return points[k].lerp(points[k + 1], place - k)


## Point du tronc, au-dessus de son pied évasé.
func _along(trunk: Array[Vector3], at: float) -> Vector3:
	return _along_all(trunk.slice(2), at)


## Rameau : un plan attaché par sa tige, presque à plat, cassé au milieu, dont le bout retombe.
func _spray(at: Vector3, way: Vector3, scale: float, crown: Vector3, size: Vector3) -> void:
	way = (way + Vector3.UP * rng.randf_range(-0.25, 0.2)).normalized()
	var long := 1.75 * scale * rng.randf_range(0.85, 1.15) * (1.65 if simple else 1.0)
	var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized().rotated(way, rng.randf_range(-0.75, 0.75))
	var face := side.cross(way).normalized()
	face *= signf(face.y) if absf(face.y) > 0.01 else 1.0
	var start := at - way * long * 0.12
	var rows: Array[Vector3] = [start, start + way * long * 0.5 + face * long * 0.06, start + way * long + Vector3.DOWN * long * 0.16]
	if simple:
		rows.remove_at(1)
	var half := side * long * 0.5 * (1.0 if rng.randf() < 0.5 else -1.0)
	var out := (start + way * long * 0.5 - crown) / size # 1 au bord du houppier
	var normal := (out.normalized() + face * 0.55 + Vector3.UP * 0.2).normalized()
	var light := clampf(0.1 + 0.55 * out.length() + 0.4 * out.y, 0.03, 0.95)
	_count += 1
	if simple and _count % 3:
		return
	for k: int in rows.size() - 1:
		for p: Array in [[k, -1], [k + 1, -1], [k + 1, 1], [k, -1], [k + 1, 1], [k, 1]]:
			var along: float = float(p[0]) / (rows.size() - 1)
			var droop := face * long * -0.07 # les bords tombent un peu
			_point(rows[p[0]] + half * p[1] + droop, Vector2(0.5 + 0.5 * p[1], 1.0 - along), normal, clampf(light + (along - 0.5) * 0.2, 0.0, 1.0), 0.4 + along * 0.6)


## Sapin de forêt : tronc nu et branches mortes en bas, étages irréguliers qui retombent, pointe maigre.
func fir(tall: float, lowest: float = 0.14) -> ArrayMesh:
	var thick := tall * 0.024
	_limb([Vector3(0, -0.4, 0), Vector3(0, 0.15, 0), Vector3(0, 0.9, 0), Vector3(0.05, tall * 0.5, 0), Vector3(0, tall * 0.98, 0)], [thick * 2.1, thick * 1.5, thick * 1.1, thick * 0.65, 0.02], 8, 1)
	var bare := tall * rng.randf_range(lowest, lowest + 0.1)
	for k: int in 7: # bois mort
		var out := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4)
		var y := lerpf(1.6, bare * 1.1, k / 6.0)
		_limb([Vector3(0, y, 0), out * rng.randf_range(0.6, 1.3) + Vector3(0, y - rng.randf_range(0.0, 0.3), 0)], [0.035, 0.008], 3, 1)
	var y := bare
	var turn := 0.0
	while y < tall * 0.97:
		var up := (y - bare) / (tall - bare)
		var long := (tall * 0.21 * pow(1.0 - up, 0.8) + 0.35) * (0.75 + 0.25 * minf(1.0, up * 6.0))
		var count := 6 if up < 0.55 else (5 if up < 0.85 else 3)
		for n: int in count:
			turn += TAU / count + rng.randf_range(-0.25, 0.25)
			_bough(Vector3(0, y + rng.randf_range(-0.2, 0.2), 0), Vector3.RIGHT.rotated(Vector3.UP, turn), long * rng.randf_range(0.7, 1.15), lerpf(-0.42, 0.25, up) + rng.randf_range(-0.12, 0.12), up)
		turn += 0.5
		y += lerpf(tall * 0.062, tall * 0.035, up) * rng.randf_range(0.8, 1.25)
	for k: int in 2: # la flèche
		var side := Vector3.RIGHT.rotated(Vector3.UP, k * PI * 0.5) * 0.32
		for corner: Vector2 in [Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(1, 0)]:
			_point(Vector3(0, tall * 0.94 + corner.y * 1.1, 0) + side * corner.x, Vector2(corner.x * 0.5 + 0.5, 1.0 - corner.y), Vector3.UP, 1.0, 0.6)
	_wood.generate_normals()
	return _leaf.commit(_wood.commit())


## Branche de sapin : deux demi-plans en toit, cassés au milieu pour retomber.
func _bough(from: Vector3, way: Vector3, long: float, slope: float, up: float) -> void:
	var side := way.cross(Vector3.UP) * long * 0.46
	var knee := from + way * long * 0.5 + Vector3.UP * long * 0.5 * (slope + 0.16)
	var end := from + way * long + Vector3.UP * long * (slope - 0.08)
	var roll := Vector3.UP * long * 0.17
	var normal := (way * 0.8 + Vector3.UP * 0.8).normalized()
	var rows: Array[Vector3] = [from, knee, end]
	if simple:
		rows = [from, end]
	for k: int in rows.size() - 1:
		for half: int in [-1, 1]:
			for p: Array in [[k, 0], [k + 1, 0], [k + 1, 1], [k, 0], [k + 1, 1], [k, 1]]:
				var along: float = float(p[0]) / (rows.size() - 1)
				_point(rows[p[0]] + (side * half - roll) * p[1], Vector2(0.5 + 0.5 * half * p[1], 1.0 - along), normal, clampf(0.12 + along * 0.62 + up * 0.35, 0.0, 1.0), along)


## Touffe d'herbe haute : trois plans croisés, un peu penchés. L'image a deux moitiés, nue et fleurie :
## un seul plan porte les fleurs, et un plan sur deux est retourné, sinon la touffe fait papillon.
func tuft(flowered: bool, tall: float = 1.5) -> ArrayMesh:
	var wide := tall * 2.0 / 3.0
	for k: int in 3:
		var side := Vector3.RIGHT.rotated(Vector3.UP, k * PI / 3.0 + rng.randf_range(-0.2, 0.2))
		var out := side.cross(Vector3.UP)
		var from := out * rng.randf_range(-0.14, 0.14) + side * rng.randf_range(-0.12, 0.12)
		var lean := out * rng.randf_range(-0.2, 0.2)
		var size := 1.0 - k * 0.09
		var half := 0.5 if flowered and k == 0 else 0.0
		for step: int in 2: # deux étages : la touffe plie au lieu de basculer
			var low := step * 0.5
			var high := low + 0.5
			for corner: Vector2 in [Vector2(0, low), Vector2(0, high), Vector2(1, high), Vector2(0, low), Vector2(1, high), Vector2(1, low)]:
				var at := from + side * (corner.x - 0.5) * wide * size + Vector3.UP * corner.y * tall * size + lean * corner.y * corner.y
				var u := corner.x if k % 2 == 0 else 1.0 - corner.x
				_point(at, Vector2(half + u * 0.5, 1.0 - corner.y), (Vector3.UP * 2.0 + at * Vector3(1, 0, 1)).normalized(), 0.35 + 0.65 * corner.y, corner.y * corner.y)
	return _leaf.commit()


## Touffe en éventail : trois plans de 1,2 m sur 1,2 m, moitié `half` de l'image, un peu couchés vers dehors.
func fan(half: int) -> ArrayMesh:
	for k: int in 3:
		var side := Vector3.RIGHT.rotated(Vector3.UP, k * PI / 3.0 + rng.randf_range(-0.2, 0.2))
		var lean := side.cross(Vector3.UP) * rng.randf_range(0.1, 0.35) * (1.0 if k % 2 else -1.0)
		for step: int in 2:
			for corner: Vector2 in [Vector2(0, 0), Vector2(0, 0.5), Vector2(1, 0.5), Vector2(0, 0), Vector2(1, 0.5), Vector2(1, 0)]:
				var up := corner.y + step * 0.5
				var at := side * (corner.x - 0.5) * 1.2 + Vector3.UP * up * 1.2 + lean * up * up
				var u := corner.x if k % 2 == 0 else 1.0 - corner.x
				_point(at, Vector2((half + u) * 0.5, 1.0 - up), Vector3.UP, 0.25 + 0.75 * minf(1.0, up * 1.6), up * up)
	return _leaf.commit()


## Touffe de la planche herbes.png (4 x 2 cases). `share` : part de la case utilisée en hauteur ; les tapis n'en prennent que le bas.
func herb(cell: int, tall: float, planes: int = 3, share: float = 1.0) -> ArrayMesh:
	var wide := tall / share
	@warning_ignore("integer_division")
	var corner_uv := Vector2(cell % 4, cell / 4) * Vector2(0.25, 0.5)
	for k: int in planes:
		var side := Vector3.RIGHT.rotated(Vector3.UP, k * PI / planes + rng.randf_range(-0.2, 0.2))
		var out := side.cross(Vector3.UP)
		var from := out * rng.randf_range(-0.12, 0.12) * wide
		var lean := out * rng.randf_range(0.08, 0.28) * tall * (1.0 if k % 2 else -1.0)
		var steps := 2 if share > 0.5 else 1
		for step: int in steps:
			for corner: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]:
				var up := (corner.y + step) / steps
				var u := corner.x if k % 2 == 0 else 1.0 - corner.x
				var uv := corner_uv + Vector2(lerpf(0.004, 0.246, u), 0.498 - up * share * 0.494)
				_point(from + side * (corner.x - 0.5) * wide + Vector3.UP * up * tall + lean * up * up, uv, Vector3.UP, 0.25 + 0.75 * minf(1.0, up * 1.6), up * up)
	return _leaf.commit()


## Masse de feuillage : des plans sur une boule aplatie, tournés vers dehors. Clair dessus, sombre dessous et au cœur.
func _mass(at: Vector3, size: Vector3, count: int, core: Vector3) -> void:
	for k: int in count:
		var y := 1.0 - 1.75 * (k + 0.5) / count
		var around := k * 2.39996 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(around) * sqrt(1.0 - y * y), y, sin(around) * sqrt(1.0 - y * y))
		var middle := at + out * size * rng.randf_range(0.5, 0.85)
		var face := (out * Vector3(1, 0.7, 1) + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.0, 0.5), rng.randf_range(-0.5, 0.5))).normalized()
		var right := Vector3.UP.cross(face).normalized().rotated(face, rng.randf_range(-0.6, 0.6)) # le haut de l'image reste en haut : sa lumière aussi
		var half := TILE * 0.5 * rng.randf_range(0.95, 1.2)
		var normal := ((middle - core).normalized() + out * 0.8 + Vector3.UP * 0.3).normalized()
		var light := clampf(0.5 + 0.38 * out.y + 0.22 * (middle - core).normalized().y, 0.05, 1.0)
		var up := face.cross(right) * half
		right *= half * (1.0 if rng.randf() < 0.5 else -1.0)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
			_point(middle + right * corner.x + up * corner.y, Vector2(corner.x + 1.0, 1.0 - corner.y) * 0.5, normal, clampf(light + corner.y * 0.12, 0.0, 1.0), 1.0)


func _point(at: Vector3, uv: Vector2, normal: Vector3, light: float, supple: float) -> void:
	_leaf.set_color(Color(light, 0, 0, supple))
	_leaf.set_uv(uv)
	_leaf.set_normal(normal)
	_leaf.add_vertex(at)


## Tube effilé qui passe par tous les points, avec l'écorce enroulée `turns` fois autour.
func _limb(points: Array, radii: Array, sides: int, turns: int) -> void:
	var side := Vector3.RIGHT
	var before := PackedVector3Array()
	var v := rng.randf()
	var skip := 1
	if simple:
		skip = 2 if sides > 5 else 1
		if radii[0] < 0.09:
			return
	_wood.set_smooth_group(0)
	for k: int in points.size():
		var way: Vector3 = (points[mini(k + 1, points.size() - 1)] - points[maxi(k - 1, 0)]).normalized()
		side = side - way * side.dot(way)
		side = side.normalized() if side.length() > 0.1 else way.cross(Vector3.FORWARD).normalized()
		var ring := PackedVector3Array()
		for n: int in sides:
			ring.append(points[k] + side.rotated(way, n * TAU / sides) * radii[k] * (rng.randf_range(0.9, 1.1) if sides > 6 else 1.0))
		if skip > 1: # les mêmes tirages, un côté sur deux
			ring = PackedVector3Array(range(0, sides - 1, 2).map(func(n: int) -> Vector3: return ring[n]))
		if k > 0:
			var next := v + (points[k] as Vector3).distance_to(points[k - 1]) / TILE
			for n: int in ring.size():
				var m := (n + 1) % ring.size()
				var u := float(n) / ring.size() * turns
				var w := float(n + 1) / ring.size() * turns
				for p: Array in [[before[n], u, v], [ring[m], w, next], [before[m], w, v], [before[n], u, v], [ring[n], u, next], [ring[m], w, next]]:
					_wood.set_uv(Vector2(p[1], -p[2]))
					_wood.add_vertex(p[0])
			v = next
		before = ring
