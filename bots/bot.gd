class_name Bot
extends Controller
## Joueur artificiel aux moyens humains : il ne connaît que ce qu'il a vu devant lui, avec
## un temps de réaction, tourne la tête à vitesse limitée et vise avec une erreur. Il ne
## touche qu'aux intentions du personnage. Les décisions sont dans WolfMind et VillagerMind.

const EYE := Vector3(0, 1.6, 0)
const THINK_EVERY: float = 0.1 ## s


## Souvenir d'un joueur ou d'un objet.
class Sight:
	var at: Vector3
	var velocity: Vector3
	var time: float
	var held: int = -1 ## objet que ce joueur tenait
	var holder: int = 0 ## joueur qui tenait cet objet

	## Où il est sans doute, en prolongeant un peu son mouvement.
	func guess(now: float) -> Vector3:
		return at + velocity * Vector3(1, 0, 1) * minf(now - time, 0.6)


static var frozen: bool = false

var still: bool = false ## cible immobile du bac à sable
var prefers_rope: bool = false
var profile: BotProfile
var session: Session
var yard: YardMap
var now: float = 0.0 ## s, ne compte pas pendant que les bots sont figés
var people: Dictionary[int, Sight] = {}
var things: Dictionary[int, Sight] = {}
var blocked: bool = false ## destination abandonnée après plusieurs blocages
var ignored_prop: Prop ## objet à ramasser : on ne saute pas par-dessus
var stuck_count: int = 0 ## pour les tests

var _mind: RefCounted
var _pending: Array[Array] = [] ## [instant, est un joueur, id, Sight] pas encore perçus
var _reaction: float = 0.3
var _next_think: float = 0.0
var _spots_seen: PackedFloat32Array = []
var _search_goal: int = -1
var _search_since: float = 0.0
# Déplacement
var _moving: bool = false
var _run: bool = false
var _goal: Vector3
var _path: PackedVector3Array = []
var _path_goal := Vector3.INF
var _path_time: float = -INF
var _path_jumps: bool = true
var _step: int = 0
var _mark: Vector3
var _mark_time: float = 0.0
var _fails: int = 0
var _dodge: Vector3
var _dodge_until: float = 0.0
# Regard
var _look: Vector3 ## point regardé
var _has_look: bool = false
var _error := Vector2.ZERO
var _next_error: float = 0.0
var _scan_yaw: float = 0.0
var _next_scan: float = 0.0


func _ready() -> void:
	_next_think = randf() * THINK_EVERY
	_spots_seen.resize(yard.points.size())
	_spots_seen.fill(-30.0)
	player.was_hurt.connect(_on_hurt)


func think(intent: Intent, delta: float) -> void:
	intent.clear_pulses()
	if frozen or still or session.game.phase != Round.Phase.PLAY or player.dead:
		intent.direction = Vector3.ZERO
		intent.use = false
		return # la charge en cours reste : la relâcher lancerait l'objet
	now += delta
	if _mind == null:
		_mind = WolfMind.new(self) if player.is_wolf else VillagerMind.new(self)
		_scan_yaw = intent.yaw
	_notice()
	if now >= _next_think:
		_next_think = now + THINK_EVERY
		_watch()
		if not player.is_down():
			_moving = false
			_has_look = false
			ignored_prop = null
			_mind.decide()
	_walk(intent)
	_turn(intent, delta)


# --- Voir et se souvenir -------------------------------------------------

func sees(at: Vector3, reach: float) -> bool:
	var eye := player.global_position + EYE
	var to := at - eye
	var ahead := player.intent.aim() * Vector3(1, 0, 1)
	return to.length() < reach and rad_to_deg((to * Vector3(1, 0, 1)).angle_to(ahead)) < profile.view_half_angle \
		and yard.clear(eye, at)


func _watch() -> void:
	for id: int in session.players:
		var other := session.players[id]
		if other != player and not other.dead and (sees(other.global_position + Vector3.UP * 1.5, profile.view_range) \
				or sees(other.global_position + Vector3.UP * 0.5, profile.view_range)):
			var held := session.held_by(other)
			_observe(true, id, other.global_position, other.velocity, held.id if held != null else -1, 0)
		elif people.has(id) and now - people[id].time > 1.0 and sees(people[id].at + Vector3.UP, 12.0):
			people[id].velocity = Vector3.ZERO
			people[id].time = minf(people[id].time, now - 10.0) # il n'est plus là
	for prop: Prop in session.props:
		if sees(prop.global_position + Vector3.UP * 0.2, 18.0):
			_observe(false, prop.id, prop.global_position, prop.linear_velocity, -1, prop.holder.peer if prop.holder != null else 0)
		elif things.has(prop.id) and now - things[prop.id].time > 1.0 and sees(things[prop.id].at + Vector3.UP * 0.2, 8.0):
			things.erase(prop.id)
	for k: int in yard.points.size():
		if now - _spots_seen[k] > 1.0 and sees(yard.points[k] + Vector3.UP, 13.0):
			_spots_seen[k] = now


func _observe(is_player: bool, id: int, at: Vector3, velocity: Vector3, held: int, holder: int) -> void:
	var sight := Sight.new()
	sight.at = at
	sight.velocity = velocity
	sight.time = now
	sight.held = held
	sight.holder = holder
	_pending.append([now, is_player, id, sight])


## Ce qui a été vu n'entre en mémoire qu'après le temps de réaction.
func _notice() -> void:
	while not _pending.is_empty() and _pending[0][0] <= now - _reaction:
		var item: Array = _pending.pop_front()
		if item[1]:
			people[item[2]] = item[3]
		else:
			things[item[2]] = item[3]
		_reaction = randf_range(profile.reaction_min, profile.reaction_max)


## Un coup reçu apprend d'où il vient.
func _on_hurt(push: Vector3) -> void:
	if not player.is_wolf:
		_observe(true, session.game.wolf, player.global_position - push.normalized() * 1.5, Vector3.ZERO, -1, 0)


func is_fresh(sight: Sight) -> bool:
	return sight != null and now - sight.time < profile.reaction_max + 0.3


func flat_distance(at: Vector3) -> float:
	return ((at - player.global_position) * Vector3(1, 0, 1)).length()


## Il faudrait grimper ou descendre pour l'atteindre.
func is_other_level(at: Vector3) -> bool:
	return absf(at.y - player.global_position.y) > 1.3


func is_high() -> bool:
	return player.global_position.y > YardMap.ROOF


# --- Chercher ------------------------------------------------------------

## Va voir l'endroit qu'il n'a pas vu depuis le plus longtemps, plutôt parmi les proches.
func search() -> void:
	if _search_goal < 0 or blocked or _spots_seen[_search_goal] > _search_since or now - _search_since > 15.0:
		var best := -INF
		var before := _search_goal
		for k: int in yard.points.size():
			var score := now - _spots_seen[k] - flat_distance(yard.points[k]) * 0.9 + randf() * 6.0
			if k != before and score > best:
				best = score
				_search_goal = k
		_search_since = now
		blocked = false
	go_to(yard.points[_search_goal], true)


## Reste sur place et regarde autour de lui.
func scan() -> void:
	if now >= _next_scan:
		_next_scan = now + randf_range(0.7, 1.4)
		_scan_yaw = player.intent.yaw + deg_to_rad(randf_range(60.0, 130.0)) * (1.0 if randf() < 0.7 else -1.0)
	look_at_point(player.global_position + EYE + Vector3.FORWARD.rotated(Vector3.UP, _scan_yaw) * 5.0)


# --- Se déplacer ---------------------------------------------------------

func go_to(goal: Vector3, run: bool) -> void:
	_goal = goal
	_run = run
	_moving = true


func _walk(intent: Intent) -> void:
	intent.direction = Vector3.ZERO
	intent.run = _run
	if player.moves.is_guided() or player.moves.kind == Moves.Kind.CLIMB:
		intent.direction = player.moves.heading() # il finit ce qu'il a commencé
		_mark_time = now
		_mark = player.global_position
		_path_time = -INF
		return
	if not _moving or player.is_down():
		_mark_time = now
		_mark = player.global_position
		return
	var can_jump := not player.loaded
	if player.is_on_floor() and (_goal.distance_to(_path_goal) > 0.5 or now - _path_time > 1.0 or can_jump != _path_jumps):
		_path = yard.path(player.global_position, _goal, can_jump)
		_path_goal = _goal
		_path_time = now
		_path_jumps = can_jump
		_step = 0
	while _step < _path.size() and flat_distance(_path[_step]) < 0.3 and absf(_path[_step].y - player.global_position.y) < 0.8:
		_step += 1
	if _step >= _path.size():
		_mark_time = now
		return
	var to := (_path[_step] - player.global_position) * Vector3(1, 0, 1)
	var direction := to.normalized()
	if now < _dodge_until:
		direction = _dodge
	intent.direction = direction
	if _path[_step].y - player.global_position.y > 1.0: # le prochain point est sur un toit
		intent.jump = player.is_on_floor() and to.length() < 1.7
	elif player.is_on_floor():
		_cross_low_obstacle(intent, direction, to.length())
	_check_stuck(intent, direction)


## Quelque chose de bas, juste devant : une clôture se franchit en courant, le reste se saute.
func _cross_low_obstacle(intent: Intent, direction: Vector3, limit: float) -> void:
	var reach := minf((player.velocity * Vector3(1, 0, 1)).length() * 0.22 + 0.4, limit + 0.3)
	var hit := _ray(0.2, direction * reach)
	if hit.is_empty() or hit.collider == ignored_prop:
		return
	if hit.collider is StaticBody3D and not player.loaded and _ray(1.15, direction * (reach + 0.2)).is_empty():
		intent.run = true
		intent.jump = not _ray(0.9, direction * (reach + 0.2)).is_empty() and hit.collider.name != &"Clotures"
	elif _ray(0.5 if player.loaded else 0.95, direction * (reach + 0.2)).is_empty():
		intent.jump = true


func _ray(height: float, along: Vector3) -> Dictionary:
	var from := player.global_position + Vector3.UP * height
	var held := session.held_by(player)
	var skipped: Array[RID] = []
	if held != null:
		skipped.append(held.get_rid())
	return player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + along, 3, skipped))


## Il pousse sans avancer : pas de côté et saut, comme un joueur agacé.
func _check_stuck(intent: Intent, direction: Vector3) -> void:
	if now - _mark_time < 0.9:
		return
	if player.global_position.distance_to(_mark) < 0.35:
		stuck_count += 1
		_fails += 1
		_dodge = direction.rotated(Vector3.UP, randf_range(1.2, 2.2) * (1.0 if randf() < 0.5 else -1.0))
		_dodge_until = now + 0.45
		_path_time = -INF
		intent.jump = true
		if _fails >= 3:
			blocked = true
			_fails = 0
	else:
		_fails = 0
	_mark = player.global_position
	_mark_time = now


# --- Regarder ------------------------------------------------------------

func look_at_point(at: Vector3) -> void:
	_look = at
	_has_look = true


## Angle entre le regard et un point, à plat, en degrés.
func off_target(at: Vector3) -> float:
	var to := (at - player.global_position) * Vector3(1, 0, 1)
	return rad_to_deg(to.angle_to(player.intent.aim() * Vector3(1, 0, 1)))


func _turn(intent: Intent, delta: float) -> void:
	if now >= _next_error:
		_next_error = now + randf_range(0.4, 0.8)
		_error = Vector2(randfn(0.0, profile.aim_error), randfn(0.0, profile.aim_error * 0.5))
	var to := intent.direction
	if _has_look:
		to = _look - player.global_position - EYE
	elif to != Vector3.ZERO: # en marchant, il balaie un peu du regard
		to = to.rotated(Vector3.UP, sin(now * 1.7) * 0.6)
	if to.length() < 0.05:
		return
	var yaw := atan2(-to.x, -to.z) + deg_to_rad(_error.x)
	var pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.2, 0.9) + deg_to_rad(_error.y)
	# Rapide au loin, plus doux en approchant du but.
	var limit := deg_to_rad(profile.turn_rate) * delta
	var ease_in := minf(delta * 9.0, 1.0)
	intent.yaw = wrapf(intent.yaw + clampf(angle_difference(intent.yaw, yaw) * ease_in, -limit, limit), -PI, PI)
	intent.pitch += clampf((pitch - intent.pitch) * ease_in, -limit, limit)
