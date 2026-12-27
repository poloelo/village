class_name Moves
extends RefCounted
## Mouvements agiles d'un personnage simulé ici : saut, clôture, glissade, escalade, saut mural,
## réception. `tick` renvoie vrai quand le mouvement en cours déplace lui-même le personnage.
## Les trajets sans collisions (clôture, rebord) ne partent que si l'arrivée est libre.

enum Kind { FREE, VAULT, SLIDE, CLIMB, REACH, HANG, CLIMB_UP, ROLL }

const FORBIDDEN: StringName = &"infranchissable" ## groupe des murs qu'on ne franchit pas
const DECOR: int = 1
const ALL: int = 7
const RADIUS: float = 0.3
const JUMP_BUFFER: float = 0.12 ## s, saut demandé avant de toucher le sol
const COYOTE: float = 0.1 ## s, saut encore possible après un bord
const CLIMB_CLIP_SPEED: float = 0.5 ## m/s à cadence 1
const HANG_DROP: float = 1.75 ## m entre les pieds et le rebord
const CLIMB_UP_TIME: float = 0.75
const CLIMB_UP_RISE: Array[float] = [0.0, -0.02, -0.04, 0.064, 0.313, 0.615, 0.877, 1.032, 1.143, 1.254, 1.412, 1.595, 1.7, 1.726, 1.744, 1.75]
const CLIMB_UP_AHEAD: Array[float] = [0.0, 0.0, 0.0, 0.002, 0.006, 0.014, 0.025, 0.049, 0.115, 0.202, 0.315, 0.461, 0.56, 0.605, 0.637, 0.65]
const VAULT_RISE: float = 0.66
const ROLL_TIME: float = 0.62
const ROLL_SPEED: float = 3.6
const PIVOT_FROM: float = 2.5 ## m/s, vitesse à partir de laquelle un demi-tour se freine d'abord
const PIVOT_END: float = 0.9 ## m/s, vitesse à laquelle il se retourne
const PIVOT_TIME: float = 0.35 ## s au plus
const PIVOT_GRIP: float = 1.35 ## freinage multiplié pendant le demi-tour
const POSES: Dictionary[StringName, float] = {&"Jump": 0.42, &"WallJump": 0.45, &"Land": 0.38, &"RunStop": 0.48}

var kind := Kind.FREE
var pose: StringName = &"" ## geste qui accompagne le mouvement libre
var pose_time: float = 0.0
var pivoting: bool = false ## demi-tour en courant : il freine face à sa course avant de se retourner
var control: float = 1.0 ## prise sur sa trajectoire, réduite juste après un saut mural
var rescues: int = 0 ## fois où il a fallu le sortir du décor ; doit rester à 0
var done: Dictionary[StringName, int] = {} ## mouvements faits, pour les tests

var _p: Player
var _t: float = 0.0
var _length: float = 0.0
var _from: Vector3
var _to: Vector3
var _way: Vector3 ## vers le mur, ou sens du mouvement
var _speed: float = 0.0
var _middle: float = 1.0 ## distance entre le départ et la clôture
var _top: float = 0.0 ## hauteur du rebord
var _buffer: float = 0.0
var _off_floor: float = 0.0 ## s depuis le dernier appui
var _climb_left: float = 0.0
var _no_grab: float = 0.0
var _slide_rest: float = 0.0
var _peak: float = 0.0 ## point le plus haut depuis le dernier appui
var _in_air: bool = false
var _walls: Array[Array] = [] ## murs déjà utilisés : [corps, normale, distance du plan]
var _push := Vector3.ZERO ## coup reçu pendant un trajet, rendu à l'arrivée
var _was_wanted := Vector3.ZERO
var _safe: Vector3
var _inside: float = 0.0


func _init(player: Player) -> void:
	_p = player


func reset() -> void:
	kind = Kind.FREE
	pose = &""
	control = 1.0
	_buffer = 0.0
	_off_floor = 0.0
	_climb_left = _p.settings.climb_time
	_no_grab = 0.0
	_peak = _p.global_position.y
	_in_air = false
	_walls.clear()
	_push = Vector3.ZERO
	_safe = _p.global_position
	_inside = 0.0


func press_jump() -> void:
	_buffer = JUMP_BUFFER


## Gravité pendant un saut : plus forte si l'on a relâché Espace en montant, et en retombant.
func weight() -> float:
	if _p.is_on_floor() or _p.is_down() or _off_floor != INF:
		return 1.0
	if _p.velocity.y > 0.0:
		return _p.settings.jump_cut if pose == &"Jump" and _p.intent.short_jump else 1.0
	return _p.settings.fall_factor


## Clip du mouvement en cours, vide en mouvement libre.
func clip() -> StringName:
	match kind:
		Kind.VAULT: return &"Vault"
		Kind.SLIDE: return &"Slide"
		Kind.CLIMB: return &"Climb"
		Kind.REACH, Kind.HANG: return &"Hang"
		Kind.CLIMB_UP: return &"ClimbUp"
		Kind.ROLL: return &"Roll"
	return pose


func clip_pace() -> float:
	match kind:
		Kind.VAULT: return 0.5 / _length
		Kind.CLIMB: return maxf(_p.velocity.y, 0.0) / CLIMB_CLIP_SPEED
		Kind.CLIMB_UP: return CLIMB_UP_TIME / _length
	return 1.0


## Où regarde le corps pendant le mouvement.
func heading() -> Vector3:
	return _way


## Trajet sans collisions en cours.
func is_guided() -> bool:
	return kind in [Kind.VAULT, Kind.REACH, Kind.HANG, Kind.CLIMB_UP]


## Interrompt tout (choc, élimination) sans jamais laisser le personnage dans le décor.
func cancel() -> void:
	match kind:
		Kind.VAULT: _p.global_position = _from if _t < _length * 0.5 else _to
		Kind.CLIMB_UP: _p.global_position = _from if _t < _length * 0.6 else _to
		Kind.REACH: _p.global_position = _from
	kind = Kind.FREE
	pose = &""
	_no_grab = 0.4


## À terre : rien ne se prépare et la chute repart de zéro.
func rest() -> void:
	_peak = _p.global_position.y
	_in_air = not _p.is_on_floor()
	_buffer = 0.0
	_was_wanted = Vector3.ZERO


## Un coup fait lâcher le mur ; pendant un franchissement, il compte à l'arrivée.
func shoved(push: Vector3) -> void:
	if kind in [Kind.VAULT, Kind.CLIMB_UP]:
		_push += push
		return
	if kind != Kind.FREE:
		cancel()
	_p.velocity += push


func _slowness() -> float:
	return 1.0 / maxf(_p.settings.wolf_climb, 0.1) if _p.is_wolf else 1.0


func _count(title: StringName) -> void:
	done[title] = done.get(title, 0) + 1


func _start(new_kind: Kind, length: float = 0.0) -> void:
	kind = new_kind
	_t = _p.get_physics_process_delta_time() # on avance dès ce pas
	_length = length
	_from = _p.global_position
	pose = &""
	_count(StringName(Kind.keys()[new_kind]))


func _set_pose(title: StringName) -> void:
	pose = title
	pose_time = 0.0


# --- Boucle --------------------------------------------------------------

func tick(wanted: Vector3, delta: float) -> bool:
	_t += delta
	pose_time += delta
	_no_grab -= delta
	_slide_rest -= delta
	control = minf(control + delta * 4.0, 1.0)
	_land(wanted)
	_end_pose(wanted)
	match kind:
		Kind.FREE: _free_choices(wanted)
		Kind.HANG: _hang(wanted)
		Kind.CLIMB: _climb(wanted, delta)
		Kind.SLIDE:
			if _buffer > 0.0:
				_jump()
			elif _t >= _p.settings.slide_time or not _p.is_on_floor() or (_t > 0.1 and _flat(_p.get_real_velocity()).length() < _speed * 0.4):
				kind = Kind.FREE
				_slide_rest = 0.25
		Kind.ROLL:
			if _t >= ROLL_TIME or not _p.is_on_floor():
				kind = Kind.FREE
	_buffer -= delta
	_was_wanted = wanted
	match kind:
		Kind.FREE: return false
		Kind.SLIDE, Kind.ROLL:
			if wanted != Vector3.ZERO:
				_way = _way.slerp(wanted.normalized(), 1.0 - exp(-2.0 * delta)) if _way.dot(wanted) > -0.9 else _way
			var speed := _speed if kind == Kind.SLIDE else ROLL_SPEED
			_p.velocity = _way * speed + Vector3.UP * (_p.velocity.y + _p.get_gravity().y * delta)
			_p.move_and_slide()
		Kind.CLIMB:
			_p.velocity = _way * 0.8 + Vector3.UP * _climb_speed()
			_p.move_and_slide()
		_: _follow(delta)
	return true


## Suit l'appui au sol et reçoit les chutes.
func _land(wanted: Vector3) -> void:
	if kind != Kind.FREE and kind != Kind.ROLL and kind != Kind.SLIDE:
		_peak = _p.global_position.y
		_in_air = true
		_off_floor = INF
		return
	if not _p.is_on_floor():
		_off_floor += _p.get_physics_process_delta_time()
		_in_air = true
		_peak = maxf(_peak, _p.global_position.y)
		return
	var drop := _peak - _p.global_position.y
	_peak = _p.global_position.y
	_off_floor = 0.0
	_climb_left = _p.settings.climb_time
	_walls.clear()
	control = 1.0
	if not _in_air:
		return
	_in_air = false
	if pose == &"Jump" or pose == &"WallJump":
		pose = &""
	if kind != Kind.FREE:
		return
	if drop >= _p.settings.big_fall and wanted != Vector3.ZERO:
		_way = wanted.normalized()
		_start(Kind.ROLL)
	elif drop >= _p.settings.big_fall or (drop > 0.4 and wanted == Vector3.ZERO):
		_set_pose(&"Land")
		if drop >= _p.settings.big_fall:
			_count(&"LAND")


func _end_pose(wanted: Vector3) -> void:
	if kind != Kind.FREE:
		return
	if pivoting and (pose != &"RunStop" or pose_time > PIVOT_TIME or wanted.dot(_way) > -0.1 or _p.velocity.dot(_way) < PIVOT_END):
		pivoting = false
		if pose == &"RunStop":
			pose = &""
	if _can_pivot(wanted):
		_way = _flat(_p.velocity).normalized()
		_set_pose(&"RunStop")
		pivoting = true
		_count(&"PIVOT")
	if pose != &"" and (pose_time >= POSES[pose] or (pose == &"RunStop" and wanted != Vector3.ZERO and not pivoting) \
			or (pose == &"Land" and wanted != Vector3.ZERO and pose_time >= 0.1)):
		pose = &""
	# Arrêt après une course : dérapage, abandonné dès qu'on repart.
	if wanted == Vector3.ZERO and _was_wanted != Vector3.ZERO and pose == &"" and _p.is_on_floor() \
			and _flat(_p.velocity).length() > 2.8:
		_set_pose(&"RunStop")
		_count(&"STOP")


## Le loup garde son demi-tour immédiat ; celui qui vise ou porte lourd aussi.
func _can_pivot(wanted: Vector3) -> bool:
	if pivoting or _p.is_wolf or _p.loaded or _p.charge >= 0.0 or _p.is_watching() or wanted == Vector3.ZERO or not _p.is_on_floor() or not pose in [&"", &"RunStop"]:
		return false
	var flat := _flat(_p.velocity)
	return flat.length() > PIVOT_FROM and flat.normalized().dot(wanted.normalized()) < -0.5


func _free_choices(wanted: Vector3) -> void:
	var on_floor := _p.is_on_floor()
	if _buffer > 0.0:
		if _off_floor <= COYOTE + 0.001:
			_jump()
			return
		if _try_wall_jump(wanted):
			return
	if _p.loaded:
		return
	if _p.intent.slide and on_floor and _slide_rest <= 0.0 and wanted != Vector3.ZERO and _flat(_p.velocity).length() > _p.settings.run_speed * 0.6:
		_way = _flat(_p.velocity).normalized()
		_speed = _flat(_p.velocity).length()
		_start(Kind.SLIDE)
		return
	if wanted == Vector3.ZERO:
		return
	if _p.intent.run and _try_vault(wanted.normalized()):
		return
	if not on_floor and _no_grab <= 0.0 and not _try_ledge(wanted.normalized()):
		_try_climb(wanted.normalized())


func _jump() -> void:
	kind = Kind.FREE
	_buffer = 0.0
	_off_floor = INF
	_in_air = true
	_peak = _p.global_position.y
	_p.velocity.y = sqrt(2.0 * _p.get_gravity().length() * _p.settings.jump_height * (0.5 if _p.loaded else 1.0))
	_set_pose(&"Jump")
	_count(&"JUMP")


# --- Clôture -------------------------------------------------------------

## Obstacle mince à hauteur de hanche, et de la place derrière.
func _try_vault(way: Vector3) -> bool:
	var at := _p.global_position
	var grounded := _p.is_on_floor()
	var reach := 1.05 if grounded else 0.6
	var low := at + Vector3.UP * (0.5 if grounded else 0.1)
	var front := _ray(low, low + way * reach)
	if front.is_empty() or not _is_wall(front) or -_flat(front.normal).normalized().dot(way) < 0.7:
		return false
	var beyond: Vector3 = front.position + way * 0.5
	var back := _ray(beyond, front.position - way * 0.02)
	if back.is_empty():
		return false # trop épais
	_middle = _flat((front.position + back.position) * 0.5 - at).length()
	var over := at + way * _middle
	var top := _ray(over + Vector3.UP * 1.6, over - Vector3.UP * 0.2)
	if _middle > 1.05 or top.is_empty():
		return false
	var height: float = top.position.y - at.y
	if height > 1.2 or height < (0.55 if grounded else 0.0):
		return false
	var above := at + Vector3.UP * (height + 0.4)
	if not _ray(above, above + way * (_middle + 0.7), 3).is_empty():
		return false
	for after: float in [1.0, 0.6]:
		var end := at + way * (_middle + after)
		var ground := _ray(end + Vector3.UP * 0.8, end - Vector3.UP * 1.5)
		if ground.is_empty() or ground.normal.y < 0.7 or not is_free(ground.position):
			continue
		_speed = maxf(_flat(_p.velocity).length(), 3.5)
		_way = way
		_start(Kind.VAULT, snappedf((_middle + after) / maxf(_speed, 4.0), 1.0 / Engine.physics_ticks_per_second) - 0.0001) # images entières, sinon il s'arrête un instant à la dernière
		_to = ground.position
		return true
	return false


# --- Escalade ------------------------------------------------------------

func _climb_speed() -> float:
	return _p.settings.climb_speed / _slowness()


func _wall_ahead(way: Vector3, height: float) -> Dictionary:
	var from := _p.global_position + Vector3.UP * height
	var hit := _ray(from, from + way * (RADIUS + 0.15))
	return hit if not hit.is_empty() and _is_wall(hit) and -_flat(hit.normal).normalized().dot(way) > 0.6 else {}


func _try_climb(way: Vector3) -> void:
	if _climb_left <= 0.0 or _p.velocity.y > _climb_speed():
		return
	var wall := _wall_ahead(way, 1.3)
	if wall.is_empty() or _wall_ahead(way, 0.4).is_empty() or _under_ceiling():
		return
	_way = -_flat(wall.normal).normalized()
	_start(Kind.CLIMB)


func _climb(wanted: Vector3, delta: float) -> void:
	_climb_left -= delta
	if _buffer > 0.0 and _try_wall_jump(-_way):
		return
	if wanted.dot(_way) < 0.3 or _climb_left <= 0.0:
		kind = Kind.FREE
		_no_grab = 0.15
	elif not _try_ledge(_way) and (_wall_ahead(_way, 0.4).is_empty() or _under_ceiling()):
		kind = Kind.FREE
		_no_grab = 0.15


func _under_ceiling() -> bool:
	var chest := _p.global_position + Vector3.UP
	return not _ray(chest, chest + Vector3.UP * 0.85).is_empty()


## Rebord à portée de mains, y compris celui d'un toit qui dépasse au-dessus de la tête.
func _try_ledge(way: Vector3) -> bool:
	var at := _p.global_position
	for ahead: float in [0.45, 0.7, 0.95]:
		var over := at + way * ahead
		var top := _ray(over + Vector3.UP * 2.2, over + Vector3.UP * 1.45)
		if top.is_empty() or top.normal.y < 0.7 or top.collider.is_in_group(FORBIDDEN):
			continue
		var height: float = top.position.y
		var low := Vector3(at.x, height - 0.06, at.z)
		var edge := _ray(low - way * 0.4, low + way * (ahead + 0.05))
		if edge.is_empty() or not _is_wall(edge):
			continue
		var out := _flat(edge.normal).normalized()
		if -out.dot(way) < 0.5:
			continue
		var hang: Vector3 = edge.position + out * (RADIUS + 0.01)
		hang.y = height - HANG_DROP
		if not is_free(hang):
			hang.y = at.y # rebord bas : les pieds restent près du sol
			if hang.y < height - HANG_DROP or not is_free(hang):
				continue
		var end := hang - out * 0.65
		end.y = height
		if not is_free(end) or not _ray(at + Vector3.UP, hang + Vector3.UP).is_empty():
			continue
		_way = -out
		_top = height
		_start(Kind.REACH, 0.12 * _slowness())
		_to = hang
		return true
	return false


func _hang(wanted: Vector3) -> void:
	if _p.intent.slide or wanted.dot(_way) < -0.3:
		kind = Kind.FREE
		_no_grab = 0.4
	elif (_buffer > 0.0 or (wanted.dot(_way) > 0.3 and _t > 0.1 * _slowness())) and is_free(_ledge_end()):
		_buffer = 0.0
		_start(Kind.CLIMB_UP, CLIMB_UP_TIME * _slowness())
		_to = _ledge_end()


func _ledge_end() -> Vector3:
	var end := _p.global_position + _way * CLIMB_UP_AHEAD[-1]
	end.y = _top
	return end


# --- Saut mural ----------------------------------------------------------

## Une fois par mur avant de retoucher le sol.
func _try_wall_jump(wanted: Vector3) -> bool:
	if _p.loaded or _p.is_wolf:
		return false
	var feet := _p.global_position
	if not _ray(feet + Vector3.UP * 0.1, feet - Vector3.UP * 0.35).is_empty():
		return false # presque au sol : la demande attend l'atterrissage
	var best := {}
	var nearest := INF
	for k: int in 8:
		var way := Vector3.FORWARD.rotated(Vector3.UP, k * PI / 4.0)
		var hit := _ray(feet + Vector3.UP * 0.9, feet + Vector3.UP * 0.9 + way * (RADIUS + 0.35))
		if hit.is_empty() or absf(hit.normal.y) > 0.2 or _is_used(hit):
			continue
		var distance := absf((feet + Vector3.UP * 0.9 - hit.position).dot(hit.normal))
		if distance < RADIUS + 0.2 and distance < nearest:
			nearest = distance
			best = hit
	if best.is_empty():
		return false
	var out := _flat(best.normal).normalized()
	_walls.append([best.collider_id, out, out.dot(best.position)])
	kind = Kind.FREE
	_buffer = 0.0
	_peak = feet.y
	var along := _flat(_p.velocity).slide(out) * 0.6
	if wanted.dot(out) < 0.0:
		along += wanted.slide(out)
	_p.velocity = out * _p.settings.wall_jump_push + along + Vector3.UP * sqrt(2.0 * _p.get_gravity().length() * _p.settings.wall_jump_height)
	_p.turn_to(out)
	control = -0.4 # s'éloigne du mur même si l'on pousse encore vers lui
	_no_grab = 0.2
	_set_pose(&"WallJump")
	_count(&"WALL_JUMP")
	return true


func _is_used(hit: Dictionary) -> bool:
	var out := _flat(hit.normal).normalized()
	return _walls.any(func(wall: Array) -> bool:
		return wall[0] == hit.collider_id and out.dot(wall[1]) > 0.9 and absf(out.dot(hit.position) - wall[2]) < 0.3)


# --- Trajets sans collisions ---------------------------------------------

func _follow(delta: float) -> void:
	var before := _p.global_position
	var s := clampf(_t / maxf(_length, 0.001), 0.0, 1.0)
	var at := _to
	match kind:
		Kind.VAULT:
			var whole := _flat(_to - _from).length()
			at = _from + _way * whole * s
			# Le sommet de la courbe tombe au-dessus de la clôture.
			var crossing := _middle / whole
			var arc := s / crossing * 0.5 if s < crossing else 0.5 + (s - crossing) / (1.0 - crossing) * 0.5
			at.y = lerpf(_from.y, _to.y, s) + VAULT_RISE * pow(maxf(sin(PI * arc), 0.0), 0.9)
		Kind.REACH: # d'abord vers l'extérieur, puis vers le haut : le toit ne gêne pas
			at = _from.lerp(_to, minf(s * 2.0, 1.0))
			at.y = lerpf(_from.y, _to.y, maxf(s * 2.0 - 1.0, 0.0))
		Kind.CLIMB_UP:
			var step := s * (CLIMB_UP_RISE.size() - 1)
			var k := mini(int(step), CLIMB_UP_RISE.size() - 2)
			at = _from + _way * lerpf(CLIMB_UP_AHEAD[k], CLIMB_UP_AHEAD[k + 1], step - k)
			at.y = _from.y + lerpf(CLIMB_UP_RISE[k], CLIMB_UP_RISE[k + 1], step - k) * (_top - _from.y) / HANG_DROP
	_p.global_position = at
	_p.velocity = (at - before) / delta
	if s < 1.0 or kind == Kind.HANG:
		return
	match kind:
		Kind.REACH:
			_start(Kind.HANG)
		Kind.VAULT, Kind.CLIMB_UP:
			_p.velocity = (_way * (_speed if kind == Kind.VAULT else 1.2)) + _push
			_push = Vector3.ZERO
			kind = Kind.FREE
			_off_floor = 0.0
			_in_air = false
			_peak = _p.global_position.y


# --- Ne jamais rester dans le décor --------------------------------------

## Filet de sécurité : enfoncé dans le décor, il revient à son dernier appui sûr.
func check_inside(delta: float) -> void:
	if is_guided():
		return
	if is_free(_p.global_position + Vector3.UP * 0.05, DECOR, 0.08):
		_inside = 0.0
		if _p.is_on_floor():
			_safe = _p.global_position
		return
	_inside += delta
	if _inside > 0.25:
		rescues += 1
		_p.place(_safe)


## Place pour le personnage debout à cet endroit.
func is_free(at: Vector3, mask: int = ALL, shrink: float = 0.03) -> bool:
	var body := CapsuleShape3D.new()
	body.radius = RADIUS - shrink
	body.height = 1.8 - shrink * 2.0
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = at + Vector3.UP * 0.9
	query.collision_mask = mask
	query.exclude = [_p.get_rid()]
	return _p.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _is_wall(hit: Dictionary) -> bool:
	return absf(hit.normal.y) < 0.2 and not hit.collider.is_in_group(FORBIDDEN)


func _ray(from: Vector3, to: Vector3, mask: int = DECOR) -> Dictionary:
	return _p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, mask))


func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)
