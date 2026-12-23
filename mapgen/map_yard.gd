class_name MapYard
extends YardMap
## Pour les bots, la carte générée : un point par case de 5 m, reliés là où la pente se marche. Pas de saut ni d'escalade.

const WALKABLE: float = 0.85 ## pente dans le sens de la marche
const STEEP: float = 0.95 ## pente du sol, en biais aussi : au-delà on glisse
const BODY: float = 0.45 ## m, demi-largeur d'un personnage, avec un peu de marge

var _star := AStar3D.new()
var _shape: MapShape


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
	_shape = shape
	var map := shape.map
	await get_tree().physics_frame # les roches et les troncs viennent d'être posés
	await get_tree().physics_frame
	for i: int in map.n:
		@warning_ignore("integer_division")
		var at := Vector3(shape.world_x(i % map.w), 0, shape.world_z(i / map.w))
		if map.walk(i) and shape.site_gap[shape.fine_at(at.x, at.z)] > 0.5:
			at.y = shape.ground(at.x, at.z)
			_star.add_point(i, at, 1.0 if map.road[i] else 1.6)
	for i: int in _star.get_point_ids():
		for d: int in 8:
			var x := i % map.w + MapBase.DX[d]
			@warning_ignore("integer_division")
			var y := i / map.w + MapBase.DY[d]
			if map.inside(x, y) and map.at(x, y) > i and _star.has_point(map.at(x, y)) \
					and _can_walk(_star.get_point_position(i), _star.get_point_position(map.at(x, y)), map.road[i] and map.road[map.at(x, y)]):
				_star.connect_points(i, map.at(x, y))
	for deck: Array in shape.decks:
		_add_deck(shape, deck)
	_keep_joined(world.ground_at(0, 0))
	var patrol := Patrol.new(world)
	for spot: Vector3 in patrol.fronts():
		_attach(spot)
	_attach((get_parent().get_node("Round") as Round).wolf_start)
	for i: int in _star.get_point_ids():
		if i < map.n and i % 5 == 0 and _star.get_point_position(i).length() < 130.0:
			points.append(_star.get_point_position(i))
	is_ready = true


## Ne garde que ce qu'on peut rejoindre depuis la place.
func _keep_joined(level: float) -> void:
	var seen: Dictionary[int, bool] = {}
	var stack: Array[int] = [_star.get_closest_point(Vector3(0, level, 0))]
	while not stack.is_empty():
		var i: int = stack.pop_back()
		if not seen.has(i):
			seen[i] = true
			stack.append_array(_star.get_point_connections(i))
	for i: int in _star.get_point_ids():
		if not seen.has(i):
			_star.remove_point(i)


## Relie un lieu au réseau en cherchant à petits pas, quand les cases de 5 m sont trop grossières.
func _attach(spot: Vector3) -> void:
	var before: Dictionary[Vector2i, Vector2i] = {Vector2i.ZERO: Vector2i.ZERO}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	while not queue.is_empty():
		var home: Vector2i = queue.pop_front()
		var at := _fine(spot, home)
		var near := _star.get_closest_point(at)
		if _star.get_point_position(near).distance_to(at) < 4.0 and _can_walk(at, _star.get_point_position(near)):
			var last := near
			while true: # le chemin trouvé, à rebours jusqu'au lieu
				var made := _star.get_available_point_id()
				_star.add_point(made, _fine(spot, home))
				_star.connect_points(last, made)
				last = made
				if home == Vector2i.ZERO:
					return
				home = before[home]
		for d: int in 8:
			var next := home + Vector2i(MapBase.DX[d], MapBase.DY[d])
			if not before.has(next) and next.length() < 20.0 and _can_walk(at, _fine(spot, next)):
				before[next] = home
				queue.append(next)


func _fine(spot: Vector3, home: Vector2i) -> Vector3:
	var at := spot + Vector3(home.x, 0, home.y) * 1.2
	return Vector3(at.x, _shape.ground(at.x, at.z), at.z)


## Des points tout le long : au milieu d'un pont, le plus proche ne doit pas être au fond du ravin.
func _add_deck(shape: MapShape, deck: Array) -> void:
	var last := shape.cell_at(deck[0].x, deck[0].z)
	var end := shape.cell_at(deck[1].x, deck[1].z)
	if not _star.has_point(last) or not _star.has_point(end):
		return
	var count := ceili((deck[0] as Vector3).distance_to(deck[1]) / 3.0)
	for k: int in range(1, count):
		var made := _star.get_available_point_id()
		_star.add_point(made, (deck[0] as Vector3).lerp(deck[1], float(k) / count))
		_star.connect_points(last, made)
		last = made
	_star.connect_points(last, end)


## Tout droit, sans bâtiment, falaise, roche ni tronc en travers. Un chemin, lui, est toujours dégagé.
func _can_walk(from: Vector3, to: Vector3, on_road: bool = false) -> bool:
	var last := from.y
	var count := maxi(4, ceili(from.distance_to(to) / 1.5))
	for k: int in range(1, count + 1):
		var spot := from.lerp(to, float(k) / count)
		var high := _shape.ground(spot.x, spot.z)
		if _shape.site_gap[_shape.fine_at(spot.x, spot.z)] < 0.5 or absf(high - last) > maxf(from.distance_to(to) / count, 0.3) * WALKABLE or (not on_road and _slope(spot) > STEEP):
			return false
		last = high
	if on_road:
		return true
	var side := ((to - from) * Vector3(1, 0, 1)).normalized().cross(Vector3.UP) * BODY
	return [Vector3.ZERO, side, -side].all(func(shift: Vector3) -> bool: # toute la largeur du corps doit passer entre les troncs
		return clear(from + shift + Vector3.UP * 0.7, to + shift + Vector3.UP * 0.7))


func _slope(at: Vector3) -> float:
	return Vector2(_shape.ground(at.x + 0.6, at.z) - _shape.ground(at.x - 0.6, at.z), _shape.ground(at.x, at.z + 0.6) - _shape.ground(at.x, at.z - 0.6)).length() / 1.2


## Le point du réseau d'où partir ou arriver : le plus proche que l'on peut rejoindre à pied.
func _entry(at: Vector3) -> int:
	var nearest := _star.get_closest_point(at)
	var gap := _star.get_point_position(nearest).distance_to(at)
	if gap < 1.0 or absf(at.y - _shape.ground(at.x, at.z)) > 1.2: # sur un pont ou en l'air
		return nearest
	var map := _shape.map
	var home := _shape.cell_at(at.x, at.z)
	var best := INF
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			@warning_ignore("integer_division")
			var i := map.at(home % map.w + dx, home / map.w + dy) if map.inside(home % map.w + dx, home / map.w + dy) else -1
			if i < 0 or not _star.has_point(i) or _star.get_point_connections(i).is_empty():
				continue
			var spot := _star.get_point_position(i)
			if spot.distance_to(at) < best and _can_walk(at, spot):
				best = spot.distance_to(at)
				nearest = i
	return nearest


func path(from: Vector3, to: Vector3, _agile: bool) -> PackedVector3Array:
	if from.distance_to(to) < 9.0 and _can_walk(from, to):
		return PackedVector3Array([from, to])
	var found := _star.get_point_path(_entry(from), _entry(to), true)
	for k: int in range(mini(3, found.size() - 1), 0, -1):
		if _can_walk(from, found[k]):
			found = found.slice(k) # les premières cases peuvent être derrière soi
			break
	found.append(to)
	return found


## Les bots n'y grimpent pas : une colline n'est pas un toit.
func is_roof(_at: Vector3) -> bool:
	return false


func nearest_roof(at: Vector3) -> Vector3:
	return at
