extends RefCounted
## Fabrique maisons, chapelle, puits, étals, clôtures. Mêmes couleurs unies que la cour de test.
## Tout ce qui a une matière est réuni en un seul mesh par objet.

const PLASTER := Color(0.710, 0.580, 0.408)
const CREAM := Color(0.827, 0.745, 0.592)
const BEAM := Color(0.369, 0.275, 0.188)
const PLANK := Color(0.478, 0.329, 0.204)
const STONE := Color(0.604, 0.561, 0.502)
const DARK_STONE := Color(0.47, 0.44, 0.4)
const THATCH := Color(0.741, 0.616, 0.447)
const OLD_THATCH := Color(0.627, 0.53, 0.37)
const BRICK := Color(0.541, 0.294, 0.220)
const HAY := Color(0.827, 0.698, 0.341)
const DARK := Color(0.16, 0.13, 0.1)

const WALL: float = 2.7 ## hauteur des murs, comme les cabanes d'origine
const SKIRT: float = 0.85 ## rebord plat du toit : on s'y accroche et on s'y hisse
const EAVE: float = 0.4 ## débord du toit
const DOOR: float = 1.5

var materials: Dictionary = {} ## couleur ou "paille" + couleur -> matériau partagé
var _body: StaticBody3D
var _tools: Dictionary = {}


func begin(title: String) -> void:
	_body = StaticBody3D.new()
	_body.name = title
	_tools = {}


func finish() -> StaticBody3D:
	var mesh := ArrayMesh.new()
	for key: String in _tools:
		var tool: SurfaceTool = _tools[key]
		tool.set_material(materials[key])
		tool.commit(mesh)
	if mesh.get_surface_count() > 0:
		var seen := MeshInstance3D.new()
		seen.name = "Mesh"
		seen.mesh = mesh
		_body.add_child(seen)
		_body.move_child(seen, 0)
	return _body


func paint(color: Color, straw: bool = false) -> SurfaceTool:
	var key := ("paille_" if straw else "uni_") + color.to_html(false)
	if not materials.has(key):
		var made := StandardMaterial3D.new()
		made.albedo_color = color
		made.albedo_texture = load("res://decor/textures/%s.png" % ("paille" if straw else "grain"))
		made.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		made.uv1_triplanar = true
		made.uv1_scale = Vector3.ONE * (0.5 if straw else 0.4)
		made.roughness = 0.9
		materials[key] = made
	if not _tools.has(key):
		_tools[key] = SurfaceTool.new()
		_tools[key].begin(Mesh.PRIMITIVE_TRIANGLES)
	return _tools[key]


func box(at: Vector3, size: Vector3, color: Color, solid: String = "", turn: Basis = Basis.IDENTITY, straw: bool = false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_flat(paint(color, straw), mesh, Transform3D(turn, at))
	if solid != "":
		block(at, size, solid, turn)


func block(at: Vector3, size: Vector3, title: String, turn: Basis = Basis.IDENTITY) -> void:
	var made := CollisionShape3D.new()
	made.name = title
	made.shape = BoxShape3D.new()
	(made.shape as BoxShape3D).size = size
	made.transform = Transform3D(turn, at)
	_body.add_child(made, true)


func round_part(at: Vector3, radius: float, high: float, color: Color, solid: String = "", top: float = -1.0, sides: int = 9, turn: Basis = Basis.IDENTITY, straw: bool = false) -> void:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0.0 else top
	mesh.height = high
	mesh.radial_segments = sides
	mesh.rings = 1
	_flat(paint(color, straw), mesh, Transform3D(turn, at))
	if solid != "":
		var made := CollisionShape3D.new()
		made.name = solid
		made.shape = CylinderShape3D.new()
		(made.shape as CylinderShape3D).radius = radius
		(made.shape as CylinderShape3D).height = high
		made.transform = Transform3D(turn, at)
		_body.add_child(made, true)


## Ajoute un mesh avec des facettes nettes.
func _flat(tool: SurfaceTool, mesh: Mesh, place: Transform3D) -> void:
	var faces := mesh.get_faces()
	for k: int in range(0, faces.size(), 3):
		_triangle(tool, place * faces[k], place * faces[k + 1], place * faces[k + 2])


func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length() < 0.00001:
		return
	tool.set_normal(normal.normalized())
	for at: Vector3 in [a, b, c]:
		tool.set_uv(Vector2(at.x + at.z, at.y))
		tool.add_vertex(at)


## Face plane tournée vers l'extérieur du volume dont `inside` est un point.
func face(points: Array, inside: Vector3, color: Color, straw: bool = false) -> void:
	var tool := paint(color, straw)
	var flip: bool = (points[2] - points[0]).cross(points[1] - points[0]).dot(points[0] - inside) < 0.0
	for k: int in range(1, points.size() - 1):
		if flip:
			_triangle(tool, points[0], points[k + 1], points[k])
		else:
			_triangle(tool, points[0], points[k], points[k + 1])


func convex(points: PackedVector3Array, title: String) -> void:
	var made := CollisionShape3D.new()
	made.name = title
	made.shape = ConvexPolygonShape3D.new()
	(made.shape as ConvexPolygonShape3D).points = points
	_body.add_child(made, true)


# --- Maisons -------------------------------------------------------------

## Deux portes en face, comme les cabanes de test : on peut toujours traverser.
func house(title: String, wide: float, deep: float, wall: Color, roof: Color, door_a: float, door_b: float, chimney: bool) -> StaticBody3D:
	begin(title)
	var x := wide * 0.5
	var z := deep * 0.5
	_pierced(z, -1.0, wide, door_a, wall, "A")
	_pierced(z, 1.0, wide, door_b, wall, "B")
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * x, WALL * 0.5, 0), Vector3(0.2, WALL, deep - 0.2), wall, "CoteE" if side > 0 else "CoteO")
		var out := side * (x + 0.11)
		box(Vector3(out, 0.2, 0), Vector3(0.08, 0.4, deep + 0.2), DARK_STONE)
		box(Vector3(out, 1.45, 0), Vector3(0.07, 0.15, deep), BEAM)
		box(Vector3(out, WALL - 0.12, 0), Vector3(0.07, 0.2, deep), BEAM)
		for part: float in [-1.0, 1.0]:
			box(Vector3(out, 0.9, part * z * 0.52), Vector3(0.06, 0.13, 1.45), BEAM, "", Basis(Vector3.RIGHT, part * 0.7))
			box(Vector3(out, 1.45, part * z * 0.34), Vector3(0.07, 2.4, 0.15), BEAM)
		window(Vector3(out, 1.95, 0), Basis(Vector3.UP, PI * 0.5))
		for end: float in [-1.0, 1.0]:
			box(Vector3(side * (x + 0.02), WALL * 0.5, end * (z + 0.02)), Vector3(0.26, WALL, 0.26), BEAM)
	box(Vector3(0, 0.012, 0), Vector3(wide, 0.024, deep), PLANK.darkened(0.1))
	_hip_roof(wide, deep, roof)
	if chimney:
		box(Vector3(wide * 0.2, WALL + 2.0, 0), Vector3(0.6, 1.7, 0.6), STONE, "Cheminee")
		box(Vector3(wide * 0.2, WALL + 2.9, 0), Vector3(0.74, 0.14, 0.74), DARK_STONE)
	# Mobilier, contre les murs pour laisser le passage.
	box(Vector3(x - 0.6, 0.4, 0), Vector3(0.8, 0.8, 0.9), PLANK, "Caisse")
	box(Vector3(-x + 0.6, 0.22, 0), Vector3(0.9, 0.44, 1.7), BEAM, "Lit")
	box(Vector3(-x + 0.6, 0.48, 0), Vector3(0.84, 0.1, 1.6), CREAM)
	return finish()


## Façade percée d'une porte à `door` m du milieu.
func _pierced(z: float, side: float, wide: float, door: float, wall: Color, name_end: String) -> void:
	var x := wide * 0.5
	var left := door - DOOR * 0.5 + x
	var right := x - door - DOOR * 0.5
	var out := side * (z + 0.11)
	box(Vector3(-x + left * 0.5, WALL * 0.5, side * z), Vector3(left, WALL, 0.2), wall, "Gauche" + name_end)
	box(Vector3(x - right * 0.5, WALL * 0.5, side * z), Vector3(right, WALL, 0.2), wall, "Droite" + name_end)
	box(Vector3(door, 2.425, side * z), Vector3(DOOR, 0.55, 0.2), wall, "Linteau" + name_end)
	box(Vector3(-x + left * 0.5, 0.2, out), Vector3(left, 0.4, 0.08), DARK_STONE)
	box(Vector3(x - right * 0.5, 0.2, out), Vector3(right, 0.4, 0.08), DARK_STONE)
	box(Vector3(0, WALL - 0.12, out), Vector3(wide, 0.2, 0.07), BEAM)
	for edge: float in [-1.0, 1.0]:
		box(Vector3(door + edge * (DOOR * 0.5 + 0.07), 1.1, out), Vector3(0.16, 2.3, 0.1), BEAM)
	box(Vector3(door, 2.22, out), Vector3(DOOR + 0.4, 0.17, 0.12), BEAM)
	for part: Array in [[-x, left, -1.0], [x - right, right, 1.0]]:
		var width: float = part[1]
		var middle: float = part[0] + width * 0.5
		if width > 1.9:
			box(Vector3(middle, 1.45, out), Vector3(width, 0.15, 0.07), BEAM)
			window(Vector3(middle, 1.95, out), Basis.IDENTITY)
			for post: float in [-1.0, 1.0]:
				box(Vector3(middle + post * 0.62, 1.45, out), Vector3(0.14, 2.4, 0.07), BEAM)
			box(Vector3(middle, 0.9, out), Vector3(1.3, 0.12, 0.06), BEAM, "", Basis(Vector3.BACK, 0.62 * part[2]))


func window(at: Vector3, turn: Basis) -> void:
	box(at, Vector3(0.62, 0.62, 0.09), DARK, "", turn)
	box(at, Vector3(0.07, 0.62, 0.12), BEAM, "", turn)
	box(at, Vector3(0.62, 0.07, 0.12), BEAM, "", turn)
	for side: float in [-1.0, 1.0]:
		box(at + turn.x * side * 0.47, Vector3(0.28, 0.68, 0.13), BRICK, "", turn)


## Chaume à quatre pans posé sur une dalle : ToitShape reste une boîte plate, que les bots savent lire.
func _hip_roof(wide: float, deep: float, color: Color) -> void:
	var x := wide * 0.5 + EAVE
	var z := deep * 0.5 + EAVE
	block(Vector3(0, WALL + 0.1, 0), Vector3(x * 2.0, 0.2, z * 2.0), "ToitShape")
	var base := WALL + 0.2
	var ix := x - SKIRT
	var iz := z - SKIRT
	var high := iz * 0.88
	var ridge := ix - iz * 0.8
	var a: Array[Vector3] = [Vector3(-ix, base, -iz), Vector3(ix, base, -iz), Vector3(ix, base, iz), Vector3(-ix, base, iz)]
	var left := Vector3(-ridge, base + high, 0)
	var right := Vector3(ridge, base + high, 0)
	var inside := Vector3(0, base + 0.1, 0)
	face([a[0], a[1], right, left], inside, color, true)
	face([a[3], a[2], right, left], inside, color, true)
	face([a[1], a[2], right], inside, color, true)
	face([a[0], a[3], left], inside, color, true)
	convex(PackedVector3Array([a[0], a[1], a[2], a[3], left, right]), "PentesShape")
	# Ce qui se voit : le chaume s'évase et retombe au bord, à quelques centimètres de la dalle.
	var rim: Array[Vector3] = []
	var low: Array[Vector3] = []
	for corner: Vector3 in a:
		var way := Vector3(signf(corner.x), 0, signf(corner.z))
		rim.append(Vector3(way.x * x, base - 0.05, way.z * z))
		low.append(Vector3(way.x * (x - 0.06), WALL - 0.12, way.z * (z - 0.06)))
	for k: int in 4:
		var n := (k + 1) % 4
		face([rim[k], rim[n], a[n] + Vector3.UP * 0.06, a[k] + Vector3.UP * 0.06], Vector3(0, WALL - 3.0, 0), color.darkened(0.04), true)
		face([rim[k], rim[n], low[n], low[k]], Vector3(0, WALL, 0), color.darkened(0.2), true)
	face(low, Vector3(0, WALL + 1.0, 0), BEAM.lightened(0.1))
	box(Vector3(0, base + high - 0.02, 0), Vector3(ridge * 2.0 + 0.3, 0.16, 0.34), color.darkened(0.25), "", Basis.IDENTITY, true)
	(_body.get_node("ToitShape") as Node).set_meta("faite", high)


## Nef de pierre et clocher : le repère du village, visible de partout. On n'y grimpe pas.
func chapel(title: String) -> StaticBody3D:
	begin(title)
	var wide := 6.0
	var deep := 9.0
	var high := 4.2
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * 3.0, high * 0.5 + 0.08, 0), Vector3(0.4, high + 0.16, deep), CREAM, "Mur")
		for k: float in [-2.6, 0.0, 2.6]:
			box(Vector3(side * 3.22, 2.5, k), Vector3(0.08, 1.5, 0.5), DARK)
			box(Vector3(side * 3.24, 3.3, k), Vector3(0.1, 0.16, 0.74), STONE)
		for k: float in [-4.2, -1.3, 1.3, 4.2]:
			box(Vector3(side * 3.35, 1.5, k), Vector3(0.45, 3.0, 0.5), STONE, "Contrefort")
		for end: float in [-1.0, 1.0]:
			box(Vector3(side * 1.95, high * 0.5, end * 4.4), Vector3(2.3, high, 0.4), CREAM, "Facade")
	for end: float in [-1.0, 1.0]:
		box(Vector3(0, 3.5, end * 4.4), Vector3(1.6, 1.4, 0.4), CREAM, "Linteau")
		box(Vector3(0, 2.86, end * 4.62), Vector3(2.0, 0.2, 0.12), STONE)
		box(Vector3(0, 5.2, end * 4.62), Vector3(0.6, 0.6, 0.06), DARK, "", Basis(Vector3.BACK, PI * 0.25))
	box(Vector3(0, 0.012, 0), Vector3(wide, 0.024, deep), STONE)
	for side: float in [-1.0, 1.0]:
		for k: float in [-2.2, -0.6, 1.0]:
			box(Vector3(side * 1.7, 0.25, k), Vector3(1.7, 0.5, 0.45), PLANK, "Banc")
	var x := 3.7
	var z := 4.9
	var top := high + 3.4
	var inside := Vector3(0, high + 0.5, 0)
	var a: Array[Vector3] = [Vector3(-x, high - 0.3, -z), Vector3(x, high - 0.3, -z), Vector3(x, high - 0.3, z), Vector3(-x, high - 0.3, z)]
	var north := Vector3(0, top, -z)
	var south := Vector3(0, top, z)
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * x * 0.5, (high - 0.3 + top) * 0.5, 0), Vector3(x * 1.4142 + 0.2, 0.22, z * 2.0), BRICK, "", Basis(Vector3.BACK, -side * PI * 0.25))
	face([Vector3(-3.1, high, -4.59), Vector3(3.1, high, -4.59), Vector3(3.1, high + 0.25, -4.59), Vector3(0, top - 0.05, -4.59), Vector3(-3.1, high + 0.25, -4.59)], inside, CREAM)
	face([Vector3(-3.1, high, 4.59), Vector3(3.1, high, 4.59), Vector3(3.1, high + 0.25, 4.59), Vector3(0, top - 0.05, 4.59), Vector3(-3.1, high + 0.25, 4.59)], inside, CREAM)
	convex(PackedVector3Array([a[0], a[1], a[2], a[3], north, south]), "Comble")
	# Clocher
	var t := Vector3(-4.6, 0, -2.6)
	box(t + Vector3(0, 4.5, 0), Vector3(2.8, 9.0, 2.8), CREAM, "Clocher")
	box(t + Vector3(0, 0.4, 0), Vector3(3.0, 0.8, 3.0), STONE, "Socle")
	box(t + Vector3(0, 6.4, 0), Vector3(3.0, 0.25, 3.0), STONE)
	for k: int in 4:
		var turn := Basis(Vector3.UP, k * PI * 0.5)
		box(t + turn * Vector3(0, 7.8, 1.41), Vector3(0.9, 1.5, 0.08), DARK, "", turn)
	round_part(t + Vector3(0, 11.2, 0), 2.35, 4.4, BRICK, "", 0.02, 4, Basis(Vector3.UP, PI * 0.25))
	box(t + Vector3(0, 13.8, 0), Vector3(0.1, 1.2, 0.1), BEAM)
	box(t + Vector3(0, 13.95, 0), Vector3(0.6, 0.1, 0.1), BEAM)
	return finish()


# --- Objets de la place ---------------------------------------------------

func well() -> StaticBody3D:
	begin("Puits")
	for k: int in 10:
		var turn := Basis(Vector3.UP, k * TAU / 10.0)
		box(turn * Vector3(0, 0.45, 1.0), Vector3(0.68, 0.9, 0.35), STONE if k % 2 == 0 else DARK_STONE, "", turn)
	round_part(Vector3(0, 0.35, 0), 0.9, 0.7, DARK)
	var solid := CollisionShape3D.new()
	solid.name = "Margelle"
	solid.shape = CylinderShape3D.new()
	(solid.shape as CylinderShape3D).radius = 1.17
	(solid.shape as CylinderShape3D).height = 1.4
	solid.position.y = 0.7
	_body.add_child(solid)
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * 1.05, 1.4, 0), Vector3(0.16, 2.8, 0.16), BEAM)
		box(Vector3(0, 2.75, side * 0.5), Vector3(2.7, 0.1, 1.3), THATCH, "", Basis(Vector3.RIGHT, side * 0.6), true)
	round_part(Vector3(0, 2.0, 0), 0.1, 2.1, PLANK, "", -1.0, 6, Basis(Vector3.BACK, PI * 0.5))
	box(Vector3(0.1, 1.5, 0), Vector3(0.03, 1.0, 0.03), HAY)
	return finish()


func stall(title: String, cloth: Color) -> StaticBody3D:
	begin(title)
	for x: float in [-1.4, 1.4]:
		for z: float in [-0.8, 0.8]:
			box(Vector3(x, 1.15 - z * 0.15, z), Vector3(0.1, 2.3 - z * 0.3, 0.1), BEAM)
	box(Vector3(0, 0.45, 0.35), Vector3(2.8, 0.9, 0.8), PLANK, "Comptoir")
	for k: int in 7:
		box(Vector3(-1.44 + k * 0.48, 2.32, 0), Vector3(0.48, 0.06, 2.3), cloth if k % 2 == 0 else CREAM, "", Basis(Vector3.RIGHT, 0.16))
	for k: int in 4:
		box(Vector3(-1.0 + k * 0.66, 0.98, 0.35), Vector3(0.5, 0.16, 0.5), BEAM)
		for n: int in 4:
			round_part(Vector3(-1.12 + k * 0.66 + (n % 2) * 0.24, 1.1, 0.23 + (n / 2) * 0.24), 0.1, 0.16, [BRICK, HAY, Color(0.4, 0.5, 0.25), CREAM][k], "", 0.05, 5)
	return finish()


func hay(title: String) -> StaticBody3D:
	begin(title)
	round_part(Vector3(0, 0.75, 0), 0.85, 1.7, HAY, "Botte", -1.0, 12, Basis(Vector3.RIGHT, PI * 0.5), true)
	return finish()


func barrels(title: String) -> StaticBody3D:
	begin(title)
	for at: Vector3 in [Vector3(-0.4, 0.5, 0), Vector3(0.42, 0.5, 0.15)]:
		round_part(at, 0.36, 1.0, PLANK, "Tonneau", -1.0, 10)
		for y: float in [-0.3, 0.3]:
			round_part(at + Vector3.UP * y, 0.38, 0.07, DARK_STONE, "", -1.0, 10)
	box(Vector3(0.1, 0.35, -0.8), Vector3(0.7, 0.7, 0.7), PLANK.lightened(0.12), "Caisse", Basis(Vector3.UP, 0.3))
	return finish()


func woodpile(title: String) -> StaticBody3D:
	begin(title)
	for row: int in 4:
		for k: int in 6 - row:
			round_part(Vector3(-0.75 + k * 0.3 + row * 0.15, 0.15 + row * 0.26, 0), 0.15, 1.3, BEAM if (k + row) % 3 else PLANK, "", -1.0, 6, Basis(Vector3.RIGHT, PI * 0.5))
	block(Vector3(0, 0.5, 0), Vector3(1.8, 1.0, 1.3), "Tas")
	return finish()


func cart(title: String) -> StaticBody3D:
	begin(title)
	box(Vector3(0, 0.75, 0), Vector3(1.3, 0.12, 2.2), PLANK)
	block(Vector3(0, 0.6, 0), Vector3(1.6, 1.2, 2.2), "Caisse")
	for side: float in [-1.0, 1.0]:
		box(Vector3(side * 0.65, 1.0, 0), Vector3(0.08, 0.42, 2.2), BEAM)
		round_part(Vector3(side * 0.8, 0.55, 0.1), 0.55, 0.1, BEAM, "", -1.0, 12, Basis(Vector3.BACK, PI * 0.5))
		round_part(Vector3(side * 0.86, 0.55, 0.1), 0.14, 0.12, STONE, "", -1.0, 8, Basis(Vector3.BACK, PI * 0.5))
		box(Vector3(side * 0.4, 0.5, -1.8), Vector3(0.08, 0.08, 1.7), BEAM, "", Basis(Vector3.RIGHT, 0.32))
	round_part(Vector3(0, 1.15, 0.1), 0.62, 1.9, HAY, "", -1.0, 9, Basis(Vector3.RIGHT, PI * 0.5), true)
	return finish()


## Barrières de même taille que celles de la cour : elles se franchissent en courant.
func fences(runs: Array) -> StaticBody3D:
	begin("Clotures")
	for k: int in runs.size():
		var a: Vector3 = runs[k][0]
		var b: Vector3 = runs[k][1]
		var long := a.distance_to(b)
		var turn := Basis(Vector3.UP, -atan2(b.z - a.z, b.x - a.x))
		var middle := (a + b) * 0.5
		block(middle + Vector3.UP * 0.5, Vector3(long, 1.0, 0.12), "C%d" % k, turn)
		for y: float in [0.45, 0.85]:
			box(middle + Vector3.UP * y, Vector3(long, 0.1, 0.06), PLANK, "", turn)
		var posts := maxi(int(long / 1.5), 1)
		for n: int in posts + 1:
			box(a.lerp(b, float(n) / posts) + Vector3.UP * 0.52, Vector3(0.13, 1.05, 0.13), BEAM, "", turn)
	return finish()
