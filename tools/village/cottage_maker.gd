extends "res://tools/village/house_maker.gd"
## Les mêmes bâtiments, soignés : chaume épais, colombage, pierres une à une, volets, vraies matières peintes.
## Le plan, les portes et les collisions sont ceux de house_maker.gd : seul ce qui se voit change.

const MATTERS: String = "res://decor/batiments/matieres/"
const FLORE: Dictionary[String, String] = {"roche": "res://decor/flore/matieres/roche.tres", "ecorce_chene": "res://decor/flore/matieres/ecorce_chene.tres",
	"ecorce_sapin": "res://decor/flore/matieres/ecorce_sapin.tres", "ecorce_bouleau": "res://decor/flore/matieres/ecorce_bouleau.tres",
	"fougere": "res://decor/flore/matieres/fougere.tres", "ronce": "res://decor/flore/matieres/ronce.tres",
	"lierre": "res://decor/flore/matieres/lierre.tres", "fleurs": "res://decor/flore/matieres/fleurs.tres"} ## celles de la forêt
const TILE: Dictionary[String, float] = {"enduit": 2.8, "bois": 0.9, "pierre": 2.0, "chaume": 2.0, "tuile": 1.6, "toile": 0.8, "vitre": 1.0, "roche": 2.0, "ecorce_chene": 2.0, "ecorce_sapin": 2.0, "ecorce_bouleau": 2.0} ## m par image
## Ancienne couleur unie -> matière et couleur, un peu éteinte
var looks: Dictionary[Color, Array] = {
	PLASTER: ["enduit", Color(0.70, 0.61, 0.47)], CREAM: ["enduit", Color(0.78, 0.74, 0.64)], BEAM: ["bois", Color(0.36, 0.29, 0.22)],
	PLANK: ["bois", Color(0.50, 0.40, 0.29)], STONE: ["pierre", Color(0.60, 0.58, 0.53)], DARK_STONE: ["pierre", Color(0.49, 0.47, 0.43)],
	THATCH: ["chaume", Color(0.58, 0.51, 0.40)], OLD_THATCH: ["chaume", Color(0.49, 0.46, 0.39)], BRICK: ["tuile", Color(0.47, 0.33, 0.28)],
	HAY: ["chaume", Color(0.63, 0.56, 0.40)], DARK: ["bois", Color(0.17, 0.15, 0.13)]}
const SHUTTERS: Array[Color] = [Color(0.44, 0.31, 0.27), Color(0.36, 0.41, 0.38), Color(0.39, 0.43, 0.46), Color(0.43, 0.41, 0.34)]
const ROCK := Color(0.56, 0.54, 0.49)

var rng := RandomNumberGenerator.new()
var _shutter: Color


func begin(title: String) -> void:
	super(title)
	rng.seed = hash(title)
	_shutter = SHUTTERS[rng.randi() % SHUTTERS.size()]


func finish() -> StaticBody3D:
	commit("Mesh")
	return _body


## Une surface par matière, dans un seul maillage.
func commit(title: String) -> void:
	if _tools.is_empty():
		return
	var mesh := ArrayMesh.new()
	for matter: String in _tools:
		var tool := _tools[matter] as SurfaceTool
		tool.set_material(load(FLORE.get(matter, MATTERS + matter + ".tres") as String) as Material)
		tool.index()
		tool.generate_tangents()
		tool.commit(mesh)
	_tools.clear()
	var seen := MeshInstance3D.new()
	seen.name = title
	seen.mesh = mesh
	_body.add_child(seen)
	_body.move_child(seen, 0)


# --- Pièces ----------------------------------------------------------------

func _tool(matter: String) -> SurfaceTool:
	if not _tools.has(matter):
		_tools[matter] = SurfaceTool.new()
		_tools[matter].begin(Mesh.PRIMITIVE_TRIANGLES)
	return _tools[matter]


## Matière et couleur d'une ancienne couleur unie, éclaircie ou assombrie comprise.
func _look(color: Color, straw: bool) -> Array:
	var best: Color = PLANK
	var gap := INF
	for known: Color in looks:
		var away := absf(known.h - color.h) + absf(known.s - color.s) * 0.7 + absf(known.v - color.v) * 0.5
		if straw and (looks[known][0] as String) != "chaume":
			away += 10.0
		if away < gap:
			gap = away
			best = known
	var tint: Color = looks[best][1]
	return [looks[best][0], tint * (color.v / best.v)]


## Un point ; `clean` : 1 net, 0 sale.
func _put(tool: SurfaceTool, at: Vector3, normal: Vector3, uv: Vector2, tint: Color, clean: float = 1.0) -> void:
	tool.set_normal(normal)
	tool.set_uv(uv)
	tool.set_color(Color(clampf(tint.r, 0, 1), clampf(tint.g, 0, 1), clampf(tint.b, 0, 1), clampf(clean, 0, 1)))
	tool.add_vertex(at)


## Quatre coins dans l'ordre du tour ; retourné tout seul si besoin.
func _quad(tool: SurfaceTool, p: Array, n: Array, uv: Array, tint: Array, clean: Array) -> void:
	var front: Vector3 = (n[0] + n[1] + n[2] + n[3])
	var order := [0, 1, 2, 0, 2, 3]
	if (p[2] - p[0]).cross(p[1] - p[0]).dot(front) < 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for k: int in order:
		_put(tool, p[k], n[k], uv[k], tint[k], clean[k])


## Bloc taillé : arêtes rabattues et arrondies, coins un peu faux, fil du bois dans la longueur.
func piece(place: Transform3D, size: Vector3, matter: String, tint: Color, bevel: float = 0.02, rough: float = 0.0, dirt: bool = true) -> void:
	var tool := _tool(matter)
	var tile := TILE[matter]
	var grain := 1 if size.y >= size.x and size.y >= size.z else (0 if size.x >= size.z else 2)
	if matter == "tuile": # les rangs suivent la pente, donc x
		grain = 0
	tint = tint * rng.randf_range(0.9, 1.1)
	var shift := Vector2(rng.randf(), rng.randf())
	var half := size * 0.5
	bevel = minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.6)
	var corners: Array[Vector3] = []
	for k: int in 8:
		corners.append(Vector3(half.x * (1 if k & 1 else -1), half.y * (1 if k & 2 else -1), half.z * (1 if k & 4 else -1)) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * rough)
	var spot := func(k: int, axis: int) -> Array: # le coin k vu de la face `axis`
		var at := corners[k]
		for other: int in 3:
			if other != axis:
				at[other] -= bevel * (1 if k & (1 << other) else -1)
		var normal := Vector3.ZERO
		normal[axis] = 1 if k & (1 << axis) else -1
		var u_axis := (axis + 1) % 3
		var v_axis := (axis + 2) % 3
		if u_axis == grain or (v_axis != grain and u_axis == 1):
			u_axis = v_axis
			v_axis = (axis + 1) % 3
		var out := place * at
		return [out, (place.basis * normal).normalized(), Vector2(at[u_axis], -at[v_axis]) / tile + shift, _clean(out.y) if dirt else 1.0]
	var emit := func(rows: Array) -> void:
		_quad(tool, rows.map(func(r: Array) -> Vector3: return r[0]), rows.map(func(r: Array) -> Vector3: return r[1]), rows.map(func(r: Array) -> Vector2: return r[2]), [tint, tint, tint, tint], rows.map(func(r: Array) -> float: return r[3]))
	for axis: int in 3:
		var a := 1 << ((axis + 1) % 3)
		var b := 1 << ((axis + 2) % 3)
		for side: int in 2:
			var k := side << axis
			emit.call([spot.call(k, axis), spot.call(k | a, axis), spot.call(k | a | b, axis), spot.call(k | b, axis)])
		if bevel < 0.006:
			continue
		for k: int in [0, a, b, a | b]: # les quatre arêtes le long de cet axe
			var e := k | (1 << axis)
			var i := (axis + 1) % 3
			var j := (axis + 2) % 3
			emit.call([spot.call(k, i), spot.call(e, i), spot.call(e, j), spot.call(k, j)])
	if bevel >= 0.006:
		for k: int in 8:
			var rows: Array = [spot.call(k, 0), spot.call(k, 1), spot.call(k, 2)]
			if (rows[2][0] - rows[0][0]).cross(rows[1][0] - rows[0][0]).dot(rows[0][1] + rows[1][1] + rows[2][1]) < 0.0:
				rows.reverse()
			for r: Array in rows:
				_put(tool, r[0], r[1], r[2], tint, r[3])


## Au pied des murs, la boue et la mousse remontent.
static func _clean(y: float) -> float:
	return smoothstep(-0.25, 0.75, y)


## Les anciennes boîtes unies : murs d'enduit en bandes, tout le reste en blocs taillés.
func box(at: Vector3, size: Vector3, color: Color, solid: String = "", turn: Basis = Basis.IDENTITY, straw: bool = false) -> void:
	var look := _look(color, straw)
	var least := minf(size.x, minf(size.y, size.z))
	if size.y > 1.2 and look[0] in ["enduit", "pierre"]:
		_wall(Transform3D(turn, at), size, look[0], look[1])
	else:
		piece(Transform3D(turn, at), size, look[0], look[1], clampf(least * 0.16, 0.0, 0.035) if least > 0.04 else 0.0, clampf(least * 0.05, 0.0, 0.012))
	if solid != "":
		block(at, size, solid, turn)


## Mur en bandes couchées : assez de points pour salir le pied et l'ombre du toit.
func _wall(place: Transform3D, size: Vector3, matter: String, tint: Color) -> void:
	var tool := _tool(matter)
	var tile := TILE[matter]
	var half := size * 0.5
	var levels: Array[float] = [-half.y]
	for step: float in [0.35, 0.8, 1.4]:
		if step < size.y - 0.5:
			levels.append(step - half.y)
	levels.append_array([half.y - 0.35, half.y])
	var shift := rng.randf()
	for side: int in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		var wide := half.x if side % 2 == 0 else half.z
		var deep := half.z if side % 2 == 0 else half.x
		var normal := (place.basis * turn * Vector3.BACK).normalized()
		for k: int in levels.size() - 1:
			var p: Array = []
			var uv: Array = []
			var clean: Array = []
			var tints: Array = []
			for corner: Array in [[-1, k], [-1, k + 1], [1, k + 1], [1, k]]:
				var y: float = levels[corner[1]]
				var at: Vector3 = place * (turn * Vector3(corner[0] * wide, y, deep))
				p.append(at)
				uv.append(Vector2(corner[0] * wide / tile + shift + side * 0.3, -at.y / tile))
				clean.append(_clean(at.y))
				tints.append(tint * (0.78 if corner[1] == levels.size() - 1 else 1.0))
			_quad(tool, p, [normal, normal, normal, normal], uv, tints, clean)
	for side: float in [-1.0, 1.0]:
		var normal := (place.basis * Vector3(0, side, 0)).normalized()
		var p: Array = [Vector3(-1, side, -1), Vector3(1, side, -1), Vector3(1, side, 1), Vector3(-1, side, 1)].map(func(c: Vector3) -> Vector3: return place * (c * half))
		_quad(tool, p, [normal, normal, normal, normal], p.map(func(c: Vector3) -> Vector2: return Vector2(c.x, c.z) / tile), [tint, tint, tint, tint], [1, 1, 1, 1])


func round_part(at: Vector3, radius: float, high: float, color: Color, solid: String = "", top: float = -1.0, sides: int = 9, turn: Basis = Basis.IDENTITY, straw: bool = false) -> void:
	var look := _look(color, straw)
	var place := Transform3D(turn, at)
	tube(place, radius, high, look[0], look[1], top, sides)
	if solid != "":
		var made := CollisionShape3D.new()
		made.name = solid
		made.shape = CylinderShape3D.new()
		(made.shape as CylinderShape3D).radius = radius
		(made.shape as CylinderShape3D).height = high
		made.transform = place
		_body.add_child(made, true)


func tube(place: Transform3D, radius: float, high: float, matter: String, tint: Color, top: float = -1.0, sides: int = 9) -> void:
	var tool := _tool(matter)
	var tile := TILE[matter]
	var turn := place.basis
	var upper := radius if top < 0.0 else top
	tint = tint * rng.randf_range(0.9, 1.1)
	var shift := rng.randf()
	var sharp := sides < 6 # flèche carrée : des faces nettes
	if not sharp:
		sides = maxi(sides, 12 if radius > 0.3 else 8)
	for k: int in sides:
		var a := Vector3(sin(k * TAU / sides), 0, cos(k * TAU / sides))
		var b := Vector3(sin((k + 1) * TAU / sides), 0, cos((k + 1) * TAU / sides))
		var slope := Vector3.UP * (radius - upper) / high
		var na := (a + slope).normalized()
		var nb := (b + slope).normalized()
		if sharp:
			na = ((a + b) * 0.5 + slope).normalized()
			nb = na
		var p: Array = [place * (a * radius + Vector3.DOWN * high * 0.5), place * (a * upper + Vector3.UP * high * 0.5), place * (b * upper + Vector3.UP * high * 0.5), place * (b * radius + Vector3.DOWN * high * 0.5)]
		var u := k * TAU / sides * radius / tile + shift
		var w := (k + 1) * TAU / sides * radius / tile + shift
		_quad(tool, p, [turn * na, turn * na, turn * nb, turn * nb], [Vector2(u, high / tile), Vector2(u, 0), Vector2(w, 0), Vector2(w, high / tile)], [tint, tint, tint, tint], p.map(func(c: Vector3) -> float: return _clean(c.y)))
		for end: float in [-1.0, 1.0]: # le bout : du bois clair, coupé
			var r := radius if end < 0.0 else upper
			var middle := place * (Vector3.UP * end * high * 0.5)
			var normal := turn * Vector3.UP * end
			var c1 := place * (a * r + Vector3.UP * end * high * 0.5)
			var c2 := place * (b * r + Vector3.UP * end * high * 0.5)
			var order := [middle, c1, c2] if (c2 - middle).cross(c1 - middle).dot(normal) > 0.0 else [middle, c2, c1]
			for q: Vector3 in order:
				_put(tool, q, normal, Vector2(q.x + q.y, q.z) / tile, tint * 1.25)


func face(points: Array, inside: Vector3, color: Color, straw: bool = false) -> void:
	var look := _look(color, straw)
	var tool := _tool(look[0])
	var normal: Vector3 = (points[2] - points[0]).cross(points[1] - points[0]).normalized()
	if normal.dot(points[0] - inside) < 0.0:
		normal = -normal
	var right := normal.cross(Vector3.UP).normalized() if absf(normal.y) < 0.95 else Vector3.RIGHT
	var up := right.cross(normal)
	for k: int in range(1, points.size() - 1):
		var order := [points[0], points[k], points[k + 1]]
		if (order[2] - order[0]).cross(order[1] - order[0]).dot(normal) < 0.0:
			order.reverse()
		for q: Vector3 in order:
			_put(tool, q, normal, Vector2(q.dot(right), -q.dot(up)) / TILE[look[0]], look[1])


# --- Maison ------------------------------------------------------------------

func house(title: String, wide: float, deep: float, wall: Color, roof: Color, door_a: float, door_b: float, chimney: bool) -> StaticBody3D:
	begin(title)
	var x := wide * 0.5
	var z := deep * 0.5
	for side: float in [-1.0, 1.0]:
		var door := door_a if side < 0.0 else door_b
		_pierced(z, side, wide, door, wall, "A" if side < 0.0 else "B")
		box(Vector3(side * x, WALL * 0.5, 0), Vector3(0.2, WALL, deep - 0.2), wall, "CoteE" if side > 0 else "CoteO")
	var frame := looks[BEAM][1] as Color
	for k: int in 4:
		var turn := Basis(Vector3.UP, k * PI * 0.5)
		var long := wide if k % 2 == 0 else deep
		var out := z if k % 2 == 0 else x
		var door := INF
		if k == 0:
			door = door_b
		elif k == 2:
			door = -door_a # vu de dehors, la façade nord est retournée
		_side(turn, long, out, door, frame)
		piece(Transform3D(turn, turn * Vector3(long * 0.5 + 0.02, WALL * 0.5 + 0.12, out + 0.02)), Vector3(0.27, WALL - 0.2, 0.27), "bois", frame, 0.03, 0.012)
		var rafters := roundi(long / 0.75)
		for n: int in rafters: # le bout des chevrons, sous le chaume
			piece(Transform3D(turn, turn * Vector3((n + 0.5) / rafters * long - long * 0.5, WALL - 0.07, out + 0.2)), Vector3(0.09, 0.11, 0.42), "bois", frame * 0.8, 0.0, 0.0, false)
	_inside(wide, deep)
	_thatch(wide, deep, _look(roof, true)[1])
	if chimney:
		_chimney(wide * 0.2)
	commit("Mesh")
	if title == "Auberge":
		_inn(z)
		commit("DebordeEnseigne")
	return _body


## L'enduit et les collisions ; le bois est posé par _side.
func _pierced(z: float, side: float, wide: float, door: float, wall: Color, name_end: String) -> void:
	var x := wide * 0.5
	var left := door - DOOR * 0.5 + x
	var right := x - door - DOOR * 0.5
	box(Vector3(-x + left * 0.5, WALL * 0.5, side * z), Vector3(left, WALL, 0.2), wall, "Gauche" + name_end)
	box(Vector3(x - right * 0.5, WALL * 0.5, side * z), Vector3(right, WALL, 0.2), wall, "Droite" + name_end)
	box(Vector3(door, 2.425, side * z), Vector3(DOOR, 0.55, 0.2), wall, "Linteau" + name_end)


## Un côté vu de dehors : s le long du mur, vers la droite. Pierres, colombage, fenêtres, porte.
func _side(turn: Basis, long: float, out: float, door: float, frame: Color) -> void:
	var half := long * 0.5
	var parts: Array[Vector2] = [Vector2(-half, half)]
	if door != INF:
		parts = [Vector2(-half, door - DOOR * 0.5 - 0.16), Vector2(door + DOOR * 0.5 + 0.16, half)]
		_door(turn, door, out, parts, half, frame)
	var beam := func(s: float, y: float, size: Vector3, tilt: float = 0.0) -> void:
		piece(Transform3D(turn * Basis(Vector3.BACK, tilt), turn * Vector3(s, y, out + 0.085)), size, "bois", frame, 0.022, 0.012)
	beam.call(0.0, WALL - 0.13, Vector3(long - 0.2, 0.22, 0.16))
	for part: Vector2 in parts:
		var width := part.y - part.x
		var middle := (part.x + part.y) * 0.5
		_plinth(turn, part, out)
		beam.call(middle, 0.5, Vector3(width, 0.17, 0.17))
		var posts: Array[float] = []
		var windows: Array[float] = []
		if width > 4.6:
			windows = [part.x + width * 0.27, part.x + width * 0.73]
		elif width > 1.9:
			windows = [middle]
		for w: float in windows:
			posts.append_array([w - 0.42, w + 0.42])
			_window(turn, w, out, frame)
		if windows.is_empty() and width > 1.0:
			posts.append(middle)
		elif windows.size() == 2:
			posts.append(middle)
		posts.sort()
		for s: float in posts:
			beam.call(s, 1.52, Vector3(0.15, 1.92, 0.14), rng.randf_range(-0.012, 0.012))
		var stops: Array[float] = [part.x + (0.14 if part.x == -half else 0.0)]
		stops.append_array(posts)
		stops.append(part.y - (0.14 if part.y == half else 0.0))
		for k: int in stops.size() - 1:
			var gap := stops[k + 1] - stops[k]
			var at := (stops[k + 1] + stops[k]) * 0.5
			beam.call(at, 1.3, Vector3(gap - 0.06, 0.14, 0.13))
			if gap < 0.45 or gap > 1.9 or (windows.size() > 0 and windows.any(func(w: float) -> bool: return absf(w - at) < 0.1)):
				continue
			var lean := -1.0 if at < middle else 1.0 # les écharpes montent vers la porte ou la fenêtre
			for row: Vector2 in [Vector2(0.9, 0.66), Vector2(1.86, 0.98)]: # hauteur du milieu, course
				var span := Vector2(gap - 0.12, row.y)
				beam.call(at, row.x, Vector3(0.12, span.length() * 0.97, 0.1), atan2(span.x, span.y) * lean)


## Soubassement : des pierres posées une à une, qui dépassent un peu du mur.
func _plinth(turn: Basis, part: Vector2, out: float) -> void:
	var s := part.x - (0.1 if part.x < 0.0 and rng.randf() < 2.0 else 0.0)
	while s < part.y - 0.05:
		var width := minf(rng.randf_range(0.32, 0.62), part.y + 0.06 - s)
		if part.y - s - width < 0.2:
			width = part.y + 0.06 - s
		var tint := ROCK.lerp(Color(0.5, 0.47, 0.4), rng.randf()) * rng.randf_range(0.82, 1.1)
		piece(Transform3D(turn, turn * Vector3(s + width * 0.5, 0.17, out + 0.1)), Vector3(width - 0.015, rng.randf_range(0.48, 0.56), rng.randf_range(0.2, 0.27)), "enduit", tint, 0.06, 0.025)
		s += width


func _window(turn: Basis, s: float, out: float, frame: Color) -> void:
	var part := func(at: Vector3, size: Vector3, matter: String, tint: Color, bevel: float = 0.0) -> void:
		piece(Transform3D(turn, turn * Vector3(s + at.x, at.y, out + at.z)), size, matter, tint, bevel, 0.0, false)
	for n: int in 9: # neuf carreaux, pas deux pareils
		var spot := Vector3((n % 3 - 1) * 0.235, 1.82 + (floori(n / 3.0) - 1) * 0.3, 0.103)
		part.call(spot, Vector3(0.24, 0.3, 0.02), "vitre", Color(0.42, 0.40, 0.33) * rng.randf_range(0.7, 1.35))
		part.call(spot * Vector3(1, 1, -1), Vector3(0.24, 0.3, 0.02), "vitre", Color(0.72, 0.77, 0.76) * rng.randf_range(0.93, 1.05)) # dedans, le jour
	if rng.randf() < 0.6:
		_flowers(turn, turn * Vector3(s, 1.27, out + 0.3), frame)
	for y: float in [1.39, 2.27]:
		part.call(Vector3(0, y, 0.12), Vector3(0.72, 0.08, 0.12), "bois", frame * 0.9, 0.015)
	for m: float in [-0.12, 0.12]:
		part.call(Vector3(m, 1.82, 0.12), Vector3(0.028, 0.86, 0.03), "bois", frame * 0.75)
	for y: float in [1.67, 1.97]:
		part.call(Vector3(0, y, 0.12), Vector3(0.7, 0.028, 0.03), "bois", frame * 0.75)
	part.call(Vector3(0, 1.35, 0.2), Vector3(0.98, 0.07, 0.2), "bois", frame * 1.15, 0.02) # l'appui
	for side: float in [-1.0, 1.0]: # les volets, ouverts contre le mur
		for k: int in 3:
			part.call(Vector3(side * (0.52 + k * 0.125), 1.83, 0.185), Vector3(0.118, 0.92 + rng.randf_range(-0.02, 0.02), 0.03), "bois", _shutter * rng.randf_range(0.88, 1.12), 0.0)
		for y: float in [1.55, 2.12]:
			part.call(Vector3(side * 0.645, y, 0.215), Vector3(0.36, 0.075, 0.03), "bois", _shutter * 0.82, 0.0)


## Jardinière sous la fenêtre.
func _flowers(turn: Basis, at: Vector3, frame: Color) -> void:
	piece(Transform3D(turn, at), Vector3(0.72, 0.15, 0.17), "bois", frame * 1.2, 0.012, 0.0, false)
	for k: int in 26:
		var spot := Vector3(rng.randf_range(-0.34, 0.34), rng.randf_range(0.05, 0.2), rng.randf_range(-0.07, 0.11))
		var lean := Basis.from_euler(Vector3(rng.randf_range(-0.9, 0.9), rng.randf() * TAU, rng.randf_range(-0.9, 0.9)))
		var flower := k % 3 == 0
		var tint := [Color(0.66, 0.36, 0.33), Color(0.74, 0.7, 0.6), Color(0.68, 0.55, 0.3)][k % 9 / 3] as Color if flower else Color(0.29, 0.36, 0.21) * rng.randf_range(0.8, 1.2)
		piece(Transform3D(turn * lean, at + turn * spot + Vector3.UP * (0.05 if flower else 0.0)), Vector3(0.07, 0.025, 0.07) if flower else Vector3(0.05, 0.02, 0.17), "toile", tint, 0.0, 0.012, false)


## Lanterne accrochée près de la porte.
func _lamp(turn: Basis, at: Vector3) -> void:
	var iron := Color(0.15, 0.145, 0.14)
	for row: Array in [[Vector3(0, 0.2, 0.1), Vector3(0.03, 0.03, 0.26)], [Vector3(0, 0.12, 0.2), Vector3(0.012, 0.14, 0.012)], [Vector3(0, 0.05, 0.2), Vector3(0.17, 0.03, 0.17)], [Vector3(0, 0.075, 0.2), Vector3(0.1, 0.03, 0.1)], [Vector3(0, -0.2, 0.2), Vector3(0.16, 0.03, 0.16)],
			[Vector3(-0.06, -0.075, 0.14), Vector3(0.016, 0.24, 0.016)], [Vector3(0.06, -0.075, 0.14), Vector3(0.016, 0.24, 0.016)], [Vector3(-0.06, -0.075, 0.26), Vector3(0.016, 0.24, 0.016)], [Vector3(0.06, -0.075, 0.26), Vector3(0.016, 0.24, 0.016)]]:
		piece(Transform3D(turn, at + turn * row[0]), row[1], "bois", iron, 0.0, 0.0, false)
	piece(Transform3D(turn, at + turn * Vector3(0, -0.075, 0.2)), Vector3(0.11, 0.22, 0.11), "vitre", Color(1.0, 0.72, 0.36), 0.0, 0.0, false)


func _door(turn: Basis, door: float, out: float, parts: Array[Vector2], half: float, frame: Color) -> void:
	for side: float in [-1.0, 1.0]:
		piece(Transform3D(turn, turn * Vector3(door + side * (DOOR * 0.5 + 0.09), 1.12, out + 0.02)), Vector3(0.19, 2.24, 0.36), "bois", frame, 0.03, 0.012)
		var part := parts[0] if side < 0.0 else parts[1]
		var room := part.y - part.x - (0.15 if absf(part.x if side < 0.0 else part.y) == half else 0.0)
		if room < 0.72 or (room > 1.9 and room * 0.5 - 0.95 < 0.75):
			continue # un volet ou l'angle gêne : pas de battant de ce côté
		var hinge := door + side * (DOOR * 0.5 + 0.2)
		for k: int in 4: # un battant, grand ouvert contre le mur
			piece(Transform3D(turn, turn * Vector3(hinge + side * (0.09 + k * 0.172), 1.14, out + 0.235)), Vector3(0.162, 2.02 + rng.randf_range(-0.015, 0.015), 0.045), "bois", _shutter * rng.randf_range(0.8, 1.0), 0.01)
		for y: float in [0.45, 1.8]:
			piece(Transform3D(turn, turn * Vector3(hinge + side * 0.34, y, out + 0.27)), Vector3(0.68, 0.05, 0.02), "bois", Color(0.14, 0.14, 0.14), 0.0)
	piece(Transform3D(turn, turn * Vector3(door, 2.27, out + 0.04)), Vector3(DOOR + 0.62, 0.24, 0.4), "bois", frame, 0.035, 0.015)
	_lamp(turn, turn * Vector3(door + (1.12 if door < 0.0 else -1.12), 2.12, out + 0.16))
	piece(Transform3D(turn, turn * Vector3(door, 0.0, out + 0.16)), Vector3(DOOR + 0.1, 0.09, 0.62), "enduit", ROCK * 0.95, 0.03, 0.015)


func _inside(wide: float, deep: float) -> void:
	var plank := looks[PLANK][1] as Color
	var rows := roundi(deep / 0.36)
	for k: int in rows:
		piece(Transform3D(Basis.IDENTITY, Vector3(0, 0.004, (k + 0.5) / rows * deep - deep * 0.5)), Vector3(wide - 0.1, 0.05, deep / rows - 0.012), "bois", plank * rng.randf_range(0.7, 0.9), 0.0, 0.0, false)
	piece(Transform3D(Basis.IDENTITY, Vector3(0, WALL + 0.03, 0)), Vector3(wide - 0.1, 0.05, deep - 0.1), "bois", plank * 0.7, 0.0, 0.0, false)
	for k: int in 5: # les solives
		piece(Transform3D(Basis.IDENTITY, Vector3((k - 2) * wide * 0.2, WALL - 0.08, 0)), Vector3(0.17, 0.18, deep - 0.2), "bois", looks[BEAM][1], 0.02, 0.01, false)
	var x := wide * 0.5
	block(Vector3(x - 0.6, 0.4, 0), Vector3(0.8, 0.8, 0.9), "Caisse") # un coffre ferré
	piece(Transform3D(Basis.IDENTITY, Vector3(x - 0.6, 0.33, 0)), Vector3(0.74, 0.62, 0.9), "bois", plank * 0.9, 0.02, 0.0, false)
	piece(Transform3D(Basis.IDENTITY, Vector3(x - 0.6, 0.71, 0)), Vector3(0.8, 0.16, 0.96), "bois", plank * 1.05, 0.05, 0.0, false)
	for end: float in [-0.3, 0.3]:
		piece(Transform3D(Basis.IDENTITY, Vector3(x - 0.6, 0.4, end)), Vector3(0.82, 0.8, 0.07), "bois", Color(0.17, 0.16, 0.15), 0.015, 0.0, false)
	block(Vector3(-x + 0.6, 0.22, 0), Vector3(0.9, 0.44, 1.7), "Lit")
	var bed := Vector3(-x + 0.6, 0, 0)
	for end: float in [-1.0, 1.0]:
		piece(Transform3D(Basis.IDENTITY, bed + Vector3(0, 0.38 if end < 0.0 else 0.3, end * 0.85)), Vector3(0.94, 0.76 if end < 0.0 else 0.6, 0.07), "bois", plank * 0.85, 0.02, 0.0, false)
		piece(Transform3D(Basis.IDENTITY, bed + Vector3(end * 0.43, 0.28, 0)), Vector3(0.06, 0.2, 1.65), "bois", plank * 0.85, 0.015, 0.0, false)
	piece(Transform3D(Basis.IDENTITY, bed + Vector3(0, 0.36, 0)), Vector3(0.8, 0.18, 1.6), "toile", Color(0.68, 0.65, 0.57), 0.06, 0.01, false)
	piece(Transform3D(Basis.IDENTITY, bed + Vector3(0, 0.4, 0.28)), Vector3(0.86, 0.17, 1.02), "toile", _shutter * 1.15, 0.06, 0.012, false)
	piece(Transform3D(Basis(Vector3.RIGHT, 0.15), bed + Vector3(0, 0.49, -0.6)), Vector3(0.6, 0.13, 0.34), "toile", Color(0.76, 0.74, 0.67), 0.06, 0.01, false)


func _chimney(s: float) -> void:
	block(Vector3(s, WALL + 2.0, 0), Vector3(0.6, 1.7, 0.6), "Cheminee")
	for k: int in 9: # deux pierres par rang, croisées
		var turn := Basis(Vector3.UP, PI * 0.5 * (k % 2) + rng.randf_range(-0.04, 0.04))
		var cut := rng.randf_range(0.24, 0.4)
		for part: Vector2 in [Vector2(-0.32, cut - 0.32), Vector2(cut - 0.32, 0.32)]:
			piece(Transform3D(turn, Vector3(s, WALL + 1.17 + k * 0.205, 0) + turn * Vector3((part.x + part.y) * 0.5, 0, 0)), Vector3(part.y - part.x - 0.012, 0.2, 0.64 + rng.randf_range(-0.04, 0.04)), "enduit", ROCK.lerp(Color(0.5, 0.45, 0.38), rng.randf()) * rng.randf_range(0.8, 1.05), 0.04, 0.014, false)
	piece(Transform3D(Basis.IDENTITY, Vector3(s, WALL + 2.96, 0)), Vector3(0.8, 0.13, 0.8), "enduit", ROCK * 0.95, 0.04, 0.015, false)
	for side: float in [-1.0, 1.0]:
		round_part(Vector3(s + side * 0.16, WALL + 3.08, 0), 0.11, 0.3, Color(0.36, 0.3, 0.26), "", 0.09)


# --- Chaume --------------------------------------------------------------------

## Anneau aux coins ronds, toujours le même nombre de points : le chaume est une seule peau, du dessous du bord jusqu'au faîte.
static func _ring(hx: float, hz: float, r: float) -> PackedVector3Array:
	var made := PackedVector3Array()
	r = minf(r, minf(hx, hz))
	for corner: int in 4:
		var turn := corner * PI * 0.5
		var c := Vector3((hx - r) * (1 if corner in [0, 3] else -1), 0, (hz - r) * (1 if corner < 2 else -1))
		for n: int in 6: # l'arc
			var around := turn + n / 5.0 * PI * 0.5
			made.append(c + Vector3(cos(around), 0, sin(around)) * r)
		var next := (corner + 1) % 4
		var c2 := Vector3((hx - r) * (1 if next in [0, 3] else -1), 0, (hz - r) * (1 if next < 2 else -1))
		var from := made[-1]
		var to := c2 + Vector3(cos(turn + PI * 0.5), 0, sin(turn + PI * 0.5)) * r
		for n: int in range(1, 9):
			made.append(from.lerp(to, n / 9.0))
	return made


func _thatch(wide: float, deep: float, tint: Color) -> void:
	var x := wide * 0.5 + EAVE
	var z := deep * 0.5 + EAVE
	block(Vector3(0, WALL + 0.1, 0), Vector3(x * 2.0, 0.2, z * 2.0), "ToitShape")
	var base := WALL + 0.2
	var ix := x - SKIRT
	var iz := z - SKIRT
	var high := iz * 0.88
	var ridge := ix - iz * 0.8
	convex(PackedVector3Array([Vector3(-ix, base, -iz), Vector3(ix, base, -iz), Vector3(ix, base, iz), Vector3(-ix, base, iz), Vector3(-ridge, base + high, 0), Vector3(ridge, base + high, 0)]), "PentesShape")
	(_body.get_node("ToitShape") as Node).set_meta("faite", high)
	# demi-largeurs, hauteur, arrondi, clarté
	var rows: Array[Array] = [[x - 0.75, z - 0.75, WALL + 0.02, 0.1, 0.35], [x - 0.42, z - 0.42, WALL - 0.06, 0.12, 0.42], [x - 0.1, z - 0.1, WALL - 0.17, 0.35, 0.5], [x - 0.02, z - 0.02, WALL - 0.13, 0.42, 0.62],
		[x + 0.03, z + 0.03, base - 0.08, 0.46, 0.86], [x - 0.04, z - 0.04, base + 0.02, 0.48, 1.0], [x - 0.35, z - 0.35, base + 0.09, 0.55, 1.02]]
	for k: int in 10:
		var t := k / 9.0
		var step := 0.035 if k in [3, 6] else 0.0 # deux rangs de bottes qui se recouvrent
		rows.append([lerpf(ix, ridge, t) + step, lerpf(iz, 0.03, t) + step, base + 0.15 + (high - 0.02) * t - 0.1 * sin(PI * t) + step, 0.6 * (1.0 - t) + 0.03, 1.08 if step > 0.0 else (0.88 if k in [2, 5] else 0.98)])
	var skin: Array[PackedVector3Array] = []
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.9
	for row: Array in rows:
		var ring := _ring(row[0], row[1], row[3])
		for n: int in ring.size():
			var at: Vector3 = ring[n] + Vector3.UP * row[2]
			var sway := noise.get_noise_3dv(at)
			ring[n] = at + Vector3(at.x / x, 0.7, at.z / z) * sway * (0.08 if row[4] > 0.7 else 0.03)
		skin.append(ring)
	var count := skin[0].size()
	var around := PackedFloat32Array([0.0]) # le chaume se resserre vers le faîte, comme le vrai
	for n: int in count:
		around.append(around[-1] + skin[4][n].distance_to(skin[4][(n + 1) % count]))
	var normals: Array[PackedVector3Array] = []
	for k: int in skin.size():
		var line := PackedVector3Array()
		for n: int in count:
			var along := skin[k][(n + 1) % count] - skin[k][(n - 1 + count) % count]
			var up := skin[mini(k + 1, skin.size() - 1)][n] - skin[maxi(k - 1, 0)][n]
			var normal := up.cross(along)
			if normal.length() < 0.0001:
				normal = Vector3.UP
			normal = normal.normalized()
			var outward := Vector3(skin[k][n].x / x, 0.0, skin[k][n].z / z)
			var aim := Vector3.DOWN if k < 3 else outward + Vector3.UP * (0.5 if k > 4 else -0.2) # dessous, bord, dessus
			if normal.dot(aim) < 0.0:
				normal = -normal
			line.append(normal)
		normals.append(line)
	var tool := _tool("chaume")
	var tile := TILE["chaume"]
	var v := 0.0
	for k: int in skin.size() - 1:
		var next := v + skin[k][3].distance_to(skin[k + 1][3])
		for n: int in count:
			var m := (n + 1) % count
			var p: Array = [skin[k][n], skin[k + 1][n], skin[k + 1][m], skin[k][m]]
			var tints: Array = []
			for q: Array in [[k, n], [k + 1, n], [k + 1, m], [k, m]]:
				var at: Vector3 = skin[q[0]][q[1]]
				var damp := clampf(noise.get_noise_3dv(at * 0.5 + Vector3(40, 0, 0)) * 1.6 + 0.12 - at.z * 0.05, 0.0, 0.55) if q[0] > 4 else 0.0 # la mousse, surtout au nord
				tints.append((tint * (rows[q[0]][4] as float) * (1.0 + noise.get_noise_3dv(at * 1.7) * 0.22)).lerp(Color(0.38, 0.42, 0.26), damp))
			_quad(tool, p, [normals[k][n], normals[k + 1][n], normals[k + 1][m], normals[k][m]], [Vector2(around[n], -v) / tile, Vector2(around[n], -next) / tile, Vector2(around[n + 1], -next) / tile, Vector2(around[n + 1], -v) / tile], tints, [1, 1, 1, 1])
		v = next
	_ridge(ridge, iz, base + 0.13 + high, high, tint)


## Le faîtage : une couche de plus, festonnée, tenue par des baguettes croisées.
func _ridge(ridge: float, iz: float, top: float, high: float, tint: Color) -> void:
	var tool := _tool("chaume")
	var tile := TILE["chaume"]
	var fall := Vector2(iz, -high).normalized() # la pente : vers dehors, vers le bas
	var steps := roundi(ridge * 2.0 / 0.13)
	var reach := ridge + 0.16
	for side: float in [-1.0, 1.0]:
		var lip := func(s: float, d: float, lift: float) -> Vector3:
			return Vector3(s, top + fall.y * d + lift, side * (fall.x * d + lift * 0.5))
		var normal := Vector3(0, fall.x, side * -fall.y).normalized()
		for n: int in steps:
			var a := lerpf(-reach, reach, float(n) / steps)
			var b := lerpf(-reach, reach, float(n + 1) / steps)
			var da := 0.5 + 0.09 * absf(sin(a * PI / 0.52))
			var db := 0.5 + 0.09 * absf(sin(b * PI / 0.52))
			var light := tint * 1.1
			_quad(tool, [lip.call(a, da, 0.09), lip.call(a, 0.0, 0.1), lip.call(b, 0.0, 0.1), lip.call(b, db, 0.09)], [normal, Vector3.UP, Vector3.UP, normal], [Vector2(a, 0) / tile, Vector2(a, -da) / tile, Vector2(b, -db) / tile, Vector2(b, 0) / tile], [light, light, light, light], [1, 1, 1, 1])
			var edge := (normal * -0.3 + Vector3(0, fall.y, side * fall.x)).normalized()
			_quad(tool, [lip.call(a, da, 0.09), lip.call(a, da - 0.01, -0.04), lip.call(b, db - 0.01, -0.04), lip.call(b, db, 0.09)], [edge, edge, edge, edge], [Vector2(a, 0) / tile, Vector2(a, 0.13) / tile, Vector2(b, 0.13) / tile, Vector2(b, 0) / tile], [tint * 0.6, tint * 0.6, tint * 0.6, tint * 0.6], [1, 1, 1, 1])
		var slope := Basis(Vector3.RIGHT, side * atan2(high, iz))
		for d: float in [0.13, 0.42]:
			piece(Transform3D(slope, lip.call(0.0, d, 0.105)), Vector3(reach * 2.0 - 0.1, 0.025, 0.03), "bois", Color(0.42, 0.34, 0.24), 0.0, 0.0, false)
		var crosses := roundi(reach * 2.0 / 0.34)
		for n: int in crosses:
			piece(Transform3D(slope * Basis(Vector3.UP, 0.75 if n % 2 else -0.75), lip.call(lerpf(-reach, reach, (n + 0.5) / crosses), 0.275, 0.1)), Vector3(0.022, 0.022, 0.42), "bois", Color(0.42, 0.34, 0.24), 0.0, 0.0, false)
	for end: float in [-1.0, 1.0]: # les deux bouts, fermés jusque dans le toit
		var tip := Vector3(end * reach, top + 0.1, 0)
		var low: Array[Vector3] = []
		var under: Array[Vector3] = []
		for n: int in 9:
			var around := (n / 8.0 - 0.5) * PI
			var far := absf(sin(around))
			var d := 0.5 + 0.09 * absf(sin(reach * PI / 0.52)) * far
			low.append(Vector3(end * (reach + cos(around) * 0.24), top + fall.y * d + 0.09 + cos(around) * 0.02, sin(around) * (fall.x * d + 0.045)))
			under.append(low[n] + Vector3(-end * 0.1, -0.16, -signf(low[n].z) * 0.06))
		for n: int in 8:
			var middle := (low[n] + low[n + 1]) * 0.5 - tip
			var normal := Vector3(end * (0.5 + absf(middle.x)), 0.5, middle.z * 1.6).normalized()
			var uv := [Vector2(low[n].z, 0) / tile, Vector2(low[n].z, -0.5) / tile, Vector2(low[n + 1].z, -0.5) / tile, Vector2(low[n + 1].z, 0) / tile]
			_quad(tool, [low[n], tip, tip + Vector3(0, 0, 0.001), low[n + 1]], [normal, normal, normal, normal], uv, [tint, tint * 1.1, tint * 1.1, tint], [1, 1, 1, 1])
			_quad(tool, [under[n], low[n], low[n + 1], under[n + 1]], [normal, normal, normal, normal], uv, [tint * 0.6, tint * 0.6, tint * 0.6, tint * 0.6], [1, 1, 1, 1])


## La taverne : une enseigne en fer et en bois près de la porte.
func _inn(z: float) -> void:
	var at := Vector3(2.55, 2.4, z + 0.1)
	piece(Transform3D(Basis.IDENTITY, at + Vector3(0, 0.12, 0.42)), Vector3(0.05, 0.05, 0.85), "bois", Color(0.15, 0.14, 0.14), 0.0, 0.0, false)
	piece(Transform3D(Basis(Vector3.RIGHT, 0.75), at + Vector3(0, -0.05, 0.2)), Vector3(0.035, 0.035, 0.45), "bois", Color(0.15, 0.14, 0.14), 0.0, 0.0, false)
	piece(Transform3D(Basis.IDENTITY, at + Vector3(0, -0.2, 0.52)), Vector3(0.05, 0.5, 0.56), "bois", looks[PLANK][1], 0.02, 0.005, false)
	for side: float in [-1.0, 1.0]: # une chope, des deux côtés
		piece(Transform3D(Basis.IDENTITY, at + Vector3(side * 0.03, -0.22, 0.5)), Vector3(0.02, 0.24, 0.2), "bois", Color(0.72, 0.58, 0.32), 0.0, 0.0, false)
		piece(Transform3D(Basis.IDENTITY, at + Vector3(side * 0.032, -0.08, 0.5)), Vector3(0.022, 0.07, 0.23), "toile", Color(0.82, 0.8, 0.74), 0.0, 0.0, false)
		piece(Transform3D(Basis.IDENTITY, at + Vector3(side * 0.03, -0.21, 0.64)), Vector3(0.02, 0.13, 0.05), "bois", Color(0.72, 0.58, 0.32), 0.0, 0.0, false)


# --- Place ---------------------------------------------------------------------

func stall(title: String, cloth: Color) -> StaticBody3D:
	begin(title)
	var plank := looks[PLANK][1] as Color
	var frame := looks[BEAM][1] as Color
	var tint := Color(0.5, 0.31, 0.27) if cloth == BRICK else Color(0.36, 0.42, 0.33)
	block(Vector3(0, 0.45, 0.35), Vector3(2.8, 0.9, 0.8), "Comptoir")
	for x: float in [-1.4, 1.4]:
		for z: float in [-0.8, 0.8]:
			piece(Transform3D(Basis.IDENTITY, Vector3(x, 1.15 - z * 0.15, z)), Vector3(0.11, 2.3 - z * 0.3, 0.11), "bois", frame, 0.018, 0.008)
	for k: int in 4:
		piece(Transform3D(Basis.IDENTITY, Vector3(0, 0.13 + k * 0.205, 0.72)), Vector3(2.7, 0.195, 0.05), "bois", plank * rng.randf_range(0.85, 1.08), 0.01, 0.006)
		piece(Transform3D(Basis.IDENTITY, Vector3(0, 0.89, 0.05 + k * 0.2)), Vector3(2.86, 0.05, 0.19), "bois", plank * rng.randf_range(0.95, 1.15), 0.01, 0.005)
	for side: float in [-1.0, 1.0]:
		for k: int in 4:
			piece(Transform3D(Basis.IDENTITY, Vector3(side * 1.34, 0.13 + k * 0.205, 0.35)), Vector3(0.05, 0.195, 0.76), "bois", plank * rng.randf_range(0.8, 1.05), 0.01, 0.006)
	var tool := _tool("toile")
	for k: int in 7: # la toile fait le ventre entre les perches, puis retombe en festons
		var stripe := tint if k % 2 == 0 else Color(0.74, 0.71, 0.63)
		var spot := func(n: int, m: int) -> Vector3:
			var x := -1.68 + k * 0.48 + n * 0.12
			if m > 5: # le feston
				return Vector3(x, 2.32 - 1.15 * 0.16 - (0.05 + 0.15 * sin(n * PI / 4.0)), 1.17)
			var z := -1.15 + m * 0.46
			return Vector3(x, 2.34 - z * 0.16 - 0.07 * cos(clampf(z, -0.8, 0.8) * PI / 1.6) * cos(x / 1.68 * PI * 0.5), z)
		for n: int in 4:
			for m: int in 6:
				var p: Array = [spot.call(n, m), spot.call(n, m + 1), spot.call(n + 1, m + 1), spot.call(n + 1, m)]
				var normal := Vector3(0, 1, 0.16).normalized() if m < 5 else Vector3.BACK
				var uv := p.map(func(c: Vector3) -> Vector2: return Vector2(c.x, c.z - c.y) / TILE["toile"])
				for side: float in [1.0, -1.0]: # les deux faces
					var out := normal * side
					var t := stripe * (1.0 if side > 0.0 else 0.75)
					_quad(tool, p.map(func(c: Vector3) -> Vector3: return c + out * 0.004), [out, out, out, out], uv, [t, t, t, t], [1, 1, 1, 1])
	var goods: Array[Color] = [Color(0.55, 0.27, 0.22), Color(0.66, 0.55, 0.32), Color(0.42, 0.48, 0.3), Color(0.72, 0.68, 0.58)]
	for k: int in 4:
		var at := Vector3(-1.0 + k * 0.66, 0.98, 0.35)
		for side: int in 4:
			var turn := Basis(Vector3.UP, side * PI * 0.5)
			piece(Transform3D(turn, at + turn * Vector3(0, 0, 0.25)), Vector3(0.52, 0.17, 0.03), "bois", plank * rng.randf_range(0.8, 1.0), 0.0, 0.004)
		for n: int in 13: # le tas : neuf dessous, quatre dessus
			var up := n > 8
			var place := at + (Vector3((n % 3 - 1) * 0.15, 0.02, (floori(n / 3.0) - 1) * 0.15) if not up else Vector3((n % 2 - 0.5) * 0.15, 0.12, (floori((n - 9) / 2.0) - 0.5) * 0.15))
			piece(Transform3D(Basis.from_euler(Vector3(rng.randf(), rng.randf() * TAU, rng.randf())), place), Vector3.ONE * 0.14, "enduit", goods[k] * rng.randf_range(0.9, 1.15), 0.045, 0.006, false)
	return finish()


## Mur de pierres sèches ou dallage : `size` découpé en pierres, un rang sur deux décalé.
func stones(place: Transform3D, size: Vector3, tint: Color, cell: float) -> void:
	var up := 2 if size.y < 0.4 else 1 # un dallage avance en z, un mur monte en y
	var along := 0 if up == 2 or size.x > size.z else 2
	var rows := maxi(roundi(size[up] / cell), 1)
	for row: int in rows:
		var s := -size[along] * 0.5
		while s < size[along] * 0.5 - 0.05:
			var wide := rng.randf_range(0.8, 1.7) * cell
			if s + wide > size[along] * 0.5 - cell * 0.5:
				wide = size[along] * 0.5 - s
			var one := size
			one[along] = wide - 0.015
			one[up] = size[up] / rows - 0.012
			var at := Vector3.ZERO
			at[along] = s + wide * 0.5
			at[up] = ((row + 0.5) / rows - 0.5) * size[up]
			piece(place * Transform3D(Basis.IDENTITY, at), one, "enduit", tint * rng.randf_range(0.82, 1.14), 0.035, 0.012)
			s += wide


## Mur ou plancher de planches, au lieu d'un seul bloc.
func planks(place: Transform3D, size: Vector3, tint: Color) -> void:
	var thin := size.min_axis_index()
	var long := size.max_axis_index()
	if thin == long:
		long = (thin + 1) % 3
	var across := 3 - thin - long
	if thin != 1: # un mur : planches debout
		long = 1
		across = 2 if thin == 0 else 0
	var count := maxi(roundi(size[across] / 0.24), 1)
	for k: int in count:
		var at := Vector3.ZERO
		at[across] = ((k + 0.5) / count - 0.5) * size[across]
		var one := size
		one[across] = size[across] / count - 0.012
		one[long] += rng.randf_range(-0.03, 0.03)
		piece(place * Transform3D(Basis.IDENTITY, at), one, "bois", tint * rng.randf_range(0.84, 1.12), 0.012, 0.005)


## Toit de chaume à deux pans, épais, ouvert aux deux bouts ; le faîte suit z. `size` : largeur, hauteur, longueur.
func gable(place: Transform3D, size: Vector3, tint: Color) -> void:
	var tool := _tool("chaume")
	var tile := TILE["chaume"]
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.9
	var half := size.x * 0.5
	var low := -size.y * 0.5
	var line: Array[Vector2] = [Vector2(0, size.y * 0.5 - 0.22), Vector2(half * 0.5, -0.4), Vector2(half - 0.12, low - 0.22), Vector2(half + 0.04, low - 0.18), Vector2(half + 0.1, low + 0.06),
		Vector2(half * 0.75, low * 0.5 + 0.1), Vector2(half * 0.5, 0.11), Vector2(half * 0.25, size.y * 0.25 + 0.14), Vector2(0.12, size.y * 0.5 + 0.14), Vector2(0, size.y * 0.5 + 0.19)]
	var light: Array[float] = [0.4, 0.45, 0.5, 0.65, 0.9, 1.0, 0.98, 1.0, 1.08, 1.1]
	var steps := maxi(roundi(size.z / 0.4), 2)
	for side: float in [-1.0, 1.0]:
		var spot := func(k: int, n: int) -> Vector3:
			var at := Vector3(line[k].x * side, line[k].y, (float(n) / steps - 0.5) * (size.z + 0.1))
			if k > 2 and k < 9:
				at += Vector3(side * 0.5, 1, 0) * noise.get_noise_3dv(at + Vector3(k, 0, 0)) * 0.07
			return at
		for k: int in line.size() - 1:
			var normal := Vector3((line[k + 1].y - line[k].y) * side, line[k].x - line[k + 1].x, 0).normalized()
			for n: int in steps:
				var p: Array = [spot.call(k, n), spot.call(k + 1, n), spot.call(k + 1, n + 1), spot.call(k, n + 1)]
				var tints: Array = []
				for q: int in 4:
					var damp := clampf(noise.get_noise_3dv(p[q] * 0.5 + Vector3(40, 0, 0)) * 1.6 + 0.1, 0.0, 0.5) if k > 3 else 0.0
					tints.append((tint * light[k + (1 if q in [1, 2] else 0)] * (1.0 + noise.get_noise_3dv(p[q] * 1.7) * 0.22)).lerp(Color(0.38, 0.42, 0.26), damp))
				var out := (place.basis * normal).normalized()
				_quad(tool, p.map(func(c: Vector3) -> Vector3: return place * c), [out, out, out, out], p.map(func(c: Vector3) -> Vector2: return Vector2(c.z, -c.y * 1.3) / tile), tints, [1, 1, 1, 1])
		for end: int in [0, steps]: # la tranche du chaume
			var out := (place.basis * Vector3(0, 0, -1 if end == 0 else 1)).normalized()
			for row: Array in [[0, 1, 6, 9], [1, 2, 5, 6], [2, 3, 4, 5], [6, 7, 8, 9]]:
				var p: Array = row.map(func(k: int) -> Vector3: return spot.call(k, end))
				var t := tint * 0.7
				_quad(tool, p.map(func(c: Vector3) -> Vector3: return place * c), [out, out, out, out], p.map(func(c: Vector3) -> Vector2: return Vector2(c.x, c.y) / tile), [t, t, t, t], [1, 1, 1, 1])


func well() -> StaticBody3D:
	begin("Puits")
	for row: int in 3:
		for k: int in 11:
			var turn := Basis(Vector3.UP, (k + 0.5 * (row % 2)) * TAU / 11.0)
			piece(Transform3D(turn, turn * Vector3(0, 0.12 + row * 0.27, 1.0)), Vector3(0.6 + rng.randf_range(-0.03, 0.02), 0.26, 0.34 + rng.randf_range(-0.02, 0.05)), "enduit", ROCK * rng.randf_range(0.78, 1.08), 0.045, 0.015)
	for k: int in 9:
		var turn := Basis(Vector3.UP, k * TAU / 9.0)
		piece(Transform3D(turn, turn * Vector3(0, 0.87, 1.0)), Vector3(0.78, 0.13, 0.44), "enduit", ROCK * rng.randf_range(0.95, 1.12), 0.035, 0.01)
	round_part(Vector3(0, 0.3, 0), 0.9, 0.6, DARK)
	var solid := CollisionShape3D.new()
	solid.name = "Margelle"
	var form := CylinderShape3D.new()
	form.radius = 1.17
	form.height = 1.4
	solid.shape = form
	solid.position.y = 0.7
	_body.add_child(solid)
	var frame := looks[BEAM][1] as Color
	for side: float in [-1.0, 1.0]:
		piece(Transform3D(Basis.IDENTITY, Vector3(side * 1.05, 1.4, 0)), Vector3(0.18, 2.8, 0.18), "bois", frame, 0.025, 0.01)
		piece(Transform3D(Basis.IDENTITY, Vector3(side * 1.05, 2.42, 0)), Vector3(0.13, 0.13, 1.15), "bois", frame, 0.02, 0.008)
		for end: float in [-1.0, 1.0]:
			piece(Transform3D(Basis(Vector3.RIGHT, end * 0.7), Vector3(side * 1.05, 2.12, end * 0.24)), Vector3(0.09, 0.66, 0.09), "bois", frame, 0.015, 0.006)
		piece(Transform3D(Basis(Vector3.RIGHT, side * 0.6), Vector3(0, 2.7, side * 0.48)), Vector3(2.6, 0.06, 1.25), "bois", frame * 0.9, 0.01)
		_tiles(Transform3D(Basis(Vector3.UP, 0.0 if side > 0.0 else PI) * Basis(Vector3.RIGHT, 0.6), Vector3(0, 2.76, side * 0.5)), 2.7, 2.7, 1.32, Color(0.42, 0.36, 0.28), 0.22)
	piece(Transform3D(Basis.IDENTITY, Vector3(0, 3.13, 0)), Vector3(2.74, 0.1, 0.16), "bois", frame, 0.02, 0.008)
	round_part(Vector3(0, 2.0, 0), 0.1, 2.3, PLANK, "", -1.0, 8, Basis(Vector3.BACK, PI * 0.5))
	for k: int in 7: # la corde enroulée
		round_part(Vector3(-0.12 + k * 0.045, 2.0, 0), 0.125, 0.045, HAY, "", -1.0, 8, Basis(Vector3.BACK, PI * 0.5 + 0.08))
	piece(Transform3D(Basis.IDENTITY, Vector3(1.24, 1.86, 0)), Vector3(0.04, 0.34, 0.04), "bois", Color(0.17, 0.16, 0.15), 0.0)
	piece(Transform3D(Basis.IDENTITY, Vector3(1.32, 1.7, 0)), Vector3(0.18, 0.045, 0.045), "bois", frame, 0.0)
	piece(Transform3D(Basis.IDENTITY, Vector3(0.1, 1.55, 0.1)), Vector3(0.025, 0.9, 0.025), "chaume", looks[HAY][1], 0.0)
	_barrel(Transform3D(Basis.IDENTITY, Vector3(0.1, 1.0, 0.1)), 0.15, 0.28)
	return finish()


## Douves bombées et cercles de fer.
func _barrel(place: Transform3D, radius: float, high: float) -> void:
	var tool := _tool("bois")
	var tile := TILE["bois"]
	for k: int in 14:
		var a := k * TAU / 14.0
		var b := (k + 1) * TAU / 14.0
		var tint := (looks[PLANK][1] as Color) * rng.randf_range(0.82, 1.12)
		var shift := rng.randf()
		for n: int in 6:
			var low := n / 6.0
			var up := (n + 1) / 6.0
			var wide := func(t: float) -> float: return radius * (0.82 + 0.18 * sin(PI * t))
			var p: Array = []
			var normals: Array = []
			var uv: Array = []
			for corner: Vector2 in [Vector2(a, low), Vector2(a, up), Vector2(b, up), Vector2(b, low)]:
				var out := Vector3(sin(corner.x), 0, cos(corner.x))
				p.append(place * (out * (wide.call(corner.y) as float) + Vector3.UP * (corner.y - 0.5) * high))
				normals.append((place.basis * (Vector3(sin((a + b) * 0.5), 0, cos((a + b) * 0.5)) + Vector3.DOWN * cos(PI * corner.y) * 0.4)).normalized())
				uv.append(Vector2((corner.x - a) * radius / tile + shift, corner.y * high / tile))
			_quad(tool, p, normals, uv, [tint, tint, tint, tint], p.map(func(c: Vector3) -> float: return _clean(c.y)))
	for end: float in [-0.44, 0.44]:
		round_part(place * Vector3(0, end * high, 0), radius * 0.83, 0.02, PLANK, "", -1.0, 14, place.basis)
	for t: float in [0.1, 0.3, 0.7, 0.9]:
		round_part(place * Vector3(0, (t - 0.5) * high, 0), radius * (0.835 + 0.18 * sin(PI * t)), high * 0.045, Color(0.2, 0.19, 0.18), "", -1.0, 14, place.basis)


func barrels(title: String) -> StaticBody3D:
	begin(title)
	for at: Vector3 in [Vector3(-0.4, 0.5, 0), Vector3(0.42, 0.5, 0.15)]:
		_barrel(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), at), 0.39, 1.0)
		var made := CollisionShape3D.new()
		made.name = "Tonneau"
		var form := CylinderShape3D.new()
		form.radius = 0.36
		form.height = 1.0
		made.shape = form
		made.position = at
		_body.add_child(made, true)
	var turn := Basis(Vector3.UP, 0.3)
	var at := Vector3(0.1, 0.35, -0.8)
	block(at, Vector3(0.7, 0.7, 0.7), "Caisse", turn)
	_crate(Transform3D(turn, at), 0.7)
	return finish()


func _crate(place: Transform3D, size: float) -> void:
	var plank := looks[PLANK][1] as Color
	piece(place, Vector3.ONE * (size - 0.08), "bois", plank * 0.4, 0.0)
	var h := size * 0.5
	for side: int in 4:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		for k: int in 4:
			piece(place * Transform3D(turn, turn * Vector3(0, (k - 1.5) * size * 0.24, h - 0.03)), Vector3(size - 0.04, size * 0.22, 0.035), "bois", plank * rng.randf_range(0.85, 1.12), 0.008, 0.004)
		piece(place * Transform3D(turn, turn * Vector3(h - 0.05, 0, h - 0.01)), Vector3(0.09, size, 0.045), "bois", plank * 0.8, 0.01, 0.003)
		piece(place * Transform3D(turn, turn * Vector3(-h + 0.06, 0, h - 0.01)), Vector3(0.09, size, 0.045), "bois", plank * 0.8, 0.01, 0.003)
	for k: int in 4:
		piece(place * Transform3D(Basis.IDENTITY, Vector3((k - 1.5) * size * 0.24, h - 0.02, 0)), Vector3(size * 0.225, 0.035, size - 0.02), "bois", plank * rng.randf_range(0.9, 1.12), 0.008, 0.004)


func cart(title: String) -> StaticBody3D:
	begin(title)
	var plank := looks[PLANK][1] as Color
	var frame := looks[BEAM][1] as Color
	block(Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 2.2), "Caisse")
	for k: int in 6:
		piece(Transform3D(Basis.IDENTITY, Vector3((k - 2.5) * 0.21, 0.78, 0)), Vector3(0.2, 0.05, 2.2), "bois", plank * rng.randf_range(0.85, 1.1), 0.01, 0.005)
	for side: float in [-1.0, 1.0]:
		piece(Transform3D(Basis.IDENTITY, Vector3(side * 0.45, 0.68, 0)), Vector3(0.1, 0.13, 2.2), "bois", frame, 0.015)
		piece(Transform3D(Basis.IDENTITY, Vector3(side * 0.4, 0.62, -1.7)), Vector3(0.09, 0.09, 1.6), "bois", frame, 0.02)
		for k: int in 5: # les ridelles
			piece(Transform3D(Basis(Vector3.BACK, -side * 0.14), Vector3(side * 0.68, 1.02, (k - 2) * 0.5)), Vector3(0.05, 0.5, 0.07), "bois", frame, 0.01, 0.005)
		for y: float in [0.98, 1.22]:
			piece(Transform3D(Basis.IDENTITY, Vector3(side * (0.55 + y * 0.13), y, 0)), Vector3(0.05, 0.1, 2.24), "bois", plank, 0.012, 0.006)
		_wheel(Vector3(side * 0.82, 0.55, 0.1), 0.55, frame)
	piece(Transform3D(Basis.IDENTITY, Vector3(0, 0.55, 0.1)), Vector3(1.6, 0.1, 0.1), "bois", frame, 0.02)
	for k: int in 7: # le foin, en grosses brassées
		piece(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2))), Vector3(rng.randf_range(-0.15, 0.15), 1.12 + (0.24 if k > 4 else 0.0), (k % 5 - 2) * 0.38 + (0.35 if k > 4 else 0.0))), Vector3(0.95, 0.5, 0.75), "chaume", looks[HAY][1], 0.2, 0.05, false)
	return finish()


func _wheel(at: Vector3, radius: float, tint: Color) -> void:
	for k: int in 12:
		var turn := Basis(Vector3.RIGHT, k * TAU / 12.0)
		piece(Transform3D(turn, at + turn * Vector3(0, radius - 0.045, 0)), Vector3(0.075, 0.085, radius * 0.53), "bois", tint, 0.01)
		piece(Transform3D(turn, at + turn * Vector3(0, radius - 0.002, 0)), Vector3(0.06, 0.012, radius * 0.545), "bois", Color(0.17, 0.16, 0.15), 0.0)
		if k % 2 == 0:
			piece(Transform3D(turn, at + turn * Vector3(0, radius * 0.5, 0)), Vector3(0.045, radius * 0.85, 0.06), "bois", tint * 1.15, 0.01)
	round_part(at, 0.1, 0.2, BEAM, "", -1.0, 10, Basis(Vector3.BACK, PI * 0.5))


## Un tronçon de passerelle de 2 m, étiré par map_world.gd. Les garde-corps s'enlèvent : ils ont leur maillage.
func bridge() -> StaticBody3D:
	begin("Passerelle")
	var plank := looks[PLANK][1] as Color
	var frame := looks[BEAM][1] as Color
	for k: int in 7:
		piece(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.02, 0.02)), Vector3(rng.randf_range(-0.03, 0.03), -0.05, (k - 3) * 2.0 / 7.0)), Vector3(2.2, 0.08, 0.265), "bois", plank * rng.randf_range(0.78, 1.12), 0.014, 0.008, false)
	for side: float in [-1.0, 1.0]:
		piece(Transform3D(Basis.IDENTITY, Vector3(side * 0.85, -0.2, 0)), Vector3(0.18, 0.22, 2.0), "bois", frame * 0.85, 0.0, 0.0, false)
	piece(Transform3D(Basis.IDENTITY, Vector3(0, -0.24, -0.9)), Vector3(2.1, 0.13, 0.14), "bois", frame * 0.8, 0.015, 0.0, false)
	commit("Planches")
	for side: float in [-1.0, 1.0]:
		piece(Transform3D(Basis.IDENTITY, Vector3(side * 1.05, 0.5, -0.9)), Vector3(0.13, 1.1, 0.13), "bois", frame, 0.02, 0.008, false)
		piece(Transform3D(Basis.IDENTITY, Vector3(side * 1.05, 0.98, 0)), Vector3(0.1, 0.09, 2.0), "bois", plank, 0.012, 0.0, false)
		piece(Transform3D(Basis.IDENTITY, Vector3(side * 1.05, 0.5, 0)), Vector3(0.05, 0.08, 2.0), "bois", plank * 0.9, 0.01, 0.0, false)
		for y: float in [0.95, 1.02]: # la corde qui tient la lisse
			piece(Transform3D(Basis(Vector3.BACK, side * 0.2), Vector3(side * 1.05, y, -0.9)), Vector3(0.16, 0.03, 0.16), "chaume", looks[HAY][1], 0.0, 0.0, false)
	commit("GardeCorps")
	block(Vector3(0, -0.16, 0), Vector3(2.2, 0.3, 2.0), "Tablier")
	block(Vector3(-1.05, 0.5, 0), Vector3(0.12, 1.1, 2.0), "Gauche")
	block(Vector3(1.05, 0.5, 0), Vector3(0.12, 1.1, 2.0), "Droite")
	return _body


# --- Église ----------------------------------------------------------------------

## Pan de toit, tuile par tuile. Repère : x en travers, z vers le bas de la pente, y dehors ; milieu du pan à l'origine.
func _tiles(place: Transform3D, low_wide: float, top_wide: float, long: float, tint: Color, cell: float = 0.3) -> void:
	var tool := _tool("enduit")
	var rows := maxi(roundi(long / cell), 1)
	var step := long / rows
	for row: int in rows:
		var top := -long * 0.5 + row * step
		var wide := lerpf(top_wide, low_wide, (row + 1.0) / rows)
		var above := lerpf(top_wide, low_wide, float(row) / rows)
		var count := maxi(roundi(wide / (cell * 0.8)), 1)
		var shift := 0.5 * (row % 2)
		for k: int in count + (row % 2):
			var a := clampf((k - shift) / count, 0.0, 1.0) - 0.5
			var b := clampf((k + 1.0 - shift) / count, 0.0, 1.0) - 0.5
			var lift := 0.045 + rng.randf() * 0.012
			var end := top + step * (1.06 + rng.randf() * 0.1)
			var bit := (b - a) * wide * 0.03
			var p: Array = [Vector3(a * above, 0.005, top - 0.01), Vector3(b * above, 0.005, top - 0.01), Vector3(b * wide - bit, lift, end), Vector3(a * wide + bit, lift, end)].map(func(c: Vector3) -> Vector3: return place * c)
			var foot: Array = [p[3], p[2], place * Vector3(b * wide - bit, lift - 0.045, end), place * Vector3(a * wide + bit, lift - 0.045, end)]
			var up := (place.basis * Vector3(0, 1, -0.1)).normalized()
			var out := (place.basis * Vector3(0, 0.2, 1)).normalized()
			var t := tint * rng.randf_range(0.78, 1.16)
			t = t.lerp(Color(0.33, 0.35, 0.25), maxf(rng.randf_range(-0.6, 0.4), 0.0))
			var uv := Vector2(rng.randf(), rng.randf())
			var w := (b - a) * wide / 2.8
			_quad(tool, p, [up, up, up, up], [uv, uv + Vector2(w, 0), uv + Vector2(w, step / 2.8), uv + Vector2(0, step / 2.8)], [t * 0.72, t * 0.72, t, t], [1, 1, 1, 1])
			_quad(tool, foot, [out, out, out, out], [uv, uv, uv, uv], [t * 0.75, t * 0.75, t * 0.5, t * 0.5], [1, 1, 1, 1])


## Pierres d'angle, une longue une courte.
func _quoins(at: Vector3, out: Vector2, from: float, high: float) -> void:
	var y := from
	var k := 0
	while y < high - 0.15:
		var tall := rng.randf_range(0.3, 0.38)
		var size := Vector3(0.62 if k % 2 else 0.38, tall - 0.015, 0.38 if k % 2 else 0.62)
		piece(Transform3D(Basis.IDENTITY, Vector3(at.x + out.x * (0.05 - size.x * 0.5), y + tall * 0.5, at.z + out.y * (0.05 - size.z * 0.5))), size, "enduit", ROCK * rng.randf_range(0.85, 1.1), 0.025, 0.008)
		y += tall
		k += 1


## Fenêtre en arc, cernée de pierres. `at` : milieu du bas, contre le mur.
func _lancet(turn: Basis, at: Vector3, wide: float, high: float, glass: Color, slats: bool = false) -> void:
	var r := wide * 0.5
	var here := func(offset: Vector3, size: Vector3, matter: String, tint: Color, bevel: float = 0.0, tilt: float = 0.0) -> void:
		piece(Transform3D(turn * Basis(Vector3.BACK, tilt), at + turn * offset), size, matter, tint, bevel, 0.0, false)
	var rows := roundi((high + r) / 0.22)
	for row: int in rows: # carreaux au plomb, ou abat-sons
		var y := (row + 0.5) / rows * (high + r)
		var half := r if y < high else sqrt(maxf(r * r - pow(y - high, 2.0), 0.01))
		if slats:
			piece(Transform3D(turn * Basis(Vector3.RIGHT, 0.6), at + turn * Vector3(0, y, 0.04)), Vector3(half * 2.0, 0.03, 0.2), "bois", looks[PLANK][1] * 0.75, 0.0, 0.0, false)
			continue
		for side: float in [-1.0, 1.0]:
			here.call(Vector3(side * half * 0.5, y, 0.02), Vector3(half - 0.02, (high + r) / rows - 0.02, 0.02), "vitre", glass.lerp([Color(0.5, 0.27, 0.22), Color(0.26, 0.38, 0.44), Color(0.55, 0.47, 0.26)][rng.randi() % 3], 0.6) * rng.randf_range(0.8, 1.2))
	here.call(Vector3(0, (high + r * 0.7) * 0.5, 0.005), Vector3(wide * 0.98, high + r * 0.7, 0.02), "bois", Color(0.1, 0.1, 0.1))
	var stones := roundi(high / 0.36)
	for side: float in [-1.0, 1.0]:
		for k: int in stones:
			here.call(Vector3(side * (r + 0.08), (k + 0.5) / stones * high, 0.05), Vector3(0.2 if k % 2 else 0.15, high / stones - 0.01, 0.14), "enduit", ROCK * rng.randf_range(0.9, 1.1), 0.02)
	for k: int in 7: # les claveaux
		var around := (k + 0.5) / 7.0 * PI - PI * 0.5
		here.call(Vector3(sin(around) * (r + 0.09), high + cos(around) * (r + 0.09), 0.05), Vector3((r + 0.09) * PI / 7.0 * 1.02, 0.18, 0.14), "enduit", ROCK * rng.randf_range(0.9, 1.1), 0.02, -around)
	here.call(Vector3(0, -0.06, 0.08), Vector3(wide + 0.42, 0.12, 0.22), "enduit", ROCK, 0.025)


func chapel(title: String) -> StaticBody3D:
	begin(title)
	var high := 4.2
	var frame := looks[BEAM][1] as Color
	var red := Color(0.46, 0.33, 0.28)
	var glass := Color(0.4, 0.42, 0.38)
	for side: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, side * PI * 0.5)
		box(Vector3(side * 3.0, high * 0.5 + 0.08, 0), Vector3(0.4, high + 0.16, 9.0), CREAM, "Mur")
		_plinth(turn, Vector2(-4.55, 4.55), 3.2)
		for k: float in [-2.6, 0.0, 2.6]:
			_lancet(turn, Vector3(side * 3.2, 1.75, k), 0.56, 1.25, glass)
			for y: int in 5: # dedans, le jour
				piece(Transform3D(Basis.IDENTITY, Vector3(side * 2.79, 1.9 + y * 0.3, k)), Vector3(0.02, 0.28, 0.5), "vitre", Color(0.72, 0.74, 0.66) * rng.randf_range(0.85, 1.1), 0.0, 0.0, false)
		for k: float in [-4.2, -1.3, 1.3, 4.2]:
			box(Vector3(side * 3.35, 1.5, k), Vector3(0.45, 3.0, 0.5), STONE, "Contrefort")
			piece(Transform3D(Basis(Vector3.BACK, -side * 0.6), Vector3(side * 3.36, 3.08, k)), Vector3(0.62, 0.12, 0.62), "enduit", ROCK * 1.05, 0.03, 0.01, false)
			piece(Transform3D(Basis.IDENTITY, Vector3(side * 3.4, 0.35, k)), Vector3(0.52, 0.7, 0.62), "enduit", ROCK * 0.9, 0.05, 0.015)
	for end: float in [-1.0, 1.0]:
		var turn := Basis(Vector3.UP, 0.0 if end > 0.0 else PI)
		for side: float in [-1.0, 1.0]:
			box(Vector3(side * 1.95, high * 0.5, end * 4.4), Vector3(2.3, high, 0.4), CREAM, "Facade")
			_quoins(Vector3(side * 3.2, 0, end * 4.6), Vector2(side, end), 0.45, 3.85)
			_plinth(turn, Vector2(-3.15, -0.95) if side < 0.0 else Vector2(0.95, 3.15), 4.6)
			for k: int in 6: # les piédroits, puis un battant ouvert
				piece(Transform3D(turn, turn * Vector3(side * 0.95, 0.24 + k * 0.47, 4.56)), Vector3(0.42 if k % 2 else 0.3, 0.46, 0.5), "enduit", ROCK * rng.randf_range(0.9, 1.1), 0.03, 0.01)
			for k: int in 4:
				piece(Transform3D(turn, turn * Vector3(side * (1.3 + k * 0.185), 1.38, 4.86)), Vector3(0.175, 2.6, 0.05), "bois", Color(0.36, 0.27, 0.22) * rng.randf_range(0.9, 1.12), 0.01, 0.004)
			for y: float in [0.6, 1.4, 2.2]:
				piece(Transform3D(turn, turn * Vector3(side * 1.57, y, 4.9)), Vector3(0.74, 0.055, 0.025), "bois", Color(0.15, 0.145, 0.14), 0.0)
		box(Vector3(0, 3.5, end * 4.4), Vector3(1.6, 1.4, 0.4), CREAM, "Linteau")
		for k: int in 9: # arc surbaissé au-dessus de la porte
			var around := (k - 4) * 0.155
			piece(Transform3D(turn * Basis(Vector3.BACK, -around), turn * Vector3(sin(around) * 1.75, 1.33 + cos(around) * 1.75, 4.6)), Vector3(0.27, 0.42, 0.34), "enduit", ROCK * rng.randf_range(0.88, 1.12), 0.025, 0.008, false)
		piece(Transform3D(turn, turn * Vector3(0, 0.02, 4.85)), Vector3(1.9, 0.1, 0.7), "enduit", ROCK * 0.95, 0.03, 0.01)
		_rose(turn, turn * Vector3(0, 5.35, 4.6), 0.55, glass)
	box(Vector3(0, 0.012, 0), Vector3(6.0, 0.024, 9.0), STONE)
	for side: float in [-1.0, 1.0]:
		for k: float in [-2.2, -0.6, 1.0]:
			block(Vector3(side * 1.7, 0.25, k), Vector3(1.7, 0.5, 0.45), "Banc")
			piece(Transform3D(Basis.IDENTITY, Vector3(side * 1.7, 0.46, k)), Vector3(1.7, 0.08, 0.45), "bois", looks[PLANK][1], 0.015, 0.0, false)
			for foot: float in [-0.65, 0.65]:
				piece(Transform3D(Basis.IDENTITY, Vector3(side * 1.7 + foot, 0.21, k)), Vector3(0.09, 0.42, 0.38), "bois", looks[PLANK][1] * 0.8, 0.012, 0.0, false)
	var x := 3.7
	var z := 4.9
	var top := high + 3.4
	var inside := Vector3(0, high + 0.5, 0)
	for side: float in [-1.0, 1.0]:
		var slope := Basis(Vector3.BACK, -side * PI * 0.25)
		var middle := Vector3(side * x * 0.5, (high - 0.3 + top) * 0.5, 0)
		piece(Transform3D(slope, middle), Vector3(x * 1.4142 + 0.12, 0.14, z * 2.0 - 0.1), "bois", looks[PLANK][1] * 0.7, 0.0, 0.0, false)
		_tiles(Transform3D(Basis(Vector3.UP, side * PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.25), middle + Vector3(side, 1, 0) * 0.05), z * 2.0, z * 2.0, x * 1.4142 + 0.12, red)
		for end: float in [-1.0, 1.0]: # planches de rive
			piece(Transform3D(slope, middle + Vector3(0, 0, end * (z - 0.02))), Vector3(x * 1.4142 + 0.2, 0.26, 0.07), "bois", frame, 0.012, 0.0, false)
	for k: int in 28: # tuiles faîtières
		piece(Transform3D(Basis(Vector3.BACK, PI * 0.25), Vector3(0, top + 0.05, (k - 13.5) * 0.352)), Vector3(0.22, 0.22, 0.37), "enduit", red * rng.randf_range(0.8, 1.1), 0.05, 0.008, false)
	for end: float in [-4.59, 4.59]:
		face([Vector3(-3.1, high, end), Vector3(3.1, high, end), Vector3(3.1, high + 0.25, end), Vector3(0, top - 0.05, end), Vector3(-3.1, high + 0.25, end)], inside, CREAM)
	convex(PackedVector3Array([Vector3(-x, high - 0.3, -z), Vector3(x, high - 0.3, -z), Vector3(x, high - 0.3, z), Vector3(-x, high - 0.3, z), Vector3(0, top, -z), Vector3(0, top, z)]), "Comble")
	_tower(Vector3(-4.6, 0, -2.6), red, frame)
	return finish()


func _rose(turn: Basis, at: Vector3, radius: float, glass: Color) -> void:
	for k: int in 12:
		var spin := turn * Basis(Vector3.BACK, k * TAU / 12.0)
		piece(Transform3D(spin, at + spin * Vector3(0, radius + 0.08, 0.05)), Vector3((radius + 0.08) * TAU / 12.0, 0.19, 0.15), "enduit", ROCK * rng.randf_range(0.88, 1.12), 0.02, 0.0, false)
		piece(Transform3D(spin, at + spin * Vector3(0, radius * 0.68, 0.03)), Vector3(radius * 0.36, radius * 0.6, 0.02), "vitre", glass.lerp([Color(0.5, 0.27, 0.22), Color(0.26, 0.38, 0.44), Color(0.55, 0.47, 0.26)][k % 3], 0.65) * 1.1, 0.0, 0.0, false)
		piece(Transform3D(spin, at + spin * Vector3(0, radius * 0.5, 0.015)), Vector3(radius * 0.52, radius * 1.0, 0.02), "bois", Color(0.1, 0.1, 0.1), 0.0, 0.0, false)
	piece(Transform3D(turn, at + turn * Vector3(0, 0, 0.05)), Vector3(radius * 0.5, radius * 0.5, 0.03), "vitre", Color(0.6, 0.5, 0.28), 0.0, 0.0, false)


func _tower(t: Vector3, red: Color, frame: Color) -> void:
	box(t + Vector3(0, 4.5, 0), Vector3(2.8, 9.0, 2.8), CREAM, "Clocher")
	block(t + Vector3(0, 0.4, 0), Vector3(3.0, 0.8, 3.0), "Socle")
	for k: int in 4:
		var turn := Basis(Vector3.UP, k * PI * 0.5)
		for row: int in 2:
			for n: int in 5:
				piece(Transform3D(turn, t + turn * Vector3((n - 2) * 0.6, 0.2 + row * 0.4, 1.42)), Vector3(0.59, 0.39, 0.24), "enduit", ROCK * rng.randf_range(0.8, 1.05), 0.045, 0.015)
		_quoins(t + turn * Vector3(1.4, 0, 1.4), Vector2((turn * Vector3(1, 0, 1)).x, (turn * Vector3(1, 0, 1)).z).round(), 0.82, 8.7)
		_lancet(turn, t + turn * Vector3(0, 7.05, 1.4), 0.9, 1.0, DARK, true)
		_lancet(turn, t + turn * Vector3(0, 3.6, 1.4), 0.34, 0.8, Color(0.4, 0.42, 0.38))
		for y: float in [6.4, 8.95]:
			piece(Transform3D(turn, t + turn * Vector3(0, y, 1.45)), Vector3(3.1, 0.24, 0.24), "enduit", ROCK, 0.035, 0.008, false)
		for n: int in 6:
			piece(Transform3D(turn, t + turn * Vector3((n - 2.5) * 0.5, 8.75, 1.46)), Vector3(0.16, 0.2, 0.2), "enduit", ROCK * 0.95, 0.03, 0.0, false)
		# la flèche : même pyramide qu'avant, en tuiles
		var half := 1.72
		var rise := 4.35
		var long := Vector2(half, rise).length()
		var slope := Basis(Vector3.RIGHT, atan2(rise, half))
		_tiles(Transform3D(turn * slope, t + turn * Vector3(0, 9.03 + rise * 0.5, half * 0.5)), half * 2.0, 0.05, long, red, 0.28)
		piece(Transform3D(turn, t + turn * Vector3(0, 9.02, half - 0.06)), Vector3(half * 2.0 - 0.04, 0.12, 0.12), "bois", frame, 0.012, 0.0, false)
	piece(Transform3D(Basis.IDENTITY, t + Vector3(0, 9.0, 0)), Vector3(3.35, 0.04, 3.35), "bois", frame, 0.0, 0.0, false)
	piece(Transform3D(Basis.IDENTITY, t + Vector3(0, 13.35, 0)), Vector3(0.2, 0.2, 0.2), "enduit", ROCK, 0.05, 0.0, false)
	piece(Transform3D(Basis.IDENTITY, t + Vector3(0, 13.8, 0)), Vector3(0.08, 1.2, 0.08), "bois", Color(0.17, 0.16, 0.15), 0.01, 0.0, false)
	piece(Transform3D(Basis.IDENTITY, t + Vector3(0, 14.0, 0)), Vector3(0.62, 0.08, 0.08), "bois", Color(0.17, 0.16, 0.15), 0.01, 0.0, false)
