class_name MapYard
extends YardMap
## Pour les bots, la carte générée : un point par case de 5 m, reliés là où la pente se marche. Pas de saut ni d'escalade.

const WALKABLE: float = 0.85 ## pente

var _star := AStar3D.new()


## La carte a changé : tout recommencer à la prochaine partie.
func forget() -> void:
	is_ready = false
	points.clear()
	_star.clear()


func prepare() -> void:
	if is_ready:
		return
	var world: MapWorld = get_parent().get_node("Carte")
	while not world.is_ready:
		await get_tree().process_frame
	var shape := world.shape
	var map := shape.map
	for i: int in map.n:
		if map.walk(i):
			@warning_ignore("integer_division")
			var at := Vector3(shape.world_x(i % map.w), 0, shape.world_z(i / map.w))
			at.y = shape.ground(at.x, at.z)
			_star.add_point(i, at, 1.0 if map.road[i] else 1.6)
	for i: int in _star.get_point_ids():
		for d: int in 8:
			var x := i % map.w + MapBase.DX[d]
			@warning_ignore("integer_division")
			var y := i / map.w + MapBase.DY[d]
			if map.inside(x, y) and map.at(x, y) > i and _star.has_point(map.at(x, y)) and _is_gentle(shape, i, map.at(x, y)):
				_star.connect_points(i, map.at(x, y))
	for deck: Array in shape.decks:
		_star.connect_points(shape.cell_at(deck[0].x, deck[0].z), shape.cell_at(deck[1].x, deck[1].z))
	for i: int in _star.get_point_ids():
		if i % 5 == 0 and not _star.get_point_connections(i).is_empty() and _star.get_point_position(i).length() < 130.0:
			points.append(_star.get_point_position(i))
	is_ready = true


func _is_gentle(shape: MapShape, a: int, b: int) -> bool:
	var from := _star.get_point_position(a)
	var to := _star.get_point_position(b)
	var last := from.y
	for k: int in range(1, 5):
		var spot := from.lerp(to, k / 4.0)
		var high := shape.ground(spot.x, spot.z)
		if absf(high - last) > from.distance_to(to) * 0.25 * WALKABLE:
			return false
		last = high
	return true


func path(from: Vector3, to: Vector3, _agile: bool) -> PackedVector3Array:
	if from.distance_to(to) < 9.0:
		return PackedVector3Array([from, to])
	var found := _star.get_point_path(_star.get_closest_point(from), _star.get_closest_point(to), true)
	if found.size() > 1:
		found.remove_at(0) # la case de départ peut être derrière soi
	found.append(to)
	return found


func nearest_roof(at: Vector3) -> Vector3:
	return at
