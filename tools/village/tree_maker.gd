extends RefCounted
## Fabrique les arbres : tronc et branches en volume, feuilles en plans texturés.
## Les normales des feuilles partent du centre du bouquet, pour un éclairage doux.

const BARK := Color(0.369, 0.275, 0.188) ## bois sombre de la cour de test
const BIRCH_BARK := Color(0.78, 0.75, 0.67)

var rng := RandomNumberGenerator.new()
var _wood: SurfaceTool
var _leaf: SurfaceTool


func make(kind: String, number: int, materials: Dictionary) -> ArrayMesh:
	rng.seed = hash(kind) + number * 101
	_wood = SurfaceTool.new()
	_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	_leaf = SurfaceTool.new()
	_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := "chene"
	var has_wood := true
	match kind:
		"chene": _oak(rng.randf_range(5.6, 7.2))
		"bouleau":
			_birch(rng.randf_range(6.8, 8.4))
			leaves = "bouleau"
		"sapin":
			_pine(rng.randf_range(7.5, 10.5))
			leaves = "sapin"
		"buisson":
			_blob(Vector3(0, 0.45, 0), Vector3(0.85, 0.6, 0.85), 16, 0.95, Vector3(0, -0.2, 0), 0.5)
			has_wood = false
	var mesh := ArrayMesh.new()
	if has_wood:
		_wood.generate_normals()
		_wood.set_material(materials["ecorce_bouleau" if kind == "bouleau" else "ecorce"])
		_wood.commit(mesh)
	_leaf.set_material(materials[leaves])
	_leaf.commit(mesh)
	return mesh


# --- Essences ------------------------------------------------------------

func _oak(tall: float) -> void:
	var fork := tall * rng.randf_range(0.36, 0.44)
	var lean := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
	var top := Vector3(0, fork, 0) + lean
	_limb([Vector3(0, -0.15, 0), Vector3(0, 0.35, 0) + lean * 0.05, Vector3(0, fork * 0.55, 0) + lean * 0.3, top], [0.46, 0.29, 0.23, 0.2], 7)
	var middle := Vector3(0, tall * 0.68, 0) + lean
	var count := rng.randi_range(5, 6)
	var turn := rng.randf() * TAU
	for k: int in count:
		var way := Vector3.RIGHT.rotated(Vector3.UP, turn + (k + rng.randf_range(-0.2, 0.2)) * TAU / count)
		var end := top + way * rng.randf_range(1.35, 1.9) + Vector3.UP * rng.randf_range(0.7, 1.7)
		var elbow := top.lerp(end, 0.5) + way * 0.25 - Vector3.UP * 0.15
		_limb([top - Vector3.UP * rng.randf_range(0.1, 0.5), elbow, end], [0.15, 0.1, 0.04], 5)
		var side := end + way.rotated(Vector3.UP, rng.randf_range(-1.2, 1.2)) * 0.7 + Vector3.UP * 0.5
		_limb([elbow, side], [0.07, 0.03], 4)
		_blob(end, Vector3(1.2, 0.85, 1.2), 11, 1.45, middle)
	var crown := Vector3(0, tall - 0.95, 0) + lean * 1.3
	_limb([top, top.lerp(crown, 0.5) + lean * 0.3, crown], [0.17, 0.1, 0.04], 5)
	_blob(crown, Vector3(1.45, 0.95, 1.45), 17, 1.5, middle)
	_blob(middle + Vector3.UP * 0.2, Vector3(1.1, 0.8, 1.1), 8, 1.5, middle - Vector3.UP)


func _birch(tall: float) -> void:
	var bend := Vector3(rng.randf_range(-0.45, 0.45), 0, rng.randf_range(-0.45, 0.45))
	var points: Array[Vector3] = [Vector3(0, -0.15, 0), Vector3(0, 0.3, 0)]
	for k: int in range(1, 5):
		points.append(Vector3(0, tall * k / 4.0 * 0.95, 0) + bend * pow(k / 4.0, 2.0))
	_limb(points, [0.24, 0.16, 0.14, 0.11, 0.07, 0.02], 6)
	for k: int in 9:
		var up := lerpf(0.4, 0.92, k / 8.0)
		var from := Vector3(0, tall * up * 0.95, 0) + bend * up * up
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * 2.4 + rng.randf_range(-0.3, 0.3))
		var end := from + way * lerpf(1.25, 0.45, (up - 0.4) / 0.52) + Vector3.UP * 0.55
		_limb([from, end], [0.05, 0.015], 4)
		_blob(end - Vector3.UP * 0.1, Vector3(0.6, 0.7, 0.6), 7, 1.15, Vector3(0, tall * 0.65, 0) + bend * 0.5)
	_blob(Vector3(0, tall * 0.95, 0) + bend, Vector3(0.45, 0.5, 0.45), 6, 1.0, Vector3(0, tall * 0.65, 0))


func _pine(tall: float) -> void:
	_limb([Vector3(0, -0.15, 0), Vector3(0, 0.3, 0), Vector3(0, tall * 0.5, 0), Vector3(0, tall * 0.97, 0)], [0.36, 0.23, 0.14, 0.02], 6)
	var tiers := int(tall * 1.9)
	for k: int in tiers:
		var up := float(k) / (tiers - 1)
		var from := Vector3(0, lerpf(tall * 0.27, tall * 0.93, up), 0)
		var long := lerpf(2.3, 0.62, pow(up, 0.95)) * rng.randf_range(0.9, 1.1)
		var count := 7 if up < 0.6 else 5
		for n: int in count:
			var way := Vector3.RIGHT.rotated(Vector3.UP, k * 0.7 + (n + rng.randf_range(-0.2, 0.2)) * TAU / count)
			_bough(from, way, long * rng.randf_range(0.88, 1.1), lerpf(-0.5, -0.3, up) + rng.randf_range(-0.12, 0.12), lerpf(0.72, 1.05, up))
	_card(Vector3(0, tall * 0.95, 0), Vector3(0.4, 0, 0), Vector3(0, 0.6, 0), Vector3.UP, Color(1, 1, 1, 0.5))
	_card(Vector3(0, tall * 0.95, 0), Vector3(0, 0, 0.4), Vector3(0, 0.6, 0), Vector3.UP, Color(1, 1, 1, 0.5))


## Branche de sapin pliée en son milieu : elle retombe vers le bout.
func _bough(from: Vector3, way: Vector3, long: float, slope: float, tone: float) -> void:
	var side := way.cross(Vector3.UP) * long * 0.62
	var knee := from + way * long * 0.5 + Vector3.UP * long * 0.5 * (slope + 0.18)
	var end := from + way * long + Vector3.UP * long * slope
	var normal := (way * 0.75 + Vector3.UP).normalized()
	var roll := Vector3.UP * long * 0.24 # les bords tombent : jamais une simple feuille plate
	var rows: Array[Array] = [[from, 1.0, 0.0], [knee, 0.5, 0.45], [end, 0.0, 1.0]]
	for k: int in 2:
		var a := rows[k]
		var b := rows[k + 1]
		for half: int in [-1, 1]:
			var u := 0.5 + half * 0.5
			var tint_a := Color(tone, tone, tone, a[2])
			var tint_b := Color(tone, tone, tone, b[2])
			var pa: Array = [a[0], Vector2(0.5, a[1]), tint_a]
			var pb: Array = [b[0], Vector2(0.5, b[1]), tint_b]
			var pc: Array = [b[0] + side * half - roll, Vector2(u, b[1]), tint_b]
			var pd: Array = [a[0] + side * half - roll, Vector2(u, a[1]), tint_a]
			for p: Array in [pa, pb, pc, pa, pc, pd]:
				_point(p[0], p[1], normal, p[2])


# --- Morceaux ------------------------------------------------------------

## Bouquet : des plans inclinés dans tous les sens, sur une boule aplatie.
func _blob(at: Vector3, size: Vector3, count: int, card: float, core: Vector3, supple: float = 1.0) -> void:
	for k: int in count:
		var y := 1.0 - 2.0 * (k + 0.5) / count
		var around := k * 2.39996 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(around) * sqrt(1.0 - y * y), y, sin(around) * sqrt(1.0 - y * y))
		var middle := at + out * size * rng.randf_range(0.6, 1.0)
		var face := (out + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.3, 0.7), rng.randf_range(-0.7, 0.7))).normalized()
		var right := face.cross(Vector3.UP if absf(face.y) < 0.9 else Vector3.RIGHT).normalized().rotated(face, rng.randf() * TAU)
		var half := card * 0.5 * rng.randf_range(0.85, 1.15)
		var tone := clampf(0.8 + 0.2 * out.y, 0.62, 1.0) * rng.randf_range(0.93, 1.04)
		_card(middle, right * half, face.cross(right) * half, ((middle - core).normalized() + out * 0.6 + Vector3.UP * 0.25).normalized(), Color(tone, tone, tone, supple))


func _card(at: Vector3, right: Vector3, up: Vector3, normal: Vector3, tint: Color) -> void:
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
		_point(at + right * corner.x + up * corner.y, Vector2(corner.x + 1.0, 1.0 - corner.y) * 0.5, normal, tint)


func _point(at: Vector3, uv: Vector2, normal: Vector3, tint: Color) -> void:
	_leaf.set_color(tint)
	_leaf.set_uv(uv)
	_leaf.set_normal(normal)
	_leaf.add_vertex(at)


## Tube effilé, à facettes, qui passe par tous les points.
func _limb(points: Array, radii: Array, sides: int) -> void:
	var rings: Array[PackedVector3Array] = []
	var side := Vector3.RIGHT
	for k: int in points.size():
		var way: Vector3 = (points[mini(k + 1, points.size() - 1)] - points[maxi(k - 1, 0)]).normalized()
		side = (side - way * side.dot(way))
		side = side.normalized() if side.length() > 0.1 else way.cross(Vector3.FORWARD).normalized()
		var ring := PackedVector3Array()
		for n: int in sides:
			var wobble := rng.randf_range(0.88, 1.12) if sides > 5 else 1.0
			ring.append(points[k] + side.rotated(way, n * TAU / sides) * radii[k] * wobble)
		rings.append(ring)
	_wood.set_smooth_group(-1)
	for k: int in rings.size() - 1:
		for n: int in sides:
			var m := (n + 1) % sides
			for at: Vector3 in [rings[k][n], rings[k + 1][m], rings[k][m], rings[k][n], rings[k + 1][n], rings[k + 1][m]]:
				_wood.add_vertex(at)
