class_name GrassBend
extends Node
## Couche l'herbe là où passent les personnages. Donner les matières d'herbe, puis suivre chaque personnage avec follow().

const MOST: int = 8 ## autant que `passants` dans feuillage_peint.gdshader
const FAR: float = 45.0 ## m, au-delà l'herbe n'est plus dessinée

@export var paints: Array[ShaderMaterial] = []

var _walkers: Dictionary[Node3D, float] = {} ## rayon écarté, m


## Rayon : 0,8 m pour un joueur, plus large pour le loup.
func follow(walker: Node3D, radius: float = 0.8) -> void:
	_walkers[walker] = radius
	walker.tree_exiting.connect(func() -> void: _walkers.erase(walker), CONNECT_ONE_SHOT)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var near: Array[Vector4] = []
	for walker: Node3D in _walkers:
		var at := walker.global_position
		if at.distance_to(eye) < FAR:
			near.append(Vector4(at.x, at.y, at.z, _walkers[walker]))
	if near.size() > MOST:
		near.sort_custom(func(a: Vector4, b: Vector4) -> bool: return Vector3(a.x, a.y, a.z).distance_squared_to(eye) < Vector3(b.x, b.y, b.z).distance_squared_to(eye))
	var count := mini(near.size(), MOST)
	near.resize(MOST)
	for paint: ShaderMaterial in paints:
		paint.set_shader_parameter("passants", near)
		paint.set_shader_parameter("nombre_passants", count)
