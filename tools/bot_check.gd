extends Node
## Test automatique : des manches de bots enchaînées. Sans fenêtre et en accéléré :
## godot --headless --fixed-fps 60 --path . -- --solo=4 --part=bots --check=. [--rounds=5] [--level=1]

var _s: Session
var _hits: int = 0
var _stuns: int = 0
var _throws: int = 0
var _hp: int = 0
var _stun: float = 0.0
var _capture: float = 0.0
var _places: Dictionary[int, Array] = {} ## [repère, pas physiques sans avancer]
var _worst: float = 0.0
var _up: Dictionary[int, int] = {} ## montées sur un toit, par joueur
var _high: Dictionary[int, bool] = {}
var _downs: int = 0
var _inside: int = 0 ## pas physiques de suite dans le décor
var _worst_inside: int = 0
var _last_held: Dictionary[int, Prop] = {}


func _ready() -> void:
	_s = get_parent()
	_run()


func _run() -> void:
	while not _s.running:
		await get_tree().physics_frame
	for number: int in int(Session.arg("rounds", "5")):
		if number > 0:
			_s.solo.restart()
		_hits = 0
		_stuns = 0
		_throws = 0
		_hp = 6
		_stun = 0.0
		_capture = 0.0
		_worst = 0.0
		_places.clear()
		_up.clear()
		_high.clear()
		_downs = 0
		_worst_inside = 0
		for player: Player in _s.players.values():
			player.throw_released.connect(_on_throw.bind(player))
		var frames := 0
		var limit := int(60 * (_s.game.time_left + 10.0))
		while _s.game.phase == Round.Phase.PLAY and frames < limit:
			await get_tree().physics_frame
			frames += 1
			_measure()
			if Session.arg("journal") != "" and frames % 60 == 0:
				_log(frames)
		var stuck := 0
		var rescues := 0
		for player: Player in _s.players.values():
			stuck += (player.controller as Bot).stuck_count
			rescues += player.moves.rescues
		var wolf_up: int = _up.get(_s.game.wolf, 0)
		print("manche %s | %3.0f s | %s | coups %d, lancers %d, assommages %d, jauge max %.0f %% | pas de côté %d, plus long blocage %.1f s | toits : villageois %d montées, loup %d, descentes %d | dans le décor %.2f s, secours %d" % [
			"finie" if _s.game.phase == Round.Phase.OVER else "BLOQUÉE", frames / 60.0, _s.game.result,
			_hits, _throws, _stuns, _capture * 100.0, stuck, _worst,
			_up.values().reduce(func(a: int, b: int) -> int: return a + b, 0) - wolf_up, wolf_up, _downs, _worst_inside / 60.0, rescues])
	get_tree().quit()


func _measure() -> void:
	_worst_inside = maxi(_worst_inside, _inside)
	var game := _s.game
	var hp := 0
	for id: int in game.order:
		if id != game.wolf:
			hp += game.hp[id]
	_hits += int(hp < _hp)
	_stuns += int(game.stun_left > _stun)
	_capture = maxf(_capture, game.capture)
	_hp = hp
	_stun = game.stun_left
	var inside := false
	for player: Player in _s.players.values():
		if not player.moves.is_guided() and not player.moves.is_free(player.global_position + Vector3.UP * 0.05, 1, 0.08):
			inside = true
		if player.is_on_floor():
			var high := player.global_position.y > 2.5
			if high != _high.get(player.peer, false):
				_high[player.peer] = high
				if high:
					_up[player.peer] = _up.get(player.peer, 0) + 1
				else:
					_downs += 1
		if _s.held_by(player) != null:
			_last_held[player.peer] = _s.held_by(player)
		var wants := player.intent.direction != Vector3.ZERO and not player.is_down()
		var place: Array = _places.get_or_add(player.peer, [player.global_position, 0])
		if not wants or player.global_position.distance_to(place[0]) > 0.6:
			place[0] = player.global_position
			place[1] = 0
		else:
			place[1] += 1
			_worst = maxf(_worst, place[1] / 60.0)
	_inside = _inside + 1 if inside else 0


## --journal : une ligne par seconde, pour comprendre ce que font les bots.
func _log(frames: int) -> void:
	var line := "%3d s" % (frames / 60.0)
	for player: Player in _s.players.values():
		var bot := player.controller as Bot
		var held := _s.held_by(player)
		var seen: Array[String] = []
		for id: int in bot.people:
			if bot.now - bot.people[id].time < 4.0:
				seen.append("%d à %.0f m" % [id, bot.flat_distance(bot.people[id].at)])
		line += " | %s%d (%.0f,%.0f) %s charge %.1f PV %d voit %s" % ["L" if player.is_wolf else "V", player.peer,
			player.global_position.x, player.global_position.z, held.name if held != null else "-", player.charge,
			_s.game.hp[player.peer], ", ".join(seen)]
	print("j ", line, " | assommé %.1f jauge %.1f" % [_s.game.stun_left, _s.game.capture])


func _on_throw(way: Vector3, power: float, thrower: Player) -> void:
	_throws += 1
	if Session.arg("tirs") == "":
		return
	var prop := _s.held_by(thrower) # la demande part juste après ce signal
	if prop == null:
		prop = _last_held.get(thrower.peer)
	if prop == null:
		return
	var wolf := _s.players[_s.game.wolf]
	var to := (wolf.global_position - thrower.global_position) * Vector3(1, 0, 1)
	var text := "tir %s à %.1f m, force %.2f, écart de visée %.0f°, hausse %.0f°, loup à %.1f m/s" % [prop.name, to.length(), power,
		rad_to_deg(to.signed_angle_to(way * Vector3(1, 0, 1), Vector3.UP)), rad_to_deg(asin(way.y)), wolf.velocity.length()]
	var nearest := INF
	var when := 0
	var fast := 0.0
	var stunned := false
	for frame: int in 70:
		await get_tree().physics_frame
		if not is_instance_valid(wolf):
			return
		var gap := (prop.global_position - wolf.global_position - Vector3.UP * 0.9).length()
		if gap < nearest:
			nearest = gap
			when = frame
			fast = (prop.linear_velocity - wolf.velocity).length()
		stunned = stunned or _s.game.stun_left > 0.0
	print("%s | au plus près %.2f m après %.2f s, vitesse relative %.1f | %s" % [text, nearest, when / 60.0, fast, "ASSOMMÉ" if stunned else "raté"])
