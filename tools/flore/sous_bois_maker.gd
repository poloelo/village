extends "res://tools/village/cottage_maker.gd"
## Formes du sous-bois : fougères, ronces, lierre, fleurs, souches, troncs couchés, champignons, nénuphars, pierres.

const MOSS := Color(0.26, 0.28, 0.18)
const CUT := Color(0.60, 0.50, 0.37) ## bois coupé


## Point d'une feuille : `light` 0 au cœur, 1 au soleil ; `supple` au vent.
func _leaf(matter: String, at: Vector3, normal: Vector3, uv: Vector2, light: float, supple: float) -> void:
	var tool := _tool(matter)
	tool.set_normal(normal)
	tool.set_uv(uv)
	tool.set_color(Color(clampf(light, 0, 1), 0, 0, supple))
	tool.add_vertex(at)


## Palme : une bande qui monte puis retombe. `rise` en radians au départ, `fall` ce qu'elle perd jusqu'au bout.
func _frond(matter: String, from: Vector3, around: float, long: float, wide: float, rise: float, fall: float, steps: int = 5) -> void:
	var out := Vector3(sin(around), 0, cos(around))
	var side := Vector3(out.z, 0, -out.x) * wide * 0.5
	var at := from
	var rows: Array[Array] = []
	for k: int in steps + 1:
		var t := float(k) / steps
		var tilt := rise - fall * t
		rows.append([at, (Vector3.UP * cos(tilt) - out * sin(tilt)).normalized(), t])
		at += (out * cos(tilt) + Vector3.UP * sin(tilt)) * long / steps
	for k: int in steps:
		for half: float in [-1.0, 1.0]: # pliée au milieu : les bords tombent
			for p: Array in [[k, 0.0], [k + 1, 0.0], [k + 1, 1.0], [k, 0.0], [k + 1, 1.0], [k, 1.0]]:
				var row := rows[p[0]]
				var spot: Vector3 = row[0] + side * half * p[1] - row[1] * wide * 0.12 * p[1]
				_leaf(matter, spot, ((row[1] as Vector3) + Vector3.UP + side.normalized() * half * 0.3).normalized(), Vector2(0.5 + half * p[1] * 0.5, 1.0 - row[2]), 0.2 + row[2] * 0.75, row[2] * row[2])


func fern(title: String, count: int, long: float) -> StaticBody3D:
	begin(title)
	for k: int in count:
		var inner := k % 3 == 2 # les jeunes, au cœur, plus droites
		_frond("fougere", Vector3.DOWN * 0.04, k * 2.4 + rng.randf_range(-0.25, 0.25), long * rng.randf_range(0.8, 1.1) * (0.75 if inner else 1.0), long * 0.4, rng.randf_range(1.15, 1.35) if inner else rng.randf_range(0.8, 1.1), rng.randf_range(1.0, 1.5))
	return finish()


func bramble(title: String, count: int, long: float) -> StaticBody3D:
	begin(title)
	for k: int in count:
		var around := k * 2.4 + rng.randf_range(-0.3, 0.3)
		_frond("ronce", Vector3(sin(around), 0, cos(around)) * rng.randf_range(0.0, long * 0.3) + Vector3.DOWN * 0.08, around + rng.randf_range(-0.6, 0.6), long * rng.randf_range(0.8, 1.25), long * 0.75, rng.randf_range(0.9, 1.4), rng.randf_range(1.3, 2.0), 4)
	return finish()


## Des fleurs de talus : plans croisés. `cell` : 0 digitale, 1 marguerite, 2 lavande, 3 coquelicot.
func bloom(at: Vector3, cell: int, tall: float) -> void:
	for k: int in 3:
		var side := Vector3.RIGHT.rotated(Vector3.UP, k * PI / 3.0 + rng.randf_range(-0.2, 0.2)) * tall * 0.25
		var lean := side.cross(Vector3.UP) * rng.randf_range(-0.3, 0.3)
		for p: Vector2 in [Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(1, 0)]:
			_leaf("fleurs", at + side * p.x + (Vector3.UP * tall + lean) * p.y, Vector3.UP, Vector2((cell + 0.5 + p.x * 0.49 * (1.0 if k % 2 else -1.0)) * 0.25, 0.995 - p.y * 0.98), 0.35 + 0.65 * p.y, p.y * 0.8)


func flowers(title: String, cell: int, tall: float, count: int) -> StaticBody3D:
	begin(title)
	for k: int in count:
		bloom(Vector3(sin(k * 2.4), 0, cos(k * 2.4)) * sqrt(k) * tall * 0.26, cell, tall * rng.randf_range(0.8, 1.15))
	return finish()


## Lierre à plat contre un mur (z = 0, vers +z), assez loin pour couvrir les poutres.
func ivy_wall(title: String, wide: float, high: float) -> StaticBody3D:
	begin(title)
	for layer: int in 3:
		var w: float = wide * [1.0, 0.75, 0.6][layer]
		var h: float = high * [0.8, 1.0, 0.55][layer]
		var shift: float = wide * [0.0, 0.12, -0.18][layer]
		for n: int in 4:
			for m: int in 4:
				for p: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
					var u := (n + p.x) / 4.0
					var v := (m + p.y) / 4.0
					var bump := 0.05 * sin(u * 9.0 + layer * 2.0) * cos(v * 7.0 + layer)
					_leaf("lierre", Vector3((u - 0.5) * w + shift, v * h - 0.1, 0.24 + layer * 0.05 + bump), Vector3(sin(u * 9.0) * 0.4, 0.5, 1).normalized(), Vector2(u if layer % 2 else 1.0 - u, 1.0 - v), 0.35 + 0.4 * v + layer * 0.12, 0.15)
	return finish()


## Lierre autour d'un tronc.
func ivy_trunk(title: String, radius: float, high: float) -> StaticBody3D:
	begin(title)
	for layer: int in 2:
		for n: int in 10:
			for m: int in 3:
				for p: Vector2i in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
					var a := (n + p.x) / 10.0 * TAU + layer * 1.3
					var v := (m + p.y) / 3.0
					var out := Vector3(sin(a), 0, cos(a))
					_leaf("lierre", out * (radius * (1.25 - 0.25 * minf(v * 3.0, 1.0)) + 0.04 + layer * 0.06) + Vector3.UP * v * high * (1.0 - layer * 0.35), out, Vector2((n + p.x) / 5.0 * 0.98, 1.0 - v), 0.3 + 0.3 * v + layer * 0.2, 0.1)
	return finish()


# --- Bois mort ---------------------------------------------------------------

## Tube courbe et cabossé qui passe par tous les points. `top_moss` : mousse posée dessus, de 0 à 1.
func limb(points: Array[Vector3], radii: Array[float], matter: String, tint: Color, sides: int = 9, top_moss: float = 0.0) -> void:
	var tool := _tool(matter)
	var tile := TILE[matter]
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 1.3
	var rings: Array[Array] = []
	var side := Vector3.RIGHT
	var v := rng.randf()
	for k: int in points.size():
		var way := (points[mini(k + 1, points.size() - 1)] - points[maxi(k - 1, 0)]).normalized()
		side = side - way * side.dot(way)
		side = side.normalized() if side.length() > 0.1 else way.cross(Vector3.FORWARD).normalized()
		if k > 0:
			v += points[k].distance_to(points[k - 1]) / tile
		var ring: Array = []
		for n: int in sides + 1:
			var out := side.rotated(way, float(n % sides) / sides * TAU)
			ring.append([points[k] + out * radii[k] * (1.0 + noise.get_noise_3dv(points[k] + out * 0.6) * 0.3), out, Vector2(float(n) / sides, -v)])
		rings.append(ring)
	for k: int in rings.size() - 1:
		for n: int in sides:
			var p := [rings[k][n], rings[k + 1][n], rings[k + 1][n + 1], rings[k][n + 1]]
			_quad(tool, p.map(func(r: Array) -> Vector3: return r[0]), p.map(func(r: Array) -> Vector3: return r[1]), p.map(func(r: Array) -> Vector2: return r[2]), [tint, tint, tint, tint], [1, 1, 1, 1])
			if top_moss > 0.0 and radii[k] > 0.08: # la mousse, un coussin par-dessus
				var out: Vector3 = (p[0][1] + p[2][1]) * 0.5
				if out.y > 0.25 and noise.get_noise_3dv(p[0][0] * 1.4 + Vector3(9, 0, 0)) < top_moss - 0.62:
					var tones := p.map(func(r: Array) -> Color: return MOSS * (0.75 + 0.45 * maxf(r[1].y, 0.0)))
					_quad(_tool("enduit"), p.map(func(r: Array) -> Vector3: return r[0] + r[1] * 0.025), p.map(func(r: Array) -> Vector3: return r[1]), p.map(func(r: Array) -> Vector2: return r[2] * 2.0), tones, [1, 1, 1, 1])


## Bout coupé : cernes clairs, face à `way`.
func _cut(at: Vector3, way: Vector3, radius: float) -> void:
	tube(Transform3D(Basis(Quaternion(Vector3.UP, way.normalized())), at), radius, 0.02, "bois", CUT, radius * 0.96, 12)


func stump(title: String, radius: float, high: float, matter: String) -> StaticBody3D:
	begin(title)
	limb([Vector3.DOWN * 0.25, Vector3(0, 0.08, 0), Vector3(0, high * 0.5, 0), Vector3(0.02, high, 0)], [radius * 1.9, radius * 1.5, radius * 1.1, radius], matter, Color.WHITE, 11, 0.45)
	_cut(Vector3(0.02, high, 0), Vector3.UP, radius * 0.99)
	for k: int in 6:
		var out := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 6.0 + rng.randf_range(-0.3, 0.3))
		limb([out * radius * 0.7 + Vector3.UP * radius * 0.8, out * radius * 1.8 + Vector3.UP * radius * 0.25, out * radius * rng.randf_range(2.6, 3.8) + Vector3.DOWN * 0.18], [radius * 0.5, radius * 0.36, 0.03], matter, Color.WHITE, 6, 0.5)
	for k: int in 3:
		var a := rng.randf() * TAU
		_mushroom(Vector3(cos(a), 0, sin(a)) * radius * rng.randf_range(1.7, 2.2), rng.randf_range(0.09, 0.14), 1)
	_round(Vector3(0, high * 0.5, 0), radius * 1.15, high, "Souche")
	return finish()


func _round(at: Vector3, radius: float, high: float, title: String, turn: Basis = Basis.IDENTITY) -> void:
	var made := CollisionShape3D.new()
	made.name = title
	var form := CylinderShape3D.new()
	form.radius = radius
	form.height = high
	made.shape = form
	made.transform = Transform3D(turn, at)
	_body.add_child(made, true)


## Tronc couché le long de x, moussu, avec ses moignons de branches et ses champignons.
func log_down(title: String, long: float, radius: float, matter: String, cut: bool) -> StaticBody3D:
	begin(title)
	var points: Array[Vector3] = []
	var radii: Array[float] = []
	for k: int in 8:
		var t := k / 7.0
		points.append(Vector3((t - 0.5) * long, radius * 0.72 + sin(t * 5.0) * 0.04, sin(t * 3.0) * long * 0.02))
		radii.append(radius * lerpf(1.12, 0.72, t))
	limb(points, radii, matter, Color.WHITE, 11, 0.62)
	_cut(points[0] + Vector3.LEFT * 0.005, Vector3.LEFT, radii[0] * 0.97)
	if cut:
		_cut(points[7] + Vector3.RIGHT * 0.005, Vector3.RIGHT, radii[7] * 0.97)
	else: # cassé : des échardes
		for k: int in 7:
			var a := k * TAU / 7.0
			var from := points[7] + Vector3(-0.1, cos(a), sin(a)) * Vector3(1, radii[7] * 0.6, radii[7] * 0.6)
			limb([from, from + Vector3(rng.randf_range(0.3, 0.75), 0, 0)], [radii[7] * 0.36, 0.01], "bois", CUT * 0.75, 4)
	for k: int in 4: # moignons
		var at := points[2 + k] + Vector3.UP * radius * 0.4
		var way := Vector3(0.35, rng.randf_range(0.3, 1.0), [-1.0, 1.0][k % 2] * rng.randf_range(0.3, 1.0)).normalized()
		limb([at, at + way * radius * 1.2, at + way * radius * rng.randf_range(1.9, 3.2)], [radius * 0.3, radius * 0.22, radius * 0.1], matter, Color.WHITE, 6)
	for k: int in 6: # polypores, en étagère sur le flanc
		var at := points[1].lerp(points[5], rng.randf())
		_shelf(at + Vector3(0, radius * rng.randf_range(0.0, 0.5), radius * 0.86), rng.randf_range(0.09, 0.17))
	_round(Vector3(0, radius * 0.72, 0), radius * 0.92, long, "Tronc", Basis(Vector3.BACK, PI * 0.5))
	return finish()


## Arbre mort : tronc gris, branches cassées, sans feuilles.
func dead_tree(title: String, tall: float, radius: float) -> StaticBody3D:
	begin(title)
	var gray := Color(1.15, 1.12, 1.08)
	var trunk: Array[Vector3] = [Vector3.DOWN * 0.3, Vector3(0, 0.15, 0)]
	var radii: Array[float] = [radius * 2.0, radius * 1.4]
	for k: int in range(1, 8):
		trunk.append(Vector3(sin(k * 0.9) * tall * 0.02, tall * k / 7.0, cos(k * 1.2) * tall * 0.02))
		radii.append(radius * lerpf(1.0, 0.16, k / 7.0))
	limb(trunk, radii, "ecorce_chene", gray, 9, 0.25)
	for k: int in 9:
		var up := rng.randf_range(0.35, 0.95)
		var from := trunk[2 + int(up * 6.0)]
		var out := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4)
		var long := tall * 0.32 * (1.15 - up) + 0.4
		var knee := from + out * long * 0.5 + Vector3.UP * long * 0.35
		var tip := knee + out.rotated(Vector3.UP, rng.randf_range(-0.8, 0.8)) * long * 0.45 + Vector3.UP * long * rng.randf_range(-0.1, 0.4)
		limb([from, knee, tip], [radius * 0.42, radius * 0.24, 0.015], "ecorce_chene", gray, 5)
		limb([knee, knee + (out + Vector3.UP * rng.randf_range(0.2, 1.2)).normalized() * long * 0.4], [radius * 0.16, 0.01], "ecorce_chene", gray, 4)
	_round(Vector3(0, 2.0, 0), radius * 1.15, 4.0, "Tronc")
	return finish()


# --- Petites choses ------------------------------------------------------------

## Objet tourné : `line` = (rayon, hauteur) de bas en haut ; `tints` : une couleur par point.
func lathe(place: Transform3D, line: Array[Vector2], matter: String, tints: Array[Color], sides: int = 10, dirt: bool = false) -> void:
	var tool := _tool(matter)
	for k: int in line.size() - 1:
		var slope := Vector2(line[k + 1].y - line[k].y, line[k].x - line[k + 1].x).normalized() # vers dehors
		for n: int in sides:
			var p: Array = []
			var normals: Array = []
			var uv: Array = []
			for q: Array in [[n, k], [n, k + 1], [n + 1, k + 1], [n + 1, k]]:
				var a: float = q[0] * TAU / sides
				var out := Vector3(sin(a), 0, cos(a))
				var spot := line[q[1]]
				p.append(place * (out * spot.x + Vector3.UP * spot.y))
				normals.append((place.basis * (out * slope.x + Vector3.UP * slope.y)).normalized())
				uv.append(Vector2(float(q[0]) / sides * TAU * 0.3, -spot.y) / TILE[matter])
			_quad(tool, p, normals, uv, [tints[k], tints[k + 1], tints[k + 1], tints[k]], p.map(func(c: Vector3) -> float: return _clean(c.y) if dirt else 1.0))


## `kind` : 0 amanite rouge, 1 cèpe, 2 trompette pâle.
func _mushroom(at: Vector3, size: float, kind: int) -> void:
	var turn := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)))
	var place := Transform3D(turn.scaled(Vector3.ONE * size), at)
	var cap: Color = [Color(0.56, 0.22, 0.17), Color(0.46, 0.33, 0.21), Color(0.66, 0.58, 0.44)][kind] * rng.randf_range(0.9, 1.1)
	var pale := Color(0.76, 0.71, 0.6)
	var fat: float = [0.13, 0.24, 0.1][kind]
	lathe(place, [Vector2(fat * 1.3, -0.15), Vector2(fat * 1.2, 0.15), Vector2(fat, 0.75)], "toile", [pale * 0.7, pale * 0.9, pale], 7)
	if kind == 2:
		lathe(place, [Vector2(0.1, 0.6), Vector2(0.34, 0.95), Vector2(0.5, 1.02), Vector2(0.3, 0.9), Vector2(0.0, 0.7)], "toile", [cap, cap, cap * 1.15, cap * 0.8, cap * 0.5], 9)
		return
	lathe(place, [Vector2(fat, 0.72), Vector2(0.5, 0.68), Vector2(0.56, 0.74), Vector2(0.46, 0.96), Vector2(0.24, 1.1), Vector2(0.0, 1.14)], "toile", [pale * 0.7, pale * 0.8, cap * 0.8, cap, cap * 1.12, cap * 1.15], 9)
	if kind == 0:
		for k: int in 8:
			var a := k * 2.4
			var r := 0.12 + 0.04 * k
			piece(place * Transform3D(Basis.IDENTITY, Vector3(sin(a) * r, 1.11 - r * r * 1.05, cos(a) * r)), Vector3(0.09, 0.05, 0.09), "toile", pale, 0.0, 0.0, false)


func _shelf(at: Vector3, size: float) -> void:
	lathe(Transform3D(Basis.from_scale(Vector3(size, size, size)), at), [Vector2(0.2, -0.3), Vector2(0.95, 0.0), Vector2(0.9, 0.14), Vector2(0.4, 0.3), Vector2(0, 0.32)], "toile",
		[Color(0.72, 0.66, 0.54), Color(0.74, 0.66, 0.52), Color(0.56, 0.42, 0.28), Color(0.42, 0.32, 0.23), Color(0.36, 0.28, 0.21)], 8)


func mushrooms(title: String, kind: int, count: int) -> StaticBody3D:
	begin(title)
	for k: int in count:
		_mushroom(Vector3(sin(k * 2.4), 0, cos(k * 2.4)) * sqrt(k + 0.3) * 0.13, rng.randf_range(0.1, 0.24) * (0.8 if kind == 2 else 1.0), kind)
	return finish()


## Nénuphars, à poser au niveau de l'eau.
func lilies(title: String, count: int) -> StaticBody3D:
	begin(title)
	for k: int in count:
		var at := Vector3(sin(k * 2.4), 0, cos(k * 2.4)) * sqrt(k) * 0.42 + Vector3(rng.randf_range(-0.1, 0.1), 0.012 + 0.004 * (k % 3), rng.randf_range(-0.1, 0.1))
		var radius := rng.randf_range(0.16, 0.32)
		var turn := rng.randf() * TAU
		var tint := Color(0.42, 0.49, 0.32) * rng.randf_range(0.85, 1.15)
		for n: int in 11: # un disque, moins une part
			var rim: Array[Vector3] = []
			for m: int in 2:
				var a := turn + (n + m) * (TAU - 0.5) / 11.0
				rim.append(at + Vector3(sin(a), 0.03, cos(a)) * Vector3(radius, 1, radius))
			for p: Array in [[at, 0.7], [rim[0], 1.1], [rim[1], 1.1]]:
				_put(_tool("toile"), p[0], Vector3.UP, Vector2(p[0].x, p[0].z), tint * p[1])
			for p: Array in [[at, 0.5], [rim[1], 0.6], [rim[0], 0.6]]:
				_put(_tool("toile"), p[0], Vector3.UP, Vector2(p[0].x, p[0].z), tint * p[1])
		if k % 4 == 1:
			for n: int in 10:
				var out := Vector3(sin(n * TAU / 5.0 + (n / 5) * 0.6), 0, cos(n * TAU / 5.0 + (n / 5) * 0.6))
				piece(Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)) * Basis(Vector3.RIGHT, -0.5 - 0.5 * (n / 5)), at + out * 0.06 + Vector3.UP * 0.07), Vector3(0.05, 0.015, 0.13), "toile", Color(0.8, 0.72, 0.7), 0.0, 0.004, false)
	return finish()


func pebbles(title: String, count: int, size: float) -> StaticBody3D:
	begin(title)
	for k: int in count:
		var big := size * rng.randf_range(0.35, 1.0)
		var at := Vector3(sin(k * 2.4), 0, cos(k * 2.4)) * sqrt(k) * size * 0.95
		piece(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, 0)), at + Vector3.UP * big * 0.12), Vector3(big, big * 0.55, big * 0.8), "enduit", ROCK.lerp(MOSS, rng.randf() * 0.35) * rng.randf_range(0.8, 1.15), big * 0.17, big * 0.07, false)
	return finish()


## Feuilles mortes et brindilles éparpillées, à plat.
func litter(title: String) -> StaticBody3D:
	begin(title)
	for k: int in 60:
		var at := Vector3(sin(k * 2.4), 0, cos(k * 2.4)) * sqrt(k) * 0.13 + Vector3.UP * rng.randf_range(0.015, 0.04)
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.45, 0.45), rng.randf() * TAU, rng.randf_range(-0.45, 0.45)))
		var tint: Color = [Color(0.46, 0.31, 0.19), Color(0.52, 0.41, 0.24), Color(0.38, 0.29, 0.2), Color(0.43, 0.24, 0.17)][k % 4] * rng.randf_range(0.85, 1.2)
		var size := rng.randf_range(0.05, 0.085)
		var p: Array = [Vector3(0, 0, -1.2), Vector3(0.62, 0.12, 0), Vector3(0, 0, 1.2), Vector3(-0.62, 0.12, 0)].map(func(c: Vector3) -> Vector3: return at + turn * c * size)
		for face: float in [1.0, -1.0]:
			var n := turn * Vector3.UP * face
			_quad(_tool("toile"), p, [n, n, n, n], p.map(func(c: Vector3) -> Vector2: return Vector2(c.x, c.z)), [tint, tint, tint, tint], [1, 1, 1, 1])
	for k: int in 5:
		var at := Vector3(rng.randf_range(-0.8, 0.8), 0.03, rng.randf_range(-0.8, 0.8))
		var way := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(0.15, 0.4)
		limb([at - way, at + Vector3.UP * 0.02, at + way], [0.014, 0.011, 0.004], "ecorce_chene", Color(0.9, 0.85, 0.8), 4)
	return finish()
