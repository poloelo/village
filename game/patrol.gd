class_name Patrol
extends RefCounted
## Les rondes de la carte générée. L'hôte tire des rondes pour tout le village ; chaque villageois en fait une,
## puis en prend une autre. La ronde d'un mort revient au village : un autre la reprend où elle en était.

## Ce qu'on fait à chaque étape, par métier : [texte, geste parmi PlayerAnim.WORKS].
const DEEDS: Dictionary[String, Array] = {
	"bucheron": [["Couper du bois", &"Digging"], ["Planter un arbre", &"PlantTree"], ["Ranger les bûches", &"Dropping"]],
	"chasseur": [["Relever les pièges", &"CrouchIdleMixamo"], ["Suivre les traces", &"CrouchIdleMixamo"], ["Déposer le gibier", &"Dropping"]],
	"mineur": [["Creuser le charbon", &"Digging"], ["Tirer le wagonnet", &"PullRope"], ["Livrer le charbon", &"Dropping"]],
	"allumeur": [["Cueillir des noix", &"PickFruit"], ["Presser l'huile", &"PullRope"], ["Remplir les lanternes", &"Watering"]],
	"pecheur": [["Tirer les filets", &"PullRope"], ["Relever les nasses", &"PullRope"], ["Déposer les poissons", &"Dropping"]],
	"fermier": [["Arroser le champ", &"Watering"], ["Moudre le grain", &"PullRope"], ["Ranger la farine", &"Dropping"]]}
const AROUND: float = 2.5 ## m autour du bâtiment où l'on peut travailler
const SQUARE: float = 5.0 ## m, demi-côté de la place


class Trip:
	var job: int ## dans MapScore.JOBS
	var option: int
	var step: int = 0
	var progress: float = 0.0 ## 0-1, gardé si l'on s'interrompt


var trips: Dictionary[int, Trip] = {} ## la ronde en cours de chaque villageois
var total: int = 0
var done: int = 0

var _waiting: Array[Trip] = [] ## chez l'hôte : rondes que personne ne fait
var _world: MapWorld
var _places: Dictionary[String, Dictionary] = {}


func _init(world: MapWorld) -> void:
	_world = world
	for site: Dictionary in world.shape.sites:
		if not _places.has(site.key):
			_places[site.key] = {"nom": site.nom, "middle": site.middle, "half": site.half}
	_places["place"] = {"nom": "Place du village", "middle": Transform3D(Basis.IDENTITY, Vector3(0, world.ground_at(0, 0), 0)), "half": Vector2(SQUARE, SQUARE)}


# --- Chez l'hôte ---------------------------------------------------------

## Tire `count` rondes, de métiers différents tant qu'il en reste.
func draw(count: int) -> void:
	var jobs: Array = range(MapScore.JOBS.size()).filter(func(job: int) -> bool: return not _options(job).is_empty())
	trips.clear()
	_waiting.clear()
	done = 0
	total = 0 if jobs.is_empty() else count
	var bag: Array = []
	for _k: int in total:
		if bag.is_empty():
			bag = jobs.duplicate()
			bag.shuffle()
		var trip := Trip.new()
		trip.job = bag.pop_back()
		trip.option = _options(trip.job).pick_random()
		_waiting.append(trip)


## Les variantes dont chaque étape a un bâtiment où l'on arrive à pied.
func _options(job: int) -> Array:
	var all: Array = _world.map.rounds[job].options
	return range(all.size()).filter(func(k: int) -> bool:
		return all[k] != null and all[k].stops.all(func(key: String) -> bool: return _places.has(key) and not _world.shape.cut_off.has(key)))


## Une ronde à chaque villageois libre ; celles des absents reviennent au village.
func share(alive: Array[int]) -> void:
	for id: int in trips.keys():
		if not alive.has(id):
			_waiting.append(trips[id])
			trips.erase(id)
	for id: int in alive:
		if not trips.has(id) and not _waiting.is_empty():
			trips[id] = _waiting.pop_front()


func work(id: int, amount: float) -> void:
	var trip := trips[id]
	trip.progress += amount
	if trip.progress >= 1.0:
		trip.progress = 0.0
		trip.step += 1
		if trip.step >= stops(trip).size():
			trips.erase(id)
			done += 1


func is_finished() -> bool:
	return total > 0 and done >= total


# --- Lire une ronde --------------------------------------------------------

func stops(trip: Trip) -> Array:
	return _world.map.rounds[trip.job].options[trip.option].stops


func job_name(trip: Trip) -> String:
	return MapScore.JOBS[trip.job].nom


func deed(trip: Trip, step: int) -> Array:
	return DEEDS[MapScore.JOBS[trip.job].id][step]


func place_name(trip: Trip, step: int) -> String:
	return _places[stops(trip)[step]].nom


func middle(trip: Trip) -> Vector3:
	return (_places[stops(trip)[trip.step]].middle as Transform3D).origin


## Devant la façade : c'est là que les bots se placent.
func front(trip: Trip) -> Vector3:
	return _front(stops(trip)[trip.step])


func _front(key: String) -> Vector3:
	var place := _places[key]
	var at: Vector3 = place.middle * Vector3(0, 0, place.half.y + AROUND * 0.5)
	return Vector3(at.x, _world.ground_at(at.x, at.z), at.z)


## Toutes les étapes possibles sur cette carte.
func fronts() -> Array[Vector3]:
	var keys: Dictionary[String, Vector3] = {}
	for job: int in MapScore.JOBS.size():
		for option: int in _options(job):
			for key: String in _world.map.rounds[job].options[option].stops:
				keys[key] = _front(key)
	return keys.values()


## À l'intérieur, dessus ou tout autour du lieu de l'étape en cours.
func is_there(id: int, at: Vector3) -> bool:
	if not trips.has(id):
		return false
	var place := _places[stops(trips[id])[trips[id].step]]
	var to: Vector3 = (place.middle as Transform3D).affine_inverse() * at
	return absf(to.x) < place.half.x + AROUND and absf(to.z) < place.half.y + AROUND and absf(to.y) < 4.0


# --- Réseau --------------------------------------------------------------

func pack() -> Array:
	var rows: Array = [total, done]
	for id: int in trips:
		rows.append([id, trips[id].job, trips[id].option, trips[id].step, trips[id].progress])
	return rows


func unpack(rows: Array) -> void:
	total = rows[0]
	done = rows[1]
	trips.clear()
	for k: int in range(2, rows.size()):
		var trip := Trip.new()
		trip.job = rows[k][1]
		trip.option = rows[k][2]
		trip.step = rows[k][3]
		trip.progress = rows[k][4]
		trips[rows[k][0]] = trip
