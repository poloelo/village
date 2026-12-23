class_name MapRocks
extends RefCounted
## Où poser les roches : des blocs le long de chaque à-pic (strates, crêtes, plateaux, falaises), des rochers épars.

const SIZE := Vector3(8, 8, 6) ## m, taille des scènes falaise_1 à falaise_4
const CLIFFS: int = 4
const BOULDERS: int = 3
const STEEP: float = 0.85 ## pente à partir de laquelle on pose de la roche
const APART: float = 5.2 ## m entre deux blocs
const TRIES: Array[Vector2] = [Vector2(1, 0), Vector2(1, 1.8), Vector2(0.45, 0), Vector2(0.45, 1.8), Vector2(0.45, 3)] ## largeur, recul dans la pente : pour frôler un chemin


## Renvoie des [scène, Transform3D].
static func place(shape: MapShape, dice: MapNoise.Dice) -> Array[Array]:
	var made: Array[Array] = []
	var taken: Dictionary[Vector2i, Array] = {}
	var map := shape.map
	for y: int in range(1, (map.h - 1) * 2):
		for x: int in range(1, (map.w - 1) * 2): # tous les 2,5 m
			var at := Vector3(shape.world_x(x * 0.5), 0, shape.world_z(y * 0.5))
			var fall := _fall(shape, at)
			if fall.length() < STEEP or shape.is_massif(shape.cell_at(at.x, at.z)):
				continue
			var way := Vector3(fall.x, 0, fall.y).normalized()
			# Au milieu de la pente seulement : ni plus raide au-dessus, ni au-dessous.
			if _fall(shape, at + way * 2.5).length() > fall.length() or _fall(shape, at - way * 2.5).length() >= fall.length():
				continue
			if not _is_free(taken, at):
				continue
			var top := at
			var foot := at
			for k: int in 12:
				if _fall(shape, top).length() > 0.45:
					top -= way * 1.25
				if _fall(shape, foot).length() > 0.45:
					foot += way * 1.25
			var high := shape.ground(top.x, top.z)
			var low := shape.ground(foot.x, foot.z)
			if high - low < 3.0:
				continue
			var run := Vector2(top.x - foot.x, top.z - foot.z).length()
			var middle := (top + foot) * 0.5 + Vector3.UP * (high + low) * 0.5
			var big := Vector3(dice.between(0.9, 1.15), (high - low + dice.between(0.6, 2.0)) / SIZE.y, clampf(run / SIZE.z * 1.15, 0.75, 2.2))
			var turn := Basis(Vector3.UP.cross(way), Vector3.UP, way)
			var form: Transform3D
			var fits := false
			for attempt: Vector2 in TRIES:
				form = Transform3D(turn * Basis.from_scale(big * Vector3(attempt.x, 1, 1)), middle - way * attempt.y)
				if not _blocks_path(shape, form):
					fits = true
					break
			if not fits:
				continue
			taken.get_or_add(Vector2i(roundi(at.x / 8.0), roundi(at.z / 8.0)), []).append(at)
			made.append(["falaise_%d" % (1 + int(dice.next() * CLIFFS)), form])
			if dice.next() < 0.35: # un éboulis au pied
				var spot := foot + way * dice.between(1.0, 3.5) + way.cross(Vector3.UP) * dice.between(-3.0, 3.0)
				_add_boulder(shape, dice, made, spot, dice.between(0.6, 1.5))
	for i: int in map.n:
		if (map.is_forest(i) or map.is_open(i)) and dice.next() < 0.02:
			@warning_ignore("integer_division")
			var spot := Vector3(shape.world_x(i % map.w + dice.between(-0.4, 0.4)), 0, shape.world_z(i / map.w + dice.between(-0.4, 0.4)))
			_add_boulder(shape, dice, made, spot, dice.between(0.5, 1.3))
	return made


static func _add_boulder(shape: MapShape, dice: MapNoise.Dice, made: Array[Array], spot: Vector3, big: float) -> void:
	var number := 1 + int(dice.next() * BOULDERS)
	var turn := Basis(Vector3.UP, dice.between(0.0, TAU))
	var i := shape.fine_at(spot.x, spot.z)
	if shape.road_gap[i] < 2.5 or shape.site_gap[i] < 2.0 or spot.length() < MapShape.SQUARE_R + 6.0:
		return
	spot.y = shape.ground(spot.x, spot.z) - 0.2
	made.append(["rocher_%d" % number, Transform3D(turn.scaled(Vector3.ONE * big), spot)])


## Pente et sens de la descente, mesurés sur 5 m.
static func _fall(shape: MapShape, at: Vector3) -> Vector2:
	return Vector2(shape.ground(at.x - 2.5, at.z) - shape.ground(at.x + 2.5, at.z), shape.ground(at.x, at.z - 2.5) - shape.ground(at.x, at.z + 2.5)) / 5.0


static func _is_free(taken: Dictionary[Vector2i, Array], at: Vector3) -> bool:
	var home := Vector2i(roundi(at.x / 8.0), roundi(at.z / 8.0))
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			for other: Vector3 in taken.get(home + Vector2i(dx, dz), []):
				if other.distance_to(at) < APART:
					return false
	return true


## Le bloc déborde sur un chemin, touche un bâtiment ou coupe une passerelle : on laisse la terre nue.
static func _blocks_path(shape: MapShape, form: Transform3D) -> bool:
	var top := form.origin.y + SIZE.y * 0.6 * form.basis.y.length()
	for x: int in range(-4, 5):
		for z: int in range(-3, 6):
			var spot := form * Vector3(x * 1.15, 0, z)
			var i := shape.fine_at(spot.x, spot.z)
			if shape.road_gap[i] < 0.9 or shape.site_gap[i] < 1.3 or (shape.deck_gap[i] < 0.9 and top > shape.deck_y[i] - 0.3):
				return true
	return false
