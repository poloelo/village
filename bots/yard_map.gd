class_name YardMap
extends Node3D
## Ce qu'un joueur sait de la cour : où l'on peut marcher, sauter, grimper et redescendre.
## Calculé une seule fois, à la première partie avec des bots.

const WALK: int = 1
const JUMP: int = 2 ## liens par-dessus les clôtures
const CLIMB: int = 4 ## liens du sol vers un toit
const DROP: int = 8 ## liens d'un toit vers le sol
const ROOF: float = 1.5 ## m, au-delà on est en hauteur

@export var reach: int = 18 ## m, du milieu au bord de la zone jouable

var points: PackedVector3Array = [] ## lieux à fouiller ou où fuir, au sol et sur les toits
var is_ready: bool = false

var _map: RID
var _made: Array[RID] = []


func prepare() -> void:
	if is_ready:
		return
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.2
	mesh.cell_height = 0.1
	mesh.agent_radius = 0.4
	mesh.agent_height = 1.8
	mesh.agent_max_climb = 0.2
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = 1
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, get_parent())
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(_map, mesh.cell_size)
	NavigationServer3D.map_set_cell_height(_map, mesh.cell_height)
	NavigationServer3D.map_set_link_connection_radius(_map, 0.4)
	NavigationServer3D.map_set_active(_map, true)
	var region := NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(region, _map)
	NavigationServer3D.region_set_navigation_layers(region, WALK)
	NavigationServer3D.region_set_navigation_mesh(region, mesh)
	_made = [region]
	_link_fences()
	var roofs := _link_roofs()
	# La carte se met à jour en tâche de fond : on attend qu'elle réponde.
	var middle := Vector3(0, 0, 8)
	var limit := Time.get_ticks_msec() + 15000 # en temps réel : une grande carte prend quelques secondes
	while Time.get_ticks_msec() < limit:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(_map) > 0 and NavigationServer3D.map_get_closest_point(_map, middle).distance_to(middle) < 1.0:
			break
	for x: int in range(-reach, reach + 1, 4):
		for z: int in range(-reach, reach + 1, 4):
			var at := NavigationServer3D.map_get_closest_point(_map, Vector3(x, 0, z))
			if at.y < 0.4 and at.distance_to(Vector3(x, 0, z)) < 1.5:
				points.append(at * Vector3(1, 0, 1))
	points.append_array(roofs)
	is_ready = true


func _exit_tree() -> void:
	for made: RID in _made:
		NavigationServer3D.free_rid(made)
	if _map.is_valid():
		NavigationServer3D.free_rid(_map)


## Un passage à sauter tous les 1,2 m le long de chaque clôture.
func _link_fences() -> void:
	for node: Node in get_parent().get_node("Clotures").get_children():
		var shape := node as CollisionShape3D
		if shape == null:
			continue
		var length: float = (shape.shape as BoxShape3D).size.x
		var count := int(length / 1.2)
		for k: int in count:
			var along := (k + 0.5) / count * length - length * 0.5
			var foot: float = (shape.shape as BoxShape3D).size.y * -0.5
			_link(shape.global_transform * Vector3(along, foot, -1.0), shape.global_transform * Vector3(along, foot, 1.0), JUMP, 0.5, true)


func _link(from: Vector3, to: Vector3, layer: int, cost: float, both_ways: bool) -> void:
	var link := NavigationServer3D.link_create()
	NavigationServer3D.link_set_map(link, _map)
	NavigationServer3D.link_set_bidirectional(link, both_ways)
	NavigationServer3D.link_set_navigation_layers(link, layer)
	NavigationServer3D.link_set_enter_cost(link, cost)
	NavigationServer3D.link_set_start_position(link, from)
	NavigationServer3D.link_set_end_position(link, to)
	_made.append(link)


## Tout autour de chaque toit, un endroit où grimper et où sauter, si le pied est dégagé.
## Renvoie le milieu des toits.
func _link_roofs() -> PackedVector3Array:
	var middles := PackedVector3Array()
	for node: Node in get_parent().find_children("ToitShape", "CollisionShape3D", true, false):
		var roof := node as CollisionShape3D
		if not roof.get_parent() is StaticBody3D:
			continue # la lanterne a aussi un petit toit
		var half: Vector3 = (roof.shape as BoxShape3D).size * 0.5
		middles.append(roof.global_transform * Vector3(0, half.y + float(roof.get_meta(&"faite", 0.0)), 0))
		for side: int in 4:
			var out := Vector3.RIGHT.rotated(Vector3.UP, side * PI * 0.5)
			var along := out.cross(Vector3.UP).abs()
			var edge := absf(out.dot(half))
			var width := along.dot(half) - 0.6
			for k: int in 4:
				var beside := along * lerpf(-width, width, k / 3.0)
				var foot := roof.global_transform * (out * (edge + 0.7) + beside)
				foot.y = 0.0
				if _is_clear(foot):
					var top := roof.global_transform * (out * (edge - 0.75) + beside + Vector3.UP * half.y)
					_link(foot, top, CLIMB, 5.0, false)
					_link(top, foot, DROP, 0.5, false)
	return middles


func _is_clear(at: Vector3) -> bool:
	var body := CylinderShape3D.new()
	body.radius = 0.5
	body.height = 1.6
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = at + Vector3.UP
	query.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Les mains prises par un objet lourd, on ne franchit rien, mais on peut toujours descendre.
func path(from: Vector3, to: Vector3, agile: bool) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(_map, from, to, true, WALK | DROP | JUMP | CLIMB if agile else WALK | DROP)


func nearest_roof(at: Vector3) -> Vector3:
	var best := at
	var nearest := INF
	for spot: Vector3 in points:
		if spot.y > ROOF and spot.distance_to(at) < nearest:
			nearest = spot.distance_to(at)
			best = spot
	return best


## Rien du décor entre les deux points.
func is_roof(at: Vector3) -> bool:
	return at.y > ROOF


func clear(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()
