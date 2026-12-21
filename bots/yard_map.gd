class_name YardMap
extends Node3D
## Ce qu'un joueur sait de la cour : où l'on peut marcher, et où l'on peut sauter.
## Calculé une seule fois, à la première partie avec des bots.

const WALK: int = 1
const JUMP: int = 2 ## liens par-dessus les clôtures

var points: PackedVector3Array = [] ## lieux à fouiller, au sol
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
	# La carte se met à jour en tâche de fond : on attend qu'elle réponde.
	var middle := Vector3(0, 0, 8)
	for frame: int in 300:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(_map) > 0 and NavigationServer3D.map_get_closest_point(_map, middle).distance_to(middle) < 1.0:
			break
	for x: int in range(-18, 19, 4):
		for z: int in range(-18, 19, 4):
			var at := NavigationServer3D.map_get_closest_point(_map, Vector3(x, 0, z))
			if at.y < 0.4 and at.distance_to(Vector3(x, 0, z)) < 1.5:
				points.append(at * Vector3(1, 0, 1))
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
			var link := NavigationServer3D.link_create()
			NavigationServer3D.link_set_map(link, _map)
			NavigationServer3D.link_set_bidirectional(link, true)
			NavigationServer3D.link_set_navigation_layers(link, JUMP)
			NavigationServer3D.link_set_enter_cost(link, 1.0)
			NavigationServer3D.link_set_start_position(link, shape.global_transform * Vector3(along, -0.375, -0.7))
			NavigationServer3D.link_set_end_position(link, shape.global_transform * Vector3(along, -0.375, 0.7))
			_made.append(link)


func path(from: Vector3, to: Vector3, can_jump: bool) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(_map, from, to, true, WALK | JUMP if can_jump else WALK)


## Rien du décor entre les deux points.
func clear(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()
