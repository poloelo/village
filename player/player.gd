class_name Player
extends CharacterBody3D
## Personnage à la troisième personne, repris de « royaume ».
## Simulé ici : obéit à ses intentions (clavier ou bot). Sinon : rejoue les états du réseau.

signal grab_pressed
signal rope_pressed
signal throw_released(direction: Vector3, power: float)
signal attack_pressed(direction: Vector3)
signal was_hurt(push: Vector3)
signal prop_pushed(prop: Prop, direction: Vector3, speed: float)

const KNOCK_TIME: float = 0.62 ## s, durée de KnockBack
const GET_UP_TIME: float = 0.98 ## s, durée de GetUp, comprise dans le temps au sol
const WOLF_BODY: int = -1
const CROUCH_SPEED: float = 1.0 ## m/s, accroupi
const WALK_SPIN: float = 280.0 ## degrés par s, le corps se tourne en marchant
const RUN_SPIN: float = 480.0
const STILL_SPIN: float = 130.0
const STILL_GAP: float = 60.0 ## degrés entre le corps et la caméra avant de se tourner sur place
const STILL_AFTER: float = 0.1 ## s sans avancer avant l'attente : changer vite de côté ne la déclenche pas
const SPIN_GAIN: float = 40.0 ## rad par s²
const PIVOT_SPIN: float = 720.0 ## degrés par s, en sortant d'un demi-tour en courant
const OVERHEAD: float = 0.24 ## m, un gros objet se lance au-dessus des mains, sans toucher la tête
const STEP_HIGH: float = 0.32 ## m, marche ou pierre montée sans sauter
const BREATH: float = 0.8 ## s sans sprinter avant que l'endurance remonte
const SECOND_WIND: float = 0.3 ## part à retrouver pour repartir après l'avoir vidée
const BODIES: Array[PackedScene] = [preload("res://assets/perso/perso_meshy.glb")]
const WOLF: PackedScene = preload("res://assets/perso/perso.glb")
const STRIKE_TIME: float = 0.35 ## s pendant lesquelles frapper ralentit le loup

@export var alone: bool = false ## sans session ni manche : pose la scène dans un niveau, elle se joue au clavier
@export_group("Déplacement")
@export var turn_speed: float = 10.0 ## vivacité du demi-tour
@export_group("Objets")
@export var charge_time: float = 1.2 ## secondes d'appui pour la force maximale
@export var heavy_factor: float = 0.5 ## vitesse en portant ou tirant un objet lourd
@export var down_time: float = 1.6 ## secondes au sol après un choc
@export_group("Caméra")
@export var camera_distance: float = 3.5
@export var camera_min: float = 1.2
@export var camera_max: float = 7.0

var peer: int = 1
var simulated: bool = false ## calculé sur cette machine
var is_me: bool = false ## ma caméra, mon écran
var controller: Controller ## clavier ou bot, seulement si simulé ici
var intent := Intent.new()
var settings: Settings
var target: Prop ## objet à portée de main, tenu à jour par la session
var carrying: bool = false ## tenu à jour par la session
var held: Prop ## l'objet porté, tenu à jour par la session
var loaded: bool = false ## porte ou tire un objet lourd
var is_wolf: bool = false ## rôle et état fixés par la manche
var dead: bool = false
var speed_factor: float = 1.0
var attack_slow: float = 0.5
var attack_delay: float = 1.0
var capturing: bool = false ## maintient F près du loup assommé
var watched: Player ## joueur observé une fois éliminé
var props: Array[Prop] = []
var body: int = 0 ## numéro dans BODIES, ou WOLF_BODY ; fixé par la manche
var charge: float = -1.0 ## 0-1 pendant l'appui, -1 sinon
var buffer := NetBuffer.new()
var stamina: float = 1.0 ## 0-1
var sprinting: bool = false
var flying: bool = false ## outil de test : vole et traverse tout, voir `fly`
var moves: Moves ## mouvements agiles, seulement si simulé ici
var anim: PlayerAnim
var ground_speed: float = 0.0 ## m/s réellement parcourus à plat
var work: StringName = &"" ## geste en cours, parmi PlayerAnim.WORKS ; bouger l'arrête

var task: StringName = &"" ## geste de l'étape de ronde, tant qu'on y travaille ; fixé par la manche
var task_at: Vector3 ## ce qu'il regarde en travaillant

var _dust: StepDust
var _climbing_step: bool = false
var _zoom: float
var _view: Vector3 ## point suivi par la caméra
var _lag: float = 0.0
var _fov: float
var _paint: StandardMaterial3D
var _tint := Color.WHITE
var _flash: float = 0.0
var _hp: int = 0
var _last_attack: float = -INF
var _was_using: bool = false
var _spin: float = 0.0 ## rad par s, vitesse à laquelle le corps se tourne
var _turning_still: bool = false ## il se tourne sur place vers la caméra
var _unwinding: bool = false ## il ne vise plus, mais son corps n'a pas fini de se tourner vers sa course
var _still_for: float = 0.0 ## s sans avancer
var _calm: float = 0.0 ## s passées sans rien faire
var _turning: float = 0.0 ## s de retournement rapide restantes
var _was_charging: bool = false
var _let_go: float = 0.0 ## s avant que l'objet lancé quitte la main
var _power: float = 0.0
var _air_time: float = 0.0
var _landing := Vector3.ZERO ## dernier endroit survolé où se poser sans risque
var _exhausted: bool = false ## vidé : il faut relâcher et souffler avant de resprinter
var _breath: float = 0.0 ## s depuis le dernier sprint
var _strike_left: float = 0.0
var _down_left: float = 0.0
var _down_for: float = 0.0 ## s depuis le choc
var _had_prop: bool = false
var _grabbed_for: float = 0.0 ## s depuis la prise
var _throws: int = 0 ## gestes faits : un nombre qui change relance le geste chez les autres
var _strikes: int = 0

@onready var _model: Node3D = $Model
@onready var _arm: SpringArm3D = $Arm
@onready var _camera: Camera3D = $Arm/Camera


func _ready() -> void:
	if alone:
		_be_alone()
	_zoom = camera_distance
	_fov = _camera.fov
	_view = global_position + Vector3.UP * 1.5
	_arm.spring_length = _zoom
	_arm.add_excluded_object(get_rid())
	_wear()
	moves = Moves.new(self)
	intent.yaw = _arm.rotation.y
	intent.pitch = _arm.rotation.x
	if controller != null:
		controller.player = self
		add_child(controller)
	if is_me:
		show_view()


## Jouable tout seul : il se règle avec `reglages.tres` et obéit au clavier.
func _be_alone() -> void:
	simulated = true
	is_me = true
	if settings == null:
		settings = load("res://reglages.tres").duplicate()
	if controller == null:
		controller = Keyboard.new()


## Prépare le modèle en place : animations, peinture, ressorts.
func _wear() -> void:
	anim = PlayerAnim.make(_model)
	_dust = StepDust.make(_model, anim.motion)
	var mesh: MeshInstance3D = _model.find_children("*", "MeshInstance3D")[0]
	_paint = mesh.get_active_material(0).duplicate()
	_paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS if body == WOLF_BODY \
		else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mesh.set_surface_override_material(0, _paint) # la peau seulement : les yeux gardent leur matière


func set_body(number: int) -> void:
	if number == body:
		return
	body = number
	var fresh: Node3D = (WOLF if body == WOLF_BODY else BODIES[body]).instantiate()
	fresh.transform = _model.transform
	var place_in_tree := _model.get_index()
	remove_child(_model)
	_model.queue_free()
	fresh.name = "Model"
	_model = fresh
	add_child(fresh)
	move_child(fresh, place_in_tree)
	_wear()


## Passe l'écran à la caméra de ce personnage.
func show_view() -> void:
	_camera.make_current()


func zoom(factor: float) -> void:
	_zoom = clampf(_zoom * factor, camera_min, camera_max)


func place(at: Vector3) -> void:
	global_position = at
	velocity = Vector3.ZERO
	moves.reset()
	stamina = 1.0
	_exhausted = false
	sprinting = false
	anim.motion.restart()
	_view = at + Vector3.UP * 1.5
	reset_physics_interpolation()


func face(toward: Vector3) -> void:
	_model.rotation.y = atan2(toward.x, toward.z)
	intent.look_along(toward * Vector3(1, 0, 1))
	intent.pitch = -0.2
	_arm.rotation = Vector3(intent.pitch, intent.yaw, 0)


## Sans `skin`, le corps garde sa propre texture.
func dress(skin: Texture2D, tint: Color) -> void:
	if skin != null:
		_paint.albedo_texture = skin
	_tint = tint


## Une perte de PV fait clignoter le personnage sur tous les écrans.
func set_hp(points: int, fresh: bool) -> void:
	if points < _hp and not fresh:
		_flash = 1.0
		if points > 0:
			anim.act(&"Hit")
	_hp = points


func set_dead(value: bool) -> void:
	if value and not dead and simulated:
		moves.cancel()
		_down_for = 0.0
	dead = value
	collision_layer = 0 if dead else 4
	if dead:
		charge = -1.0


func revive() -> void:
	_down_left = 0.0
	_strike_left = 0.0
	charge = -1.0


func hurt(push: Vector3) -> void:
	moves.shoved(push)
	was_hurt.emit(push)


## Dernière position connue, sans le retard d'affichage : sert aux décisions de l'hôte.
func latest_position() -> Vector3:
	return global_position if simulated or buffer.is_empty() else buffer.latest()[0]


func latest_capturing() -> bool:
	return capturing if simulated or buffer.is_empty() else buffer.latest()[7]


## Direction du regard du personnage (son avant est +Z).
func facing() -> Vector3:
	return Vector3(sin(_model.rotation.y), 0, cos(_model.rotation.y))


func facing_yaw() -> float:
	return _model.rotation.y


## Direction visée par la caméra.
func aim() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT, _arm.rotation.x).rotated(Vector3.UP, _arm.rotation.y)


## Où l'objet porté est attiré : entre les deux mains, ou dans le dos si elles sont prises.
## Vrai pendant qu'il soulève l'objet qu'il vient de prendre.
func is_lifting() -> bool:
	return carrying and _grabbed_for < 0.8


func hold_point() -> Vector3:
	if PlayerAnim.HANDS_BUSY.has(anim.state):
		return global_position - facing() * 0.35 + Vector3.UP * 1.1
	if carrying and held != null and _grabbed_for < PlayerAnim.grab_time(loaded):
		return held.global_position # il attend que les mains arrivent
	if is_aiming():
		return anim.hands() + Vector3.UP * OVERHEAD if is_big() else anim.throwing_hand()
	return anim.hands()


func turn_to(toward: Vector3) -> void:
	_model.rotation.y = atan2(toward.x, toward.z)


func is_down() -> bool:
	return dead or (_down_left > 0.0 if simulated else anim.is_on_ground())


## Endurance vidée, pas encore de quoi resprinter.
func is_winded() -> bool:
	return _exhausted


## Accroupi tant que Ctrl est tenu, au sol. Pas le loup, ni en portant lourd, ni en armant un lancer.
func is_crouched() -> bool:
	return intent.crouch and not is_wolf and not loaded and charge < 0.0 and not is_down() and moves.kind == Moves.Kind.FREE and _air_time <= 0.12


## Renversé par un objet lourd qui arrive dans cette direction.
func knock(direction: Vector3, seconds: float = 0.0) -> void:
	_down_left = maxf(_down_left, seconds if seconds > 0.0 else down_time)
	_down_for = 0.0
	_strike_left = 0.0
	charge = -1.0
	_let_go = 0.0
	moves.cancel()
	anim.stop_act()
	velocity = direction * 2.5 + Vector3.UP * 1.5
	_model.rotation.y = atan2(-direction.x, -direction.z) # tombe en arrière


## Relâcher lance le geste ; l'objet part au bon moment, un peu plus tard.
func _start_throw() -> void:
	_throws += 1
	_power = charge
	_let_go = anim.release_throw(is_big(), charge)
	charge = -1.0


## Porte un objet à lancer à deux mains.
func is_big() -> bool:
	return held != null and held.lourd


## Clic droit les mains vides : il garde les yeux et le corps vers la visée, et court de côté ou à reculons.
func is_watching() -> bool:
	return anim.watching


## Arme un lancer, ou l'objet n'a pas encore quitté sa main.
func is_aiming() -> bool:
	return charge >= 0.0 or anim.is_letting_go()


func _play_strike() -> void:
	_strikes += 1
	_strike_left = STRIKE_TIME
	anim.act(&"WolfAttack")


# --- Commandes -----------------------------------------------------------

## Commence un geste de travail, si le personnage est libre et debout.
func start_work(title: StringName) -> void:
	if not is_down() and is_on_floor() and not carrying and moves.clip() == &"":
		if work == title: # déjà en cours : on le reprend du début
			anim.show_state(&"Idle", 1.0, 0.0)
		work = title


## Un geste s'arrête dès qu'on bouge ou qu'on agit ; terminé, il laisse la place au suivant.
func _keep_work() -> void:
	if task != &"" and anim.state == task and anim.elapsed >= anim.work_length(task) - PlayerAnim.FADE:
		anim.show_state(&"Idle", 1.0, 0.0) # il recommence
	if work == &"":
		return
	if intent.direction != Vector3.ZERO or intent.crouch or intent.jump or intent.grab or intent.use or intent.charge or intent.strike \
			or is_down() or carrying or capturing or _air_time > 0.12:
		work = &""
	elif anim.state == work and anim.elapsed >= anim.work_length(work) - PlayerAnim.FADE:
		work = PlayerAnim.NEXT_WORK.get(work, &"")


## Transforme les intentions en gestes ; les demandes partent vers la session.
func _act() -> void:
	_arm.rotation = Vector3(intent.pitch, intent.yaw, 0)
	if is_down():
		charge = -1.0
	else:
		if intent.jump:
			moves.press_jump()
		if intent.grab:
			grab_pressed.emit()
		if intent.use and not _was_using:
			rope_pressed.emit()
		if intent.charge and not _was_charging and carrying and _let_go <= 0.0:
			charge = 0.0
		elif not intent.charge and charge >= 0.0:
			_start_throw()
		if intent.strike and is_wolf and NetBuffer.now() - _last_attack >= attack_delay * 1000.0:
			_last_attack = NetBuffer.now()
			_play_strike()
			attack_pressed.emit(aim())
	anim.watching = intent.charge and not is_down() and not carrying and not is_aiming() and not is_wolf \
		and not flying and not capturing and task == &""
	_was_using = intent.use
	_was_charging = intent.charge


## Direction voulue, à plat.
func _wanted_direction() -> Vector3:
	if is_down():
		return Vector3.ZERO
	return (intent.direction * Vector3(1, 0, 1)).limit_length(1.0)


# --- Personnage simulé ici -----------------------------------------------

func _physics_process(delta: float) -> void:
	_flash = maxf(_flash - delta * 2.5, 0.0)
	_paint.albedo_color = _tint.lerp(Color(1.0, 0.1, 0.05), _flash)
	anim.motion.tune(settings)
	_dust.amount = settings.dust
	if not simulated:
		_replay(delta)
		return
	if controller != null:
		controller.think(intent, delta)
	_keep_work()
	_act()
	_down_left = maxf(_down_left - delta, 0.0)
	_down_for += delta
	_strike_left = maxf(_strike_left - delta, 0.0)
	if _let_go > 0.0:
		_let_go -= delta
		if _let_go <= 0.0:
			throw_released.emit(aim(), _power)
	if charge >= 0.0:
		charge = minf(charge + delta / charge_time, 1.0) if carrying else -1.0
	var direction := _wanted_direction()
	_spend_breath(direction, delta)
	var before := global_position
	if flying and is_down():
		fly(false)
	if flying:
		_fly(direction, delta)
	elif is_down():
		moves.rest()
		_walk(direction, delta)
	elif not moves.tick(direction, delta):
		_walk(direction, delta)
	var travel := (global_position - before) * Vector3(1, 0, 1) / delta
	ground_speed = 0.0 if flying else travel.length()
	if not flying:
		moves.check_inside(delta)
	_air_time = 0.0 if flying or is_on_floor() or _climbing_step else _air_time + delta
	_face(direction, delta)
	intent.clear_pulses()
	_turn_steps(travel, delta)
	anim.motion.way = direction
	_animate(delta)
	_follow_camera(delta)


## La caméra suit avec un léger retard, avale les marches, et s'ouvre un peu en sprintant.
func _follow_camera(delta: float) -> void:
	var goal := (watched if dead and is_instance_valid(watched) else self).global_position + Vector3.UP * 1.5
	var lag := 0.0 if is_aiming() or is_watching() else settings.camera_lag
	_lag = move_toward(_lag, lag, delta * 0.5)
	if _view.distance_to(goal) > 3.0 or _lag <= 0.001:
		_view = goal
	else:
		_view = _view.lerp(goal, 1.0 - exp(-delta / _lag))
	_arm.global_position = _view
	_arm.spring_length = lerpf(_arm.spring_length, _zoom, 1.0 - exp(-12.0 * delta))
	var fast := smoothstep(settings.run_speed, maxf(settings.sprint_speed, settings.run_speed + 0.1), ground_speed) if sprinting else 0.0
	_camera.fov = lerpf(_camera.fov, _fov + settings.camera_speed * fast, 1.0 - exp(-5.0 * delta))


## Commence ou arrête de voler. Arrêté dans un mur ou sous le sol, il revient au dernier endroit sûr.
func fly(on: bool) -> void:
	if on == flying or (on and is_down()):
		return
	if on:
		moves.cancel()
		_landing = global_position
	flying = on
	velocity = Vector3.ZERO
	if not on and not _can_land():
		global_position = _landing
		reset_physics_interpolation()
	moves.reset()


func _fly(direction: Vector3, delta: float) -> void:
	var way := direction + Vector3.UP * (float(intent.rise) - float(intent.crouch))
	velocity = velocity.lerp(way * settings.fly_speed * (3.0 if intent.run else 1.0), 1.0 - exp(-10.0 * delta))
	global_position += velocity * delta
	if _can_land():
		_landing = global_position


## Vrai s'il y a la place de tenir ici et un sol quelque part en dessous.
func _can_land() -> bool:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 500.0, 1)
	return moves.is_free(global_position + Vector3.UP * 0.05, 1, 0.08) and not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## Endurance : le sprint la vide, le reste la remplit après un court répit.
func _spend_breath(direction: Vector3, delta: float) -> void:
	sprinting = intent.sprint and not _exhausted and direction != Vector3.ZERO and not is_wolf and not carrying \
		and not loaded and not capturing and charge < 0.0 and not intent.crouch
	if sprinting and ground_speed > settings.walk_speed:
		stamina = maxf(stamina - delta / settings.sprint_time, 0.0)
		_breath = 0.0
		_exhausted = stamina <= 0.0
		return
	_breath += delta
	if _breath > BREATH:
		stamina = minf(stamina + delta / settings.sprint_rest, 1.0)
	if stamina >= SECOND_WIND and not intent.sprint:
		_exhausted = false


## Marche, course, sprint et chute libre. Il freine plus fort qu'il n'accélère.
func _walk(direction: Vector3, delta: float) -> void:
	var speed := settings.run_speed if intent.run else settings.walk_speed
	if sprinting:
		speed = maxf(settings.sprint_speed, speed)
	if is_crouched():
		speed = minf(CROUCH_SPEED, settings.walk_speed)
	speed *= speed_factor * (attack_slow if is_wolf and _strike_left > 0.0 else 1.0)
	if loaded:
		speed *= heavy_factor
	var flat := Vector3(velocity.x, 0, velocity.z)
	if is_on_floor() and not is_down() and not moves.pivoting:
		flat = _steer(flat, direction, delta)
	var brakes := is_on_floor() and (direction == Vector3.ZERO or flat.dot(direction) < 0.0 or flat.length() > speed + 0.1)
	var grip := settings.braking if brakes else settings.acceleration * _start_push(flat.length(), speed, direction)
	if moves.pivoting:
		grip *= Moves.PIVOT_GRIP
	grip *= 0.25 if is_down() else maxf(moves.control, 0.0)
	flat = flat.move_toward(direction * speed, grip * delta)
	velocity = Vector3(flat.x, velocity.y + get_gravity().y * moves.weight() * delta, flat.z)
	_climbing_step = _climb_step(flat, delta)
	if _climbing_step:
		velocity.y = 0.0
	move_and_slide()
	_push_light_props(direction * speed)
	_push_props(direction * speed) # la vitesse voulue : la réelle est déjà freinée par le choc


## En virage, l'élan tourne avec lui au lieu de se perdre. Au-delà de 120°, c'est un demi-tour : il freine.
func _steer(flat: Vector3, direction: Vector3, delta: float) -> Vector3:
	if direction == Vector3.ZERO or flat.length() < 0.5 or flat.normalized().dot(direction.normalized()) < -0.5:
		return flat
	var gap := flat.signed_angle_to(direction, Vector3.UP)
	var most := deg_to_rad(settings.steering) * delta
	return flat.rotated(Vector3.UP, clampf(gap, -most, most))


## Monte une marche : la capsule est soulevée juste assez pour rouler sur le bord. Décor seulement.
func _climb_step(flat: Vector3, delta: float) -> bool:
	if flat.length() < 0.2 or is_down() or not (is_on_floor() or _climbing_step):
		return false
	var way := flat.normalized()
	var feet := global_position
	var space := get_world_3d().direct_space_state
	var next := flat.length() * delta
	# Le bord : un rayon à plat trouve la face, un autre le dessus.
	for low: float in [0.03, 0.12, 0.22]:
		var from := feet + Vector3.UP * low
		var face := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + way * (Moves.RADIUS + next + 0.02), 1))
		if face.is_empty() or absf(face.normal.y) > 0.3 or face.collider.is_in_group(Moves.FORBIDDEN):
			continue
		var over: Vector3 = face.position + way * 0.03
		var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(over.x, feet.y + STEP_HIGH + 0.05, over.z), Vector3(over.x, feet.y, over.z), 1))
		if top.is_empty() or top.normal.y < 0.7:
			continue
		var high: float = top.position.y - feet.y
		if high < 0.02 or high > STEP_HIGH or not moves.is_free(top.position + way * 0.1 + Vector3.UP * 0.28): # la marche suivante ne compte pas
			continue
		var ahead := maxf(((face.position - feet) * Vector3(1, 0, 1)).length() - next, 0.0)
		var lift := high + sqrt(maxf(Moves.RADIUS * Moves.RADIUS - ahead * ahead, 0.0)) - Moves.RADIUS + 0.004
		if lift > 0.0 and not test_move(global_transform, Vector3.UP * lift):
			global_position.y += lift
		return true
	return false


## Nerveux au départ, puis de plus en plus doux en approchant de la vitesse voulue. Seulement au sol.
func _start_push(now: float, wanted: float, way: Vector3) -> float:
	if not is_on_floor() or loaded or is_down():
		return 1.0
	var ready := 0.0 if is_aiming() or is_watching() else clampf(facing().dot(way), 0.0, 1.0) # d'abord se tourner, puis pousser ; pas de côté : départ doux
	return lerpf(1.0, settings.start_boost, ready * clampf(1.0 - now / maxf(wanted, 0.1), 0.0, 1.0))


func _face(direction: Vector3, delta: float) -> void:
	var look := direction
	var quick := turn_speed
	if moves.kind != Moves.Kind.FREE:
		look = moves.heading()
		quick = turn_speed * 2.0
	elif moves.pose == &"WallJump":
		return
	elif moves.pivoting:
		_turning = 0.4
		_spin_to(moves.heading(), deg_to_rad(RUN_SPIN), SPIN_GAIN, delta)
		return
	elif is_watching():
		_turning = 0.0
		_spin_to(aim() * Vector3(1, 0, 1), deg_to_rad(PIVOT_SPIN), SPIN_GAIN * 2.0, delta)
		return
	elif _turning > 0.0 and direction != Vector3.ZERO: # sorti du demi-tour : il se retourne vite, mais avec de l'élan
		_turning -= delta
		_spin_to(direction, deg_to_rad(PIVOT_SPIN), SPIN_GAIN * 2.0, delta)
		return
	elif is_aiming() or (is_wolf and _strike_left > 0.0):
		look = aim() * Vector3(1, 0, 1) # on se tourne vers la cible en armant
	elif task != &"" and (task_at - global_position).length() > 1.0:
		look = (task_at - global_position) * Vector3(1, 0, 1)
	elif is_wolf:
		pass
	else:
		_face_smoothly(direction, delta)
		return
	_spin = 0.0
	if look != Vector3.ZERO:
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(look.x, look.z), 1.0 - exp(-quick * delta))


## En marchant, le corps tourne avec de l'élan et les jambes partent déjà dans la nouvelle direction.
## Immobile, il ne se tourne vers la caméra que si elle s'est assez éloignée.
func _face_smoothly(direction: Vector3, delta: float) -> void:
	var look := direction
	var top := deg_to_rad(RUN_SPIN if ground_speed > settings.walk_speed + 0.3 else WALK_SPIN)
	if direction == Vector3.ZERO:
		look = aim() * Vector3(1, 0, 1)
		top = deg_to_rad(STILL_SPIN)
		var gap := facing().angle_to(look)
		if not PlayerAnim.STILL.has(anim.state) or capturing or gap < deg_to_rad(4.0):
			_turning_still = false
		elif gap > deg_to_rad(STILL_GAP):
			_turning_still = true
		if not _turning_still:
			look = Vector3.ZERO
	else:
		_turning_still = false
		_turning = 0.0
	_spin_to(look, top, SPIN_GAIN, delta)


## Tourne le corps vers `look` en prenant et en perdant de l'élan ; sans direction, il finit de s'arrêter.
func _spin_to(look: Vector3, top: float, gain: float, delta: float) -> void:
	var wanted := 0.0
	if look != Vector3.ZERO:
		wanted = clampf(angle_difference(_model.rotation.y, atan2(look.x, look.z)) * turn_speed, -top, top)
	_spin = move_toward(_spin, wanted, gain * delta)
	_model.rotation.y = wrapf(_model.rotation.y + _spin * delta, -PI, PI)


## Un personnage bute contre les objets : on transmet la poussée à l'hôte.
func _push_props(wanted: Vector3) -> void:
	for k: int in get_slide_collision_count():
		var hit := get_slide_collision(k)
		var prop := hit.get_collider() as Prop
		if prop != null and hit.get_normal().y < 0.95: # au-delà, on est debout dessus
			var direction := (-hit.get_normal() * Vector3(1, 0, 1)).normalized()
			var speed := wanted.dot(direction)
			if speed > 0.2:
				prop_pushed.emit(prop, direction, speed)


## Les objets légers ne bloquent pas : on les bouscule, sans pouvoir monter dessus.
func _push_light_props(wanted: Vector3) -> void:
	if wanted.length() < 0.2:
		return
	for prop: Prop in props:
		var to := prop.global_position - global_position
		if prop.lourd or prop.holder != null or prop.is_linked() or to.y < -0.2 or to.y > 1.8:
			continue
		var flat := to * Vector3(1, 0, 1)
		if flat.length() < 0.6 and flat.dot(wanted) > 0.0:
			prop_pushed.emit(prop, (flat.normalized() + wanted.normalized()).normalized(), wanted.length())


## La cadence suit la vitesse réelle : les pieds restent plantés.
func _animate(delta: float) -> void:
	_still_for = _still_for + delta if ground_speed < 0.15 else 0.0
	var state := _choose_state(ground_speed)
	_calm = _calm + delta if PlayerAnim.REST.has(state) and not _turning_still and not is_aiming() and not is_watching() else 0.0
	var pace := 1.0
	if PlayerAnim.GAITS.has(state):
		pace = ground_speed
	elif state == moves.clip():
		pace = moves.clip_pace()
	anim.show_state(state, pace, delta)
	_dress_arms(delta)


## En visant, le corps regarde la cible : les jambes vont alors de côté ou à reculons.
func _turn_steps(travel: Vector3, delta: float) -> void:
	var angle := 0.0
	var sideways := (is_aiming() or is_watching()) and not is_wolf
	if sideways or _unwinding:
		angle = facing().signed_angle_to(travel, Vector3.UP) if travel.length() > 0.15 else anim.heading
	_unwinding = sideways or (_unwinding and absf(angle) > 0.1 and travel.length() > 0.15)
	anim.heading = rotate_toward(anim.heading, angle, delta * (14.0 if sideways or absf(anim.heading) > 0.15 else 2.0)) # la fin en douceur


func _choose_state(speed: float) -> StringName:
	if is_down():
		if _down_for < KNOCK_TIME:
			return &"KnockBack"
		return &"Down" if dead or _down_left > GET_UP_TIME else &"GetUp"
	if flying:
		return &"Fall"
	if moves.clip() != &"":
		return moves.clip()
	if _air_time > 0.12:
		return &"Fall"
	if task != &"" and speed < 0.3:
		return task
	if capturing and speed < 0.3:
		return &"Capture"
	if work != &"":
		return work
	var still := speed < 0.15
	if is_wolf:
		return &"WolfIdle" if still else &"WolfMove"
	if is_crouched():
		return &"CrouchIdle" if still else &"CrouchMove"
	if loaded:
		return &"HeavyIdle" if still else &"HeavyMove"
	if carrying:
		return &"CarryIdle" if still else &"CarryMove"
	return (&"LookIdle" if _calm > settings.look_after else &"Idle") if still and (_still_for > STILL_AFTER or anim.state != &"Move") else &"Move"


## Bras et prise : déduits de la même façon sur tous les écrans.
func _dress_arms(delta: float) -> void:
	if carrying and not _had_prop:
		anim.act(&"PickUp", PlayerAnim.GRAB_PACE[int(loaded)])
		anim.cancel_throw()
		_grabbed_for = 0.0
	_had_prop = carrying
	_grabbed_for += delta
	if carrying and _grabbed_for >= PlayerAnim.grab_time(loaded) and _grabbed_for - delta < PlayerAnim.grab_time(loaded):
		anim.pace_act(PlayerAnim.LIFT_PACE[int(loaded)]) # il se relève au rythme de l'objet
	anim.motion.carried = held if carrying and (is_big() or not is_aiming()) and not PlayerAnim.HANDS_BUSY.has(anim.state) and not PlayerAnim.ON_GROUND.has(anim.state) else null
	anim.motion.carry_time = PlayerAnim.grab_time(loaded)
	anim.motion.aim = aim()
	anim.show_hold(carrying, loaded, charge, is_big(), delta)


# --- Réseau --------------------------------------------------------------

func net_state() -> Array:
	return [global_position, _model.rotation.y, _arm.rotation.y, _arm.rotation.x, PlayerAnim.STATES.find(anim.state),
		anim.elapsed, anim.pace, capturing, charge, _throws, _strikes, anim.watching]


func _replay(delta: float) -> void:
	if buffer.is_empty():
		return
	var part := buffer.sample()
	var a: Array = part[0]
	var b: Array = part[1]
	var w: float = part[2]
	velocity = (b[0] - a[0]) / part[3]
	global_position = (a[0] as Vector3).lerp(b[0], w)
	_model.rotation.y = lerp_angle(a[1], b[1], w)
	_arm.rotation = Vector3(lerpf(a[3], b[3], w), lerp_angle(a[2], b[2], w), 0)
	var before := charge
	charge = a[8]
	anim.watching = a[11]
	_turn_steps(velocity * Vector3(1, 0, 1), delta)
	anim.motion.way = velocity * Vector3(1, 0, 1) if velocity.length() > 0.3 else Vector3.ZERO
	var state := PlayerAnim.STATES[clampi(a[4], 0, PlayerAnim.STATES.size() - 1)]
	var pace := lerpf(a[6], b[6], w) if a[4] == b[4] else float(a[6])
	anim.show_state(state, pace, delta, float(a[5]) + w * float(part[3]))
	if a[9] != _throws:
		_throws = a[9]
		anim.release_throw(is_big(), maxf(before, 0.0))
	if a[10] != _strikes:
		_strikes = a[10]
		anim.act(&"WolfAttack")
	_dress_arms(delta)
