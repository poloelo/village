extends SceneTree
## Combien de fois les villageois se croisent-ils ? Des parties entières simulées sur le réseau de chemins, sans loup.
## godot --headless --path . --script res://tools/mapgen_meet.gd -- [--seeds 52,63] [--games 200] [--settings res://carte_reglages.tres]

const PLAYERS: Array[int] = [2, 4, 6]
const SPEED: float = 4.0 ## m/s
const WORK: float = 8.0 ## s à chaque étape
const TICK: float = 0.5
const NEAR: float = 12.0 ## m : on se croise
const HOME: float = 40.0 ## m autour de la place
const APART: float = 25.0 ## m : il faut s'être quittés pour se croiser à nouveau

var _map: MapGenerator
var _ways: Dictionary[String, PackedVector2Array] = {} ## trajets entre deux lieux, un point tous les TICK
var _dice := RandomNumberGenerator.new()


func _init() -> void:
	var settings := (load(_text("--settings", "res://carte_reglages.tres")) as MapGenSettings).copy()
	var games := int(_text("--games", "200"))
	for text: String in _text("--seeds", str(settings.map_seed)).split(","):
		settings.map_seed = int(text)
		_map = MapGenerator.make(settings)
		_ways.clear()
		for count: int in PLAYERS:
			_dice.seed = 1
			var met := 0.0
			var alone := 0
			var close := 0.0
			var outside := 0.0
			for _game: int in games:
				var found := _play(count, settings.day_length)
				met += found.x
				close += found.y
				outside += found.z
				alone += int(found.x == 0.0)
			print("graine %d, %d villageois : %.1f rencontres par partie (dont %.1f loin de la place), soit une toutes les %.0f s pour chacun ; %.0f %% du temps avec quelqu'un à moins de 30 m ; %.0f %% des parties sans aucune rencontre" % [
				settings.map_seed, count, met / games, outside / games, settings.day_length / maxf(met / games * 2.0 / count, 0.01), close / games * 100.0, alone * 100.0 / games])
	quit()


## Une partie : rencontres, part du temps où un villageois a quelqu'un près de lui, rencontres loin de la place.
func _play(count: int, seconds: float) -> Vector3:
	var tracks: Array[PackedVector2Array] = []
	var ticks := int(seconds / TICK)
	for _who: int in count:
		var track := PackedVector2Array()
		var here := "place"
		while track.size() < ticks:
			var job: Dictionary = _map.rounds[_dice.randi() % _map.rounds.size()]
			var option: Variant = job.options[_dice.randi() % job.options.size()]
			if option == null:
				continue
			for stop: String in option.stops:
				track.append_array(_way(here, stop))
				here = stop
				for _k: int in int(WORK / TICK):
					track.append(Vector2(_map.places[stop].x, _map.places[stop].y) * MapBase.CELL_M)
		tracks.append(track)
	var met := 0
	var outside := 0
	var square := Vector2(_map.cx, _map.cy) * MapBase.CELL_M
	var close := 0
	var apart: Dictionary[Vector2i, bool] = {} # au départ, tous ensemble sur la place
	for t: int in ticks:
		var near: Dictionary[int, bool] = {}
		for a: int in count:
			for b: int in range(a + 1, count):
				var gap := tracks[a][t].distance_to(tracks[b][t])
				var pair := Vector2i(a, b)
				if gap > APART:
					apart[pair] = true
				elif gap < NEAR and apart.get(pair, false):
					apart[pair] = false
					met += 1
					outside += int(tracks[a][t].distance_to(square) > HOME)
				if gap < 30.0:
					near[a] = true
					near[b] = true
		close += near.size()
	return Vector3(met, float(close) / (ticks * count), outside)


## Le trajet le plus rapide, à l'allure du jeu.
func _way(from: String, to: String) -> PackedVector2Array:
	var key := from + ">" + to
	if not _ways.has(key):
		var made := PackedVector2Array()
		var found := _map._find_path(_map.places[from], _map.places[to], false)
		var late := 0.0
		if not found.is_empty():
			var path: PackedInt32Array = found.path
			for k: int in path.size() - 1:
				@warning_ignore("integer_division")
				var a := Vector2(path[k] % _map.w, path[k] / _map.w) * MapBase.CELL_M
				@warning_ignore("integer_division")
				var b := Vector2(path[k + 1] % _map.w, path[k + 1] / _map.w) * MapBase.CELL_M
				var long := a.distance_to(b)
				while late < long:
					made.append(a.lerp(b, late / long))
					late += SPEED * TICK
				late -= long
		_ways[key] = made
	return _ways[key]


func _text(key: String, fallback: String) -> String:
	var args := OS.get_cmdline_user_args()
	return args[args.find(key) + 1] if args.has(key) else fallback
