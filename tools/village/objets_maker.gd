extends "res://tools/flore/sous_bois_maker.gd"
## Les objets qui font vivre le village : bancs, tables, clôtures, potagers, linge, barque, feu de camp...
## Façade vers +z, sol à y = 0. Chaque fonction rend une scène avec ses collisions.

const IRON := Color(0.16, 0.155, 0.15)
const LINEN := Color(0.76, 0.73, 0.65)
const CLAY := Color(0.55, 0.36, 0.26)


func _wood(at: Vector3, size: Vector3, light: float = 1.0, turn: Basis = Basis.IDENTITY, bevel: float = 0.012) -> void:
	piece(Transform3D(turn, at), size, "bois", (looks[PLANK][1] as Color) * light, bevel, 0.006)


func _beam(at: Vector3, size: Vector3, turn: Basis = Basis.IDENTITY) -> void:
	piece(Transform3D(turn, at), size, "bois", looks[BEAM][1], 0.018, 0.008)


## Une corde qui pend entre deux points.
func _rope(from: Vector3, to: Vector3, sag: float, radius: float = 0.012) -> void:
	var line: Array[Vector3] = []
	var radii: Array[float] = []
	for k: int in 9:
		line.append(_hang(from, to, sag, k / 8.0))
		radii.append(radius)
	limb(line, radii, "chaume", looks[HAY][1], 4)


static func _hang(from: Vector3, to: Vector3, sag: float, t: float) -> Vector3:
	return from.lerp(to, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t)


## Un tissu pendu, vu des deux côtés. `spot` : (u, v) de 0 à 1 -> point.
func _cloth(spot: Callable, tint: Color, wide: int = 5, high: int = 3) -> void:
	for n: int in wide:
		for m: int in high:
			var p: Array = [spot.call(n / float(wide), m / float(high)), spot.call(n / float(wide), (m + 1) / float(high)), spot.call((n + 1) / float(wide), (m + 1) / float(high)), spot.call((n + 1) / float(wide), m / float(high))]
			var normal: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized()
			for side: float in [1.0, -1.0]:
				var out := normal * side
				_quad(_tool("toile"), p.map(func(c: Vector3) -> Vector3: return c + out * 0.004), [out, out, out, out], p.map(func(c: Vector3) -> Vector2: return Vector2(c.x + c.z, -c.y) / 0.8), [tint, tint, tint, tint], [1, 1, 1, 1])


# --- S'asseoir, manger -----------------------------------------------------------

func bench() -> StaticBody3D:
	begin("Banc")
	for x: float in [-0.6, 0.6]:
		_beam(Vector3(x, 0.2, 0), Vector3(0.12, 0.42, 0.34))
	limb([Vector3(-0.85, 0.43, 0), Vector3(0, 0.44, 0.01), Vector3(0.85, 0.43, 0)], [0.01, 0.01, 0.01], "bois", Color.WHITE, 4)
	_wood(Vector3(0, 0.45, 0), Vector3(1.7, 0.08, 0.38), 1.05, Basis.IDENTITY, 0.025)
	block(Vector3(0, 0.25, 0), Vector3(1.7, 0.5, 0.38), "Assise")
	return finish()


func table() -> StaticBody3D:
	begin("Table")
	for k: int in 4:
		_wood(Vector3(0, 0.76, (k - 1.5) * 0.2), Vector3(2.1, 0.06, 0.19), rng.randf_range(0.9, 1.12))
	for x: float in [-0.75, 0.75]:
		for side: float in [-1.0, 1.0]:
			_beam(Vector3(x, 0.36, side * 0.2), Vector3(0.1, 0.84, 0.1), Basis(Vector3.RIGHT, side * -0.35))
		_beam(Vector3(x, 0.69, 0), Vector3(0.1, 0.08, 0.76))
	_beam(Vector3(0, 0.34, 0), Vector3(1.5, 0.08, 0.08))
	for side: float in [-1.0, 1.0]:
		_wood(Vector3(0, 0.44, side * 0.78), Vector3(2.0, 0.06, 0.28), 0.95)
		for x: float in [-0.75, 0.75]:
			_beam(Vector3(x, 0.21, side * 0.78), Vector3(0.09, 0.42, 0.24))
	for k: int in 4: # chopes, pain, cruche
		var at := Vector3([-0.7, 0.55, 0.2, -0.25][k], 0.79, [0.18, -0.2, 0.22, -0.2][k])
		lathe(Transform3D(Basis.IDENTITY, at), [Vector2(0.05, 0), Vector2(0.055, 0.02), Vector2(0.048, 0.13), Vector2(0.04, 0.135), Vector2(0.0, 0.11)], "bois", [CUT * 0.7, CUT * 0.8, CUT * 0.9, LINEN, LINEN], 9)
		_wood(at + Vector3(0.07, 0.07, 0), Vector3(0.02, 0.08, 0.02), 0.8, Basis.IDENTITY, 0.0)
	_jug(Vector3(-0.02, 0.79, 0.05), 0.24, CLAY)
	piece(Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.72, 0.85, 0.12)), Vector3(0.3, 0.12, 0.15), "enduit", Color(0.55, 0.38, 0.22), 0.055, 0.01, false)
	block(Vector3(0, 0.4, 0), Vector3(2.1, 0.8, 0.8), "Plateau")
	for side: float in [-1.0, 1.0]:
		block(Vector3(0, 0.23, side * 0.78), Vector3(2.0, 0.46, 0.28), "Assise")
	return finish()


func _jug(at: Vector3, tall: float, tint: Color) -> void:
	lathe(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * tall), at), [Vector2(0.2, 0), Vector2(0.34, 0.2), Vector2(0.38, 0.42), Vector2(0.26, 0.7), Vector2(0.17, 0.84), Vector2(0.24, 1.0), Vector2(0.18, 0.98), Vector2(0.0, 0.7)], "enduit",
		[tint * 0.8, tint, tint * 1.1, tint * 1.05, tint, tint * 1.1, tint * 0.6, tint * 0.3], 11)


# --- Clôtures, chemins ---------------------------------------------------------------

## Plessis : des branches tressées autour de piquets. 2,4 m le long de x.
func wattle() -> StaticBody3D:
	begin("Plessis")
	for k: int in 7:
		var x := (k - 3) * 0.4
		limb([Vector3(x, -0.2, 0), Vector3(x + rng.randf_range(-0.02, 0.02), rng.randf_range(0.86, 1.02), 0)], [0.035, 0.026], "ecorce_chene", Color.WHITE, 6)
	for row: int in 9:
		var line: Array[Vector3] = []
		var radii: Array[float] = []
		for k: int in 13:
			var weave := (1.0 if (k / 2 + row) % 2 else -1.0) * (0.045 if k % 2 == 0 else 0.0)
			line.append(Vector3((k - 6) * 0.2, 0.09 + row * 0.085 + rng.randf_range(-0.012, 0.012), weave))
			radii.append(rng.randf_range(0.02, 0.028))
		limb(line, radii, "ecorce_chene", Color(1.1, 1.0, 0.9) * rng.randf_range(0.8, 1.2), 5)
	block(Vector3(0, 0.45, 0), Vector3(2.4, 0.9, 0.12), "Cloture")
	return finish()


## Lisses de bois fendu, 2,4 m le long de x.
func rails() -> StaticBody3D:
	begin("Lisses")
	for x: float in [-1.2, 0.0]:
		_beam(Vector3(x, 0.42, 0), Vector3(0.13, 1.12, 0.12), Basis(Vector3.BACK, rng.randf_range(-0.04, 0.04)))
	for y: float in [0.38, 0.76]:
		_wood(Vector3(0, y, 0.07), Vector3(2.46, 0.11, 0.05), rng.randf_range(0.8, 1.05), Basis(Vector3.BACK, rng.randf_range(-0.02, 0.02)))
	block(Vector3(0, 0.45, 0), Vector3(2.4, 0.95, 0.14), "Cloture")
	return finish()


func signpost(title: String, arms: int) -> StaticBody3D:
	begin(title)
	_beam(Vector3(0, 1.1, 0), Vector3(0.14, 2.5, 0.14))
	for k: int in arms:
		var turn := Basis(Vector3.UP, [0.3, 2.6, 1.4][k]) * Basis(Vector3.BACK, rng.randf_range(-0.05, 0.05))
		var at := Vector3(0, 2.05 - k * 0.27, 0)
		_wood(at + turn * Vector3(0.36, 0, 0.09), Vector3(0.78, 0.2, 0.04), 1.1, turn)
		_wood(at + turn * Vector3(0.76, 0, 0.09), Vector3(0.14, 0.14, 0.038), 1.1, turn * Basis(Vector3.BACK, PI * 0.25))
		for n: int in 4: # l'inscription : quelques traits
			piece(Transform3D(turn, at + turn * Vector3(0.14 + n * 0.14, rng.randf_range(-0.02, 0.02), 0.113)), Vector3(0.08, 0.055, 0.006), "bois", IRON, 0.0, 0.0, false)
	for k: int in 5:
		var out := Vector3(sin(k * 1.26), 0, cos(k * 1.26)) * 0.17
		piece(Transform3D(Basis(Vector3.UP, k * 1.26), out + Vector3.UP * 0.05), Vector3(0.22, 0.18, 0.17), "enduit", ROCK * rng.randf_range(0.8, 1.1), 0.05, 0.015)
	_round(Vector3(0, 1.1, 0), 0.12, 2.4, "Poteau")
	return finish()


## Tableau d'affichage, avec son petit toit.
func board() -> StaticBody3D:
	begin("Affichage")
	for x: float in [-0.75, 0.75]:
		_beam(Vector3(x, 1.0, 0), Vector3(0.13, 2.2, 0.13))
	for k: int in 4:
		_wood(Vector3(0, 0.95 + k * 0.23, 0), Vector3(1.4, 0.22, 0.05), rng.randf_range(0.85, 1.1))
	for side: float in [-1.0, 1.0]:
		_tiles(Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI) * Basis(Vector3.RIGHT, 0.6), Vector3(0, 2.13, side * 0.17)), 1.85, 1.85, 0.46, Color(0.42, 0.36, 0.28), 0.2)
	for k: int in 6: # les avis, cloués de travers
		var at := Vector3(-0.5 + (k % 3) * 0.48, 1.42 if k < 3 else 1.08, 0.032)
		piece(Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.12, 0.12)), at), Vector3(rng.randf_range(0.24, 0.34), rng.randf_range(0.24, 0.3), 0.006), "toile", LINEN * rng.randf_range(0.85, 1.05), 0.0, 0.004, false)
		for n: int in 3:
			piece(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.05 - n * 0.045, 0.005)), Vector3(0.15, 0.012, 0.004), "bois", IRON, 0.0, 0.0, false)
	block(Vector3(0, 1.1, 0), Vector3(1.6, 2.2, 0.14), "Panneau")
	return finish()


## Fanions entre deux mâts, 7 m le long de x.
func bunting() -> StaticBody3D:
	begin("Fanions")
	var from := Vector3(-3.5, 3.6, 0)
	var to := Vector3(3.5, 3.6, 0)
	for x: float in [-3.5, 3.5]:
		_beam(Vector3(x, 1.75, 0), Vector3(0.12, 3.9, 0.12))
		_round(Vector3(x, 1.75, 0), 0.1, 3.7, "Mat")
	_rope(from, to, 0.55)
	for k: int in 14:
		var at := _hang(from, to, 0.55, (k + 0.5) / 14.0)
		var tint: Color = [Color(0.48, 0.30, 0.26), LINEN, Color(0.36, 0.42, 0.36), Color(0.62, 0.53, 0.33)][k % 4]
		var swing := rng.randf_range(-0.09, 0.09)
		_cloth(func(u: float, v: float) -> Vector3: return at + Vector3((u - 0.5) * 0.32 * (1.0 - v * 0.98), -v * 0.4, swing * v), tint, 2, 1)
	return finish()


## Guirlande de lanternes, 7 m le long de x : elle éclaire.
func lights() -> StaticBody3D:
	begin("Lampions")
	var from := Vector3(-3.5, 3.4, 0)
	var to := Vector3(3.5, 3.4, 0)
	for x: float in [-3.5, 3.5]:
		_beam(Vector3(x, 1.65, 0), Vector3(0.12, 3.7, 0.12))
		_round(Vector3(x, 1.65, 0), 0.1, 3.5, "Mat")
	_rope(from, to, 0.5)
	for k: int in 5:
		_lamp(Basis.IDENTITY, _hang(from, to, 0.5, (k + 0.5) / 5.0) + Vector3(0, -0.22, -0.2))
	commit("Mesh")
	var glow := OmniLight3D.new()
	glow.name = "Lumiere"
	glow.position = Vector3(0, 2.6, 0)
	glow.light_color = Color(1.0, 0.74, 0.42)
	glow.light_energy = 1.3
	glow.omni_range = 8.0
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 50.0
	glow.distance_fade_length = 15.0
	_body.add_child(glow)
	return _body


# --- Autour des maisons ----------------------------------------------------------

## Linge qui sèche, 4 m le long de x.
func laundry() -> StaticBody3D:
	begin("Linge")
	for x: float in [-2.0, 2.0]:
		_beam(Vector3(x, 0.95, 0), Vector3(0.1, 2.2, 0.1))
		_beam(Vector3(x, 1.95, 0), Vector3(0.08, 0.08, 0.5))
		_round(Vector3(x, 1.0, 0), 0.08, 2.0, "Poteau")
	_rope(Vector3(-2, 1.98, 0), Vector3(2, 1.98, 0), 0.12)
	var x := -1.75
	for k: int in 5:
		var wide: float = [0.8, 0.45, 0.62, 0.38, 0.72][k]
		var long: float = [1.05, 0.62, 0.9, 0.55, 0.75][k]
		var left := x
		var wave := rng.randf() * TAU
		_cloth(func(u: float, v: float) -> Vector3:
			var at := left + u * wide
			return Vector3(at, 1.98 - 0.48 * (at + 2.0) / 4.0 * (2.0 - at) / 4.0 - v * long, sin(u * 7.0 + wave) * 0.05 * v + 0.07 * v * v), [LINEN, Color(0.44, 0.5, 0.54), LINEN * 0.95, Color(0.5, 0.33, 0.29), LINEN * 1.05][k], 7, 4)
		x += wide + 0.06
	_basket(Vector3(1.3, 0, 0.55), 0.3)
	return finish()


func _basket(at: Vector3, radius: float) -> void:
	var weave := Color(0.52, 0.42, 0.28)
	lathe(Transform3D(Basis.IDENTITY, at), [Vector2(radius * 0.78, 0), Vector2(radius, radius * 1.05), Vector2(radius * 1.06, radius * 1.1), Vector2(radius * 0.96, radius * 1.12), Vector2(radius * 0.8, radius * 0.6), Vector2(0, radius * 0.6)], "chaume", [weave * 0.7, weave, weave * 1.2, weave, weave * 0.5, weave * 0.4], 12)


## Jardinet surélevé : `kind` 0 choux et poireaux, 1 citrouilles. 2,6 x 1,5 m.
func garden(title: String, kind: int) -> StaticBody3D:
	begin(title)
	for side: float in [-1.0, 1.0]:
		_wood(Vector3(0, 0.13, side * 0.72), Vector3(2.6, 0.26, 0.06), rng.randf_range(0.75, 0.95))
		_wood(Vector3(side * 1.28, 0.13, 0), Vector3(0.06, 0.26, 1.42), rng.randf_range(0.75, 0.95))
		for x: float in [-1.0, 1.0]:
			_beam(Vector3(x * 1.26, 0.15, side * 0.77), Vector3(0.08, 0.4, 0.07))
	for row: int in 3:
		piece(Transform3D(Basis.IDENTITY, Vector3(0, 0.14, (row - 1) * 0.46)), Vector3(2.5, 0.24, 0.44), "enduit", Color(0.29, 0.23, 0.17), 0.09, 0.03, false)
	if kind == 0:
		for k: int in 5:
			_cabbage(Vector3((k - 2) * 0.5, 0.24, -0.46), rng.randf_range(0.17, 0.23), Color(0.42, 0.47, 0.34))
			_cabbage(Vector3((k - 2) * 0.5, 0.24, 0.0), rng.randf_range(0.15, 0.2), Color(0.42, 0.33, 0.42) if k % 2 else Color(0.46, 0.5, 0.36))
			for n: int in 5:
				_frond_flat(Vector3((k - 2) * 0.5, 0.22, 0.46), n * 2.4, 0.42)
	else:
		for k: int in 6:
			var at := Vector3((k % 3 - 1) * 0.85 + rng.randf_range(-0.12, 0.12), 0.24, (k / 3 - 0.5) * 0.62)
			_pumpkin(at, rng.randf_range(0.17, 0.27))
			for n: int in 4:
				var a := rng.randf() * TAU
				_big_leaf(at + Vector3(sin(a), 0.0, cos(a)) * 0.36, a, 0.2)
	block(Vector3(0, 0.15, 0), Vector3(2.65, 0.3, 1.5), "Bac")
	return finish()


func _cabbage(at: Vector3, size: float, tint: Color) -> void:
	lathe(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), at), [Vector2(0.3, 0), Vector2(0.62, 0.3), Vector2(0.55, 0.72), Vector2(0.25, 0.95), Vector2(0, 0.98)], "toile", [tint * 0.6, tint * 0.95, tint * 1.15, tint * 1.25, tint * 1.2], 9)
	for k: int in 7:
		_big_leaf(at + Vector3(sin(k * 0.9), 0.02, cos(k * 0.9)) * size * 0.55, k * 0.9, size * 0.9, tint * rng.randf_range(0.85, 1.1))


## Large feuille qui se redresse, vue des deux côtés.
func _big_leaf(at: Vector3, around: float, size: float, tint: Color = Color(0.38, 0.45, 0.27)) -> void:
	var out := Vector3(sin(around), 0, cos(around))
	var side := Vector3(out.z, 0, -out.x)
	_cloth(func(u: float, v: float) -> Vector3:
		return at + out * size * v + side * size * (u - 0.5) * 1.5 * sin(PI * clampf(v * 0.85 + 0.12, 0.0, 1.0)) + Vector3.UP * size * (0.75 * v - 0.35 * v * v + 0.35 * absf(u - 0.5)), tint, 2, 3)


## Feuille en lame : poireaux, fanes.
func _frond_flat(at: Vector3, around: float, long: float) -> void:
	var out := Vector3(sin(around), 0, cos(around))
	var side := Vector3(out.z, 0, -out.x) * 0.03
	_cloth(func(u: float, v: float) -> Vector3: return at + Vector3.UP * long * (v - 0.45 * v * v) + out * long * 0.6 * v * v + side * (u - 0.5) * 2.0 * (1.0 - v * 0.8), Color(0.4, 0.48, 0.34), 1, 3)


func _pumpkin(at: Vector3, radius: float) -> void:
	var tool := _tool("toile")
	var tint := Color(0.56, 0.37, 0.22) * rng.randf_range(0.85, 1.1)
	var spot := func(n: int, m: int) -> Vector3:
		var a := n * TAU / 20.0
		var b := (m / 6.0 - 0.5) * PI
		var rib := 1.0 - 0.09 * absf(cos(a * 5.0))
		return Vector3(sin(a) * cos(b) * rib, (sin(b) * (0.72 - 0.14 * float(m == 6)) + 0.66) * 1.0, cos(a) * cos(b) * rib)
	for n: int in 20:
		for m: int in 6:
			var p: Array = [spot.call(n, m), spot.call(n, m + 1), spot.call(n + 1, m + 1), spot.call(n + 1, m)]
			var normals := p.map(func(c: Vector3) -> Vector3: return (c - Vector3.UP * 0.66).normalized())
			var tones := [n, n, n + 1, n + 1].map(func(q: int) -> Color: return tint * (1.0 if q % 2 else 0.72))
			_quad(tool, p.map(func(c: Vector3) -> Vector3: return at + c * radius), normals, p.map(func(c: Vector3) -> Vector2: return Vector2(c.x, c.y)), tones, [1, 1, 1, 1])
	limb([at + Vector3.UP * radius * 1.2, at + Vector3(0.02, radius * 1.45, 0.01), at + Vector3(0.07, radius * 1.62, 0.02)], [0.03, 0.022, 0.018], "bois", Color(0.4, 0.4, 0.24), 5)


func pumpkins() -> StaticBody3D:
	begin("Citrouilles")
	for row: Array in [[Vector3(-0.35, 0, 0), 0.27], [Vector3(0.22, 0, 0.16), 0.21], [Vector3(0.12, 0, -0.32), 0.24], [Vector3(-0.06, 0.32, -0.08), 0.17]]:
		_pumpkin(row[0], row[1])
	block(Vector3(-0.05, 0.2, -0.05), Vector3(0.9, 0.4, 0.7), "Tas")
	return finish()


func sacks() -> StaticBody3D:
	begin("Sacs")
	for row: Array in [[Vector3(-0.32, 0.27, 0), 0.0], [Vector3(0.3, 0.27, 0.06), 0.5], [Vector3(0.0, 0.27, -0.42), 1.2]]:
		var tint := Color(0.6, 0.52, 0.38) * rng.randf_range(0.85, 1.1)
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), row[1], rng.randf_range(-0.1, 0.1)))
		piece(Transform3D(turn, row[0]), Vector3(0.46, 0.56, 0.36), "toile", tint, 0.13, 0.03)
		piece(Transform3D(turn, row[0] + turn * Vector3(0, 0.33, 0)), Vector3(0.18, 0.16, 0.14), "toile", tint * 1.05, 0.04, 0.02)
		piece(Transform3D(turn, row[0] + turn * Vector3(0, 0.28, 0)), Vector3(0.2, 0.035, 0.16), "chaume", looks[HAY][1] * 0.8, 0.0, 0.0, false)
	piece(Transform3D(Basis(Vector3.UP, 0.8), Vector3(0.75, 0.15, -0.2)), Vector3(0.62, 0.3, 0.42), "toile", Color(0.56, 0.48, 0.35), 0.11, 0.03)
	block(Vector3(0.0, 0.3, -0.12), Vector3(1.1, 0.6, 0.85), "Tas")
	return finish()


func crates() -> StaticBody3D:
	begin("Caisses")
	_crate(Transform3D(Basis(Vector3.UP, 0.1), Vector3(-0.4, 0.35, 0)), 0.7)
	_crate(Transform3D(Basis(Vector3.UP, -0.25), Vector3(0.42, 0.3, 0.05)), 0.6)
	_crate(Transform3D(Basis(Vector3.UP, 0.4), Vector3(-0.3, 0.95, 0.02)), 0.5)
	block(Vector3(0, 0.33, 0), Vector3(1.5, 0.66, 0.72), "Bas")
	block(Vector3(-0.3, 0.95, 0.02), Vector3(0.5, 0.5, 0.5), "Haut")
	return finish()


func wheelbarrow() -> StaticBody3D:
	begin("Brouette")
	for side: float in [-1.0, 1.0]:
		_beam(Vector3(side * 0.26, 0.4, 0.1), Vector3(0.06, 0.07, 1.7), Basis(Vector3.RIGHT, -0.06))
		_beam(Vector3(side * 0.26, 0.19, 0.35), Vector3(0.06, 0.42, 0.06))
		_wood(Vector3(side * 0.34, 0.6, -0.02), Vector3(0.04, 0.34, 0.85), 0.95, Basis(Vector3.BACK, -side * 0.25))
	_wood(Vector3(0, 0.45, -0.02), Vector3(0.56, 0.04, 0.85), 0.9)
	_wood(Vector3(0, 0.6, -0.44), Vector3(0.72, 0.34, 0.04), 1.0)
	_wheel(Vector3(0, 0.24, -0.72), 0.24, looks[BEAM][1])
	for k: int in 4:
		piece(Transform3D(Basis.from_euler(Vector3(0.1, k * 1.7, 0.1)), Vector3((k % 2 - 0.5) * 0.24, 0.62, (k / 2 - 0.5) * 0.38)), Vector3(0.4, 0.26, 0.42), "chaume", looks[HAY][1], 0.1, 0.03, false)
	block(Vector3(0, 0.42, -0.1), Vector3(0.76, 0.84, 1.3), "Caisse")
	return finish()


## Demi-tonneau fleuri ; `cell` : la fleur.
func planter(title: String, cell: int) -> StaticBody3D:
	begin(title)
	var plank := looks[PLANK][1] as Color
	lathe(Transform3D.IDENTITY, [Vector2(0.3, 0), Vector2(0.37, 0.22), Vector2(0.38, 0.42), Vector2(0.34, 0.42), Vector2(0.33, 0.36), Vector2(0, 0.36)], "bois", [plank * 0.8, plank, plank * 1.1, plank, Color(0.24, 0.19, 0.14), Color(0.24, 0.19, 0.14)], 14, true)
	for y: float in [0.08, 0.32]:
		lathe(Transform3D(Basis.IDENTITY, Vector3.UP * y), [Vector2(0.35 + y * 0.08, 0), Vector2(0.355 + y * 0.08, 0.045)], "bois", [IRON, IRON], 14)
	for k: int in 7:
		bloom(Vector3(sin(k * 2.4), 0, cos(k * 2.4)) * sqrt(k) * 0.1 + Vector3.UP * 0.32, cell, 0.62 * rng.randf_range(0.85, 1.15))
	_round(Vector3(0, 0.22, 0), 0.37, 0.44, "Bac")
	return finish()


func pots() -> StaticBody3D:
	begin("Pots")
	for row: Array in [[Vector3(-0.3, 0, 0), 0.62, 1.0], [Vector3(0.2, 0, 0.12), 0.45, 1.15], [Vector3(0.12, 0, -0.32), 0.5, 0.85]]:
		_jug(row[0], row[1], CLAY * row[2])
	block(Vector3(-0.05, 0.25, -0.05), Vector3(0.8, 0.5, 0.6), "Tas")
	return finish()


func trough() -> StaticBody3D:
	begin("Abreuvoir")
	for side: float in [-1.0, 1.0]:
		piece(Transform3D(Basis.IDENTITY, Vector3(0, 0.3, side * 0.32)), Vector3(1.7, 0.5, 0.14), "enduit", ROCK, 0.04, 0.015)
		piece(Transform3D(Basis.IDENTITY, Vector3(side * 0.8, 0.3, 0)), Vector3(0.14, 0.52, 0.72), "enduit", ROCK * 0.95, 0.04, 0.015)
		piece(Transform3D(Basis.IDENTITY, Vector3(side * 0.55, 0.04, 0)), Vector3(0.24, 0.14, 0.66), "enduit", ROCK * 0.85, 0.03, 0.01)
	piece(Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)), Vector3(1.5, 0.02, 0.52), "vitre", Color(0.3, 0.38, 0.4), 0.0, 0.0, false)
	block(Vector3(0, 0.28, 0), Vector3(1.75, 0.56, 0.78), "Auge")
	return finish()


## Outils contre un râtelier.
func tools() -> StaticBody3D:
	begin("Outils")
	for x: float in [-0.7, 0.7]:
		_beam(Vector3(x, 0.6, 0), Vector3(0.1, 1.3, 0.1))
	_beam(Vector3(0, 1.1, 0), Vector3(1.6, 0.1, 0.1))
	for k: int in 5:
		var x := -0.52 + k * 0.26
		var lean := Basis(Vector3.RIGHT, -0.2) * Basis(Vector3.BACK, rng.randf_range(-0.06, 0.06))
		var foot := Vector3(x, 0.02, 0.3)
		piece(Transform3D(lean, foot + lean * Vector3(0, 0.78, 0)), Vector3(0.035, 1.5, 0.035), "bois", CUT * 0.85, 0.0, 0.0, false)
		var top := foot + lean * Vector3(0, 1.5, 0)
		if k == 0 or k == 3: # fourche
			for n: int in 3:
				piece(Transform3D(lean, top + lean * Vector3((n - 1) * 0.07, 0.16, 0)), Vector3(0.018, 0.32, 0.018), "bois", IRON, 0.0, 0.0, false)
			piece(Transform3D(lean, top), Vector3(0.18, 0.025, 0.025), "bois", IRON, 0.0, 0.0, false)
		elif k == 1: # pelle
			piece(Transform3D(lean, top + lean * Vector3(0, 0.12, 0)), Vector3(0.2, 0.28, 0.02), "bois", IRON * 1.6, 0.0, 0.0, false)
		elif k == 2: # râteau
			piece(Transform3D(lean, top), Vector3(0.42, 0.04, 0.04), "bois", CUT * 0.8, 0.0, 0.0, false)
			for n: int in 7:
				piece(Transform3D(lean, top + lean * Vector3((n - 3) * 0.065, 0, 0.05)), Vector3(0.015, 0.015, 0.1), "bois", CUT * 0.7, 0.0, 0.0, false)
		else: # faux
			for n: int in 5:
				var a := n * 0.17
				piece(Transform3D(lean * Basis(Vector3.BACK, -a), top + lean * Vector3(0.1 + n * 0.12, 0.02 - n * n * 0.012, 0)), Vector3(0.14, 0.06 - n * 0.009, 0.012), "bois", IRON * 1.9, 0.0, 0.0, false)
	block(Vector3(0, 0.6, 0.1), Vector3(1.6, 1.2, 0.35), "Ratelier")
	return finish()


# --- Dehors, plus loin -------------------------------------------------------------

## Feu de camp éteint : pierres, bûches, trépied et marmite, deux rondins pour s'asseoir.
func campfire() -> StaticBody3D:
	begin("FeuDeCamp")
	for k: int in 11:
		var turn := Basis(Vector3.UP, k * TAU / 11.0)
		piece(Transform3D(turn, turn * Vector3(0, 0.07, 0.55)), Vector3(0.28, 0.2, 0.22), "enduit", ROCK * rng.randf_range(0.65, 0.95), 0.06, 0.02)
	piece(Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)), Vector3(0.85, 0.05, 0.85), "enduit", Color(0.17, 0.16, 0.15), 0.0, 0.0, false)
	for k: int in 5:
		var turn := Basis(Vector3.UP, k * TAU / 5.0) * Basis(Vector3.RIGHT, 0.5)
		tube(Transform3D(turn, turn * Vector3(0, 0, 0.2) + Vector3.UP * 0.14), 0.05, 0.55, "bois", Color(0.2, 0.17, 0.15), 0.04, 7)
	piece(Transform3D(Basis.IDENTITY, Vector3(0, 0.08, 0)), Vector3(0.3, 0.06, 0.3), "vitre", Color(0.95, 0.4, 0.15), 0.02, 0.01, false)
	for k: int in 3:
		var out := Vector3(sin(k * TAU / 3.0), 0, cos(k * TAU / 3.0))
		limb([out * 0.75 + Vector3.DOWN * 0.05, Vector3.UP * 1.65 - out * 0.06], [0.035, 0.025], "ecorce_chene", Color.WHITE, 6)
	_rope(Vector3.UP * 1.55, Vector3.UP * 0.86, 0.0)
	lathe(Transform3D(Basis.IDENTITY, Vector3.UP * 0.42), [Vector2(0.0, 0), Vector2(0.16, 0.03), Vector2(0.25, 0.16), Vector2(0.23, 0.32), Vector2(0.27, 0.36), Vector2(0.22, 0.35), Vector2(0.0, 0.28)], "bois", [IRON, IRON, IRON * 1.2, IRON * 1.2, IRON * 1.5, IRON, Color(0.3, 0.22, 0.14)], 12)
	for k: int in 2:
		var turn := Basis(Vector3.UP, 0.7 + k * 2.2)
		var at := turn * Vector3(0, 0.2, 1.55)
		limb([at + turn * Vector3(-0.75, 0, 0), at + turn * Vector3(0.75, 0, 0)], [0.21, 0.19], "ecorce_chene", Color.WHITE, 10, 0.2)
		_cut(at + turn * Vector3(-0.755, 0, 0), turn * Vector3.LEFT, 0.2)
		_cut(at + turn * Vector3(0.755, 0, 0), turn * Vector3.RIGHT, 0.185)
		_round(at, 0.2, 1.5, "Rondin", turn * Basis(Vector3.BACK, PI * 0.5))
	_round(Vector3(0, 0.3, 0), 0.6, 0.6, "Foyer")
	return finish()


## Barque de 3,4 m le long de z. À poser au niveau de l'eau, ou tirée sur la rive.
func boat() -> StaticBody3D:
	begin("Barque")
	var plank := looks[PLANK][1] as Color
	var hull := func(t: float, v: float, side: float) -> Vector3: # t de l'arrière à l'avant, v du fond au bord
		var wide := 0.62 * pow(sin(PI * clampf(t * 0.8 + 0.2, 0.0, 1.0)), 0.6) * (0.55 + 0.45 * sqrt(v))
		return Vector3(side * wide * (0.35 + 0.65 * v), -0.14 + v * (0.46 + 0.22 * pow(absf(t - 0.4) * 1.6, 2.0)), (t - 0.5) * 3.4 * (0.92 + 0.08 * v))
	for side: float in [-1.0, 1.0]:
		for row: int in 5: # bordé à clins
			for k: int in 12:
				var p: Array = [hull.call(k / 12.0, row / 5.0, side), hull.call(k / 12.0, (row + 1) / 5.0, side), hull.call((k + 1) / 12.0, (row + 1) / 5.0, side), hull.call((k + 1) / 12.0, row / 5.0, side)]
				for face: float in [1.0, -1.0]:
					var out := Vector3(side, -0.35, 0).normalized() * face
					var step := out * (0.02 if face > 0.0 else 0.0)
					var tint := plank * (0.85 + 0.08 * (row % 2)) * (1.0 if face > 0.0 else 0.72)
					_quad(_tool("bois"), [p[0] + step * 0.2, p[1] + step, p[2] + step, p[3] + step * 0.2], [out, out, out, out], p.map(func(c: Vector3) -> Vector2: return Vector2(c.y * 1.4, c.z) / 0.9), [tint * 0.8, tint, tint, tint * 0.8], [1, 1, 1, 1])
		var rim: Array[Vector3] = []
		var radii: Array[float] = []
		for k: int in 13:
			rim.append((hull.call(k / 12.0, 1.0, side) as Vector3) + Vector3.UP * 0.01)
			radii.append(0.035)
		limb(rim, radii, "bois", looks[BEAM][1], 5)
	for z: float in [-1.0, 0.1, 1.0]:
		_wood(Vector3(0, 0.17, z), Vector3(1.06 - absf(z) * 0.22, 0.045, 0.24), 1.05)
	_wood(Vector3(0, 0.15, -1.62), Vector3(0.68, 0.52, 0.06), 0.85)
	_wood(Vector3(0, -0.08, 0), Vector3(0.5, 0.04, 2.7), 0.7)
	for side: float in [-1.0, 1.0]: # les rames
		var turn := Basis(Vector3.UP, side * 0.13) * Basis(Vector3.RIGHT, 0.06)
		limb([turn * Vector3(side * 0.22, 0.25, -1.1), turn * Vector3(side * 0.22, 0.25, 1.1)], [0.022, 0.022], "bois", CUT, 6)
		piece(Transform3D(turn, turn * Vector3(side * 0.22, 0.25, 1.3)), Vector3(0.15, 0.025, 0.5), "bois", CUT, 0.0, 0.0, false)
	block(Vector3(0, 0.06, 0), Vector3(1.1, 0.4, 3.2), "Coque")
	return finish()


func rods() -> StaticBody3D:
	begin("Cannes")
	for k: int in 3:
		var lean := Vector3(rng.randf_range(-0.2, 0.2), 1, 0.5)
		limb([Vector3((k - 1) * 0.25, 0, 0), Vector3((k - 1) * 0.25, 0, 0) + lean * 1.2, Vector3((k - 1) * 0.25, 0, 0) + lean * 2.1 + Vector3(0, -0.15, 0.35)], [0.02, 0.014, 0.005], "bois", CUT * 0.9, 5)
	_basket(Vector3(0.6, 0, -0.1), 0.24)
	_barrel(Transform3D(Basis.IDENTITY, Vector3(-0.6, 0.2, 0)), 0.17, 0.4)
	return finish()


## Croix de chemin, sur ses marches.
func cross() -> StaticBody3D:
	begin("Calvaire")
	for k: int in 3:
		piece(Transform3D(Basis(Vector3.UP, 0.03 * k), Vector3(0, 0.1 + k * 0.2, 0)), Vector3(1.5 - k * 0.38, 0.21, 1.5 - k * 0.38), "enduit", ROCK * (0.88 + k * 0.05), 0.04, 0.015)
	piece(Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0)), Vector3(0.2, 1.9, 0.18), "enduit", ROCK, 0.035, 0.012, false)
	piece(Transform3D(Basis.IDENTITY, Vector3(0, 1.98, 0)), Vector3(0.86, 0.2, 0.17), "enduit", ROCK * 1.03, 0.035, 0.012, false)
	for k: int in 8:
		var turn := Basis(Vector3.BACK, k * TAU / 8.0)
		piece(Transform3D(turn, Vector3(0, 1.98, 0) + turn * Vector3(0, 0.3, 0)), Vector3(0.24, 0.07, 0.1), "enduit", ROCK * 0.92, 0.015, 0.004, false)
	for k: int in 3:
		bloom(Vector3((k - 1) * 0.3, 0.38, 0.45), [1, 3, 2][k], 0.4)
	block(Vector3(0, 0.3, 0), Vector3(1.5, 0.6, 1.5), "Marches")
	block(Vector3(0, 1.6, 0), Vector3(0.24, 1.9, 0.22), "Croix")
	return finish()


func cairn() -> StaticBody3D:
	begin("Cairn")
	var y := 0.0
	for k: int in 7:
		var wide := 0.85 - k * 0.1
		var tall := rng.randf_range(0.16, 0.24)
		piece(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.06, 0.06), rng.randf() * TAU, rng.randf_range(-0.06, 0.06))), Vector3(rng.randf_range(-0.04, 0.04), y + tall * 0.5, rng.randf_range(-0.04, 0.04))), Vector3(wide, tall, wide * 0.8), "enduit", ROCK * rng.randf_range(0.8, 1.08), 0.06, 0.03)
		y += tall * 0.93
	_round(Vector3(0, 0.55, 0), 0.38, 1.1, "Cairn")
	return finish()


## Le pavage du milieu de la place : des pavés usés, en cercles, clairsemés au bord. À plat, sans collision.
func cobbles() -> StaticBody3D:
	begin("Paves")
	var ring := 0
	while ring < 19:
		var radius := 0.3 + ring * 0.4
		var count := maxi(3, roundi(radius * TAU / 0.5))
		var shift := rng.randf()
		for k: int in count:
			if ring > 12 and rng.randf() < (ring - 12) * 0.13:
				continue
			var turn := Basis(Vector3.UP, (k + shift + rng.randf_range(-0.06, 0.06)) * TAU / count)
			var at := turn * Vector3(0, rng.randf_range(0.02, 0.045), radius + rng.randf_range(-0.02, 0.02))
			var half := Vector3(radius * PI / count - 0.018, 0.0, 0.185) * rng.randf_range(0.92, 1.0)
			var tint := ROCK.lerp(Color(0.44, 0.38, 0.32), rng.randf() * 0.7) * rng.randf_range(0.62, 0.9)
			var top: Array = []
			var foot: Array = []
			for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
				top.append(at + turn * Vector3(corner.x * half.x * 0.8, 0, corner.y * half.z * 0.8))
				foot.append(at + turn * Vector3(corner.x * half.x, -0.09, corner.y * half.z))
			var flat := func(c: Vector3) -> Vector2: return Vector2(c.x, c.z) / 1.6 + Vector2(k * 0.37, ring * 0.21)
			_quad(_tool("enduit"), top, [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], top.map(flat), [tint, tint, tint, tint], [1, 1, 1, 1])
			for n: int in 4:
				var edge: Array = [foot[n], foot[(n + 1) % 4], top[(n + 1) % 4], top[n]]
				var out: Vector3 = (((foot[n] + foot[(n + 1) % 4]) * 0.5 - at) * Vector3(1, 0, 1)).normalized() + Vector3.UP
				var normal := out.normalized()
				_quad(_tool("enduit"), edge, [normal, normal, normal, normal], edge.map(flat), [tint * 0.6, tint * 0.6, tint, tint], [1, 1, 1, 1])
		ring += 1
	return finish()


## Bougies fondues et petites offrandes : l'autel, les tombes.
func candles() -> StaticBody3D:
	begin("Bougies")
	for k: int in 6:
		var at := Vector3(sin(k * 2.4), 0, cos(k * 2.4)) * sqrt(k) * 0.09
		var tall := rng.randf_range(0.07, 0.2)
		lathe(Transform3D(Basis.IDENTITY, at), [Vector2(0.05, 0), Vector2(0.032, 0.015), Vector2(0.028, tall), Vector2(0, tall)], "toile", [LINEN * 0.9, LINEN, LINEN * 1.1, LINEN], 8)
		piece(Transform3D(Basis.IDENTITY, at + Vector3.UP * (tall + 0.03)), Vector3(0.014, 0.045, 0.014), "vitre", Color(1.0, 0.7, 0.3), 0.0, 0.0, false)
	return finish()


## Bûches fendues, billot et hache.
func chopping() -> StaticBody3D:
	begin("Billot")
	limb([Vector3(0, -0.05, 0), Vector3(0, 0.45, 0)], [0.32, 0.29], "ecorce_chene", Color.WHITE, 11)
	_cut(Vector3(0, 0.45, 0), Vector3.UP, 0.29)
	var turn := Basis(Vector3.BACK, 0.6)
	_wood(Vector3(-0.12, 0.72, 0), Vector3(0.04, 0.72, 0.035), 1.3, turn, 0.0)
	piece(Transform3D(turn, Vector3(0.05, 0.5, 0)), Vector3(0.09, 0.13, 0.04), "bois", IRON * 1.7, 0.0, 0.0, false)
	for k: int in 11:
		var a := k * 2.4
		var at := Vector3(sin(a), 0, cos(a)) * (0.5 + 0.06 * k) + Vector3.UP * 0.07
		piece(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf() * 1.5)), at), Vector3(0.11, 0.13, 0.42), "bois", CUT * rng.randf_range(0.75, 1.05), 0.0, 0.015, false)
	_round(Vector3(0, 0.23, 0), 0.31, 0.46, "Billot")
	return finish()
