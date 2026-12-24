class_name MapGround
extends RefCounted
## Le sol en morceaux de 40 m : maillage, nature du sol, collision. Et ce qui l'entoure : massif et horizon.

const CHUNK: int = 32 ## carreaux fins de côté
const BORDER: int = 16 ## cases d'horizon au-delà de la carte

var shape: MapShape
var _hidden := PackedByteArray() ## cases sans terrain (massif), par carreau de 5 m


func _init(from: MapShape) -> void:
	shape = from
	var map := shape.map
	_hidden.resize(map.n)
	for y: int in map.h - 1:
		for x: int in map.w - 1:
			var i := map.at(x, y)
			_hidden[i] = int(shape.is_massif(i) and shape.is_massif(i + 1) and shape.is_massif(i + map.w) and shape.is_massif(i + map.w + 1))


func chunks() -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i((shape.wide - 2) / CHUNK + 1, (shape.deep - 2) / CHUNK + 1)


## Un morceau : {"arrays", "body", "at"}. Peut tourner dans un autre fil.
func chunk(cx: int, cz: int) -> Dictionary:
	var side := CHUNK + 1
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var wear := PackedVector2Array()
	var solid := PackedFloat32Array()
	solid.resize(side * side)
	points.resize(side * side)
	normals.resize(side * side)
	colors.resize(side * side)
	wear.resize(side * side)
	for z: int in side:
		for x: int in side:
			var gx := mini(cx * CHUNK + x, shape.wide - 1)
			var gz := mini(cz * CHUNK + z, shape.deep - 1)
			var i := gz * shape.wide + gx
			var k := z * side + x
			points[k] = Vector3(shape.world_x(float(gx) / MapShape.FINE), shape.heights[i], shape.world_z(float(gz) / MapShape.FINE))
			normals[k] = shape.normal(i)
			colors[k] = shape.soil(i)
			wear[k] = shape.wear(i, normals[k].y)
			solid[k] = shape.heights[i] / MapShape.STEP
	var index := PackedInt32Array()
	for z: int in CHUNK:
		for x: int in CHUNK:
			var gx := cx * CHUNK + x
			var gz := cz * CHUNK + z
			if gx >= shape.wide - 1 or gz >= shape.deep - 1:
				continue
			@warning_ignore("integer_division")
			if _hidden[shape.map.at(gx / MapShape.FINE, gz / MapShape.FINE)]:
				continue
			var k := z * side + x
			index.append_array([k, k + 1, k + side, k + 1, k + side + 1, k + side])
	if index.is_empty():
		return {}
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV2] = wear
	arrays[Mesh.ARRAY_INDEX] = index
	var middle := (points[0] + points[side - 1] + points[-1] + points[-side]) * 0.25
	return {"arrays": arrays, "solid": solid, "at": Vector3(shape.world_x((cx + 0.5) * CHUNK / MapShape.FINE), 0, shape.world_z((cz + 0.5) * CHUNK / MapShape.FINE)), "middle": middle}


## Provisoire : une masse grossière à la place du futur mesh de roche. Elle déborde d'une case sous le terrain.
func massif() -> PackedVector3Array:
	var map := shape.map
	var high := PackedFloat32Array()
	high.resize(map.n)
	for y: int in map.h:
		for x: int in map.w:
			var i := map.at(x, y)
			var inner := shape.is_massif(i) and not map.near(x, y, 1, func(j: int) -> bool: return not shape.is_massif(j))
			high[i] = shape.cells[i] + (2.0 + _jag(x, y) * 9.0 if inner else -1.5)
	var faces := PackedVector3Array()
	for y: int in map.h - 1:
		for x: int in map.w - 1:
			var i := map.at(x, y)
			if shape.is_massif(i) or shape.is_massif(i + 1) or shape.is_massif(i + map.w) or shape.is_massif(i + map.w + 1):
				_quad(faces, x, y, high[i], high[i + 1], high[i + map.w], high[i + map.w + 1])
	return faces


func _quad(faces: PackedVector3Array, x: int, y: int, a: float, b: float, c: float, d: float) -> void:
	var pa := Vector3(shape.world_x(x), a, shape.world_z(y))
	var pb := Vector3(shape.world_x(x + 1), b, shape.world_z(y))
	var pc := Vector3(shape.world_x(x), c, shape.world_z(y + 1))
	var pd := Vector3(shape.world_x(x + 1), d, shape.world_z(y + 1))
	faces.append_array([pa, pb, pc, pb, pd, pc] if (x + y) % 2 else [pa, pb, pd, pa, pd, pc])


static func _jag(x: int, y: int) -> float:
	return ((x * 73856093) ^ (y * 19349663) & 0x7FFFFFFF) % 1000 / 1000.0


## Au-delà de la carte, le relief se prolonge en montant : on ne voit jamais le bord du monde.
func beyond(x: int, y: int) -> float:
	var map := shape.map
	var dx := maxi(maxi(-x, x - map.w + 1), 0)
	var dy := maxi(maxi(-y, y - map.h + 1), 0)
	var out := maxf(dx, dy)
	var i := map.at(clampi(x, 0, map.w - 1), clampi(y, 0, map.h - 1))
	if out == 0.0:
		return shape.cells[i] - 0.5 - 2.5 * float(x > 0 and y > 0 and x < map.w - 1 and y < map.h - 1)
	return shape.cells[i] + out * 2.6 + sin(x * 0.45) * cos(y * 0.4) * minf(out, 4.0) * 1.2


func horizon() -> Array:
	var map := shape.map
	var faces := PackedVector3Array()
	for y: int in range(-BORDER, map.h + BORDER - 1):
		for x: int in range(-BORDER, map.w + BORDER - 1):
			if x < 1 or y < 1 or x >= map.w - 2 or y >= map.h - 2:
				_quad(faces, x, y, beyond(x, y), beyond(x + 1, y), beyond(x, y + 1), beyond(x + 1, y + 1))
	return faces
