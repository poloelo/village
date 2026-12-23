class_name MapForest
extends RefCounted
## Où planter : arbres, buissons, herbe, blé. Forêt profonde plus serrée, plus haute et plus sombre.

const KINDS: Dictionary[String, int] = {"sapin": 4, "chene": 4, "bouleau": 3}
const PER_CELL: Array[float] = [0.05, 1.5, 2.3, 0.0, 0.0, 0.0, 0.0, 0.12, 0.25] ## arbres par case de 5 m, par biome
const BUSHES: Array[float] = [0.12, 0.35, 0.16, 0.0, 0.0, 0.0, 0.0, 0.08, 0.5]
const GRASS: Array[float] = [9.0, 3.0, 0.7, 0.0, 0.0, 0.0, 0.0, 6.0, 9.0]


## Range chaque plante par morceau de carte : [morceau][modèle] -> [[Transform3D, teinte], ...].
static func plant(shape: MapShape, dice: MapNoise.Dice) -> Dictionary[Vector2i, Dictionary]:
	var made: Dictionary[Vector2i, Dictionary] = {}
	var map := shape.map
	var taste := MapNoise.new(dice) # des bois de feuillus, des bois de sapins
	for i: int in map.n:
		var kind := map.bio[i]
		if map.water[i]:
			continue
		var x := i % map.w
		@warning_ignore("integer_division")
		var y := i / map.w
		var home := _home(x, y)
		var deep := kind == MapBase.Bio.DEEP
		if not map.bare[i]:
			for _k: int in _count(PER_CELL[kind], dice):
				var spot := _spot(shape, x, y, dice)
				var big := dice.between(1.45, 1.95) if deep else dice.between(0.95, 1.4)
				var number := dice.next()
				var turn := dice.between(0.0, TAU)
				var pick := taste.at(x / 9.0, y / 9.0) + map.rel_of(x, y) * 0.35 + dice.between(-0.3, 0.3) + (0.4 if deep else 0.12)
				if not _fits(shape, spot, 1.2, 0.8) or shape.deck_gap[shape.fine_at(spot.x, spot.z)] < 2.0:
					continue
				var species := "sapin" if pick > 0.05 else ("bouleau" if number < 0.3 else "chene")
				if deep and species != "sapin":
					big *= 1.15
				var tone := dice.between(0.6, 0.78) if deep else dice.between(0.88, 1.08)
				_add(made, home, "%s_%d" % [species, 1 + int(number * 97.0) % KINDS[species]], spot, turn, big, tone)
		for _k: int in _count(BUSHES[kind], dice):
			var spot := _spot(shape, x, y, dice)
			if _fits(shape, spot, 0.6, 0.9):
				_add(made, home, "buisson_%d" % (1 + int(dice.next() * 2.0)), spot, dice.between(0.0, TAU), dice.between(0.7, 1.4), 0.75 if deep else 1.0)
		for _k: int in _count(GRASS[kind], dice):
			var spot := _spot(shape, x, y, dice)
			if _fits(shape, spot, 0.3, 0.8):
				_add(made, home, "touffe", spot, dice.between(0.0, TAU), dice.between(0.7, 1.5), 0.8 if deep else 1.0)
		if kind == MapBase.Bio.FIELD:
			for k: int in 100:
				@warning_ignore("integer_division")
				var spot := Vector3(shape.world_x(x + (k % 10) * 0.1 - 0.45), 0, shape.world_z(y + (k / 10) * 0.1 - 0.45))
				spot.y = shape.ground(spot.x, spot.z)
				if _fits(shape, spot, 0.4, 0.9):
					_add(made, home, "epis", spot, dice.between(0.0, TAU), dice.between(0.85, 1.1), 1.0)
	return made


## Les arbres de l'horizon : hors de portée, silhouettes seulement.
static func plant_beyond(ground: MapGround, dice: MapNoise.Dice) -> Dictionary[Vector2i, Dictionary]:
	var made: Dictionary[Vector2i, Dictionary] = {}
	var map := ground.shape.map
	var edge := MapGround.BORDER - 1
	for y: int in range(-edge, map.h + edge):
		for x: int in range(-edge, map.w + edge):
			if map.inside(x, y):
				continue
			var behind := map.at(clampi(x, 0, map.w - 1), clampi(y, 0, map.h - 1))
			for _k: int in 1 + int(dice.next() * 1.6):
				var dx := dice.next()
				var dy := dice.next()
				var top := lerpf(lerpf(ground.beyond(x, y), ground.beyond(x + 1, y), dx), lerpf(ground.beyond(x, y + 1), ground.beyond(x + 1, y + 1), dx), dy)
				if ground.shape.is_massif(behind) and dice.next() < 0.85:
					continue
				_add(made, _home(x, y), "sapin_1", Vector3(ground.shape.world_x(x + dx), top - 0.4, ground.shape.world_z(y + dy)), dice.next() * TAU, dice.between(1.3, 1.9), dice.between(0.65, 0.9))
	return made


static func _home(x: int, y: int) -> Vector2i:
	return Vector2i(floori(x / 8.0), floori(y / 8.0))


## 2,3 donne 2, et 3 trois fois sur dix.
static func _count(wanted: float, dice: MapNoise.Dice) -> int:
	return int(wanted + dice.next()) if wanted > 0.0 else 0


static func _spot(shape: MapShape, x: int, y: int, dice: MapNoise.Dice) -> Vector3:
	var spot := Vector3(shape.world_x(x + dice.between(-0.5, 0.5)), 0, shape.world_z(y + dice.between(-0.5, 0.5)))
	spot.y = shape.ground(spot.x, spot.z)
	return spot


static func _fits(shape: MapShape, spot: Vector3, gap: float, steep: float) -> bool:
	var i := shape.fine_at(spot.x, spot.z)
	return shape.road_gap[i] > gap and shape.site_gap[i] > (3.0 if gap > 1.0 else gap) and shape.normal(i).y > 1.0 / sqrt(1.0 + steep * steep)


static func _add(made: Dictionary[Vector2i, Dictionary], home: Vector2i, title: String, spot: Vector3, turn: float, big: float, tone: float) -> void:
	var turned := Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * big), spot)
	made.get_or_add(home, {}).get_or_add(title, []).append([turned, tone])
