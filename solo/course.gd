class_name Course
extends StaticBody3D
## Parcours du bac à sable, derrière le mur sud : à gauche des clôtures à la suite, au milieu
## deux murs face à face, à droite trois toits à relier.

const WOOD := Color(0.545, 0.4, 0.24)
const STONE := Color(0.604, 0.561, 0.502)
const GRASS := Color(0.498, 0.604, 0.333)
const THATCH := Color(0.72, 0.58, 0.32)
const FENCES: Array[float] = [25.0, 29.0, 33.0] ## z
const ROOFS: Array[Vector3] = [Vector3(11, 0, 26), Vector3(11, 0, 32.3), Vector3(11, 0, 39.1)]
const WALLS_X: float = 1.0 ## demi-écart entre les deux murs
const WALLS_Z: float = 30.0
const WALLS_TOP: float = 6.5

var _paints: Dictionary[Color, StandardMaterial3D] = {}


func _ready() -> void:
	name = "Parcours"
	_box(self, Vector3(0, -0.25, 34.0), Vector3(44, 0.5, 24), GRASS)
	for z: float in FENCES:
		_box(self, Vector3(-10, 0.5, z), Vector3(6, 1, 0.12), WOOD)
	# Un mur mince et une tour : on monte de l'un à l'autre, puis on arrive sur la tour.
	_box(self, Vector3(-WALLS_X - 0.2, WALLS_TOP * 0.5, WALLS_Z), Vector3(0.4, WALLS_TOP, 4), STONE)
	_box(self, Vector3(WALLS_X + 1.5, WALLS_TOP * 0.5, WALLS_Z), Vector3(3, WALLS_TOP, 4), STONE)
	for at: Vector3 in ROOFS:
		_box(self, at + Vector3.UP * 1.35, Vector3(3.2, 2.7, 3.2), WOOD)
		_box(self, at + Vector3.UP * 2.8, Vector3(3.8, 0.2, 3.8), THATCH)
	var fence := StaticBody3D.new()
	fence.add_to_group(Moves.FORBIDDEN)
	add_child(fence)
	for side: Array in [[Vector3(0, 0, 45.3), Vector3(42, 3, 0.65)], [Vector3(20.3, 0, 32.9), Vector3(0.65, 3, 25.4)], [Vector3(-20.3, 0, 32.9), Vector3(0.65, 3, 25.4)]]:
		_box(fence, side[0] + Vector3.UP * 1.5, side[1], STONE)
		_box(fence, side[0] + Vector3.UP * 7.5, side[1] + Vector3.UP * 6.0, STONE, false)


func _box(body: StaticBody3D, at: Vector3, size: Vector3, color: Color, seen: bool = true) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	shape.position = at
	body.add_child(shape)
	if not seen:
		return
	if not _paints.has(color):
		_paints[color] = StandardMaterial3D.new()
		_paints[color].albedo_color = color
		_paints[color].roughness = 0.9
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	(mesh.mesh as BoxMesh).size = size
	mesh.material_override = _paints[color]
	mesh.position = at
	body.add_child(mesh)
