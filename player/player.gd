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

const ANIMS: Array[StringName] = [&"Idle", &"Walk", &"Run", &"Attack"]

@export_group("Déplacement")
@export var turn_speed: float = 10.0 ## vivacité du demi-tour
@export_group("Objets")
@export var charge_time: float = 1.2 ## secondes d'appui pour la force maximale
@export var heavy_factor: float = 0.5 ## vitesse en portant ou tirant un objet lourd
@export var down_time: float = 1.6 ## secondes au sol après un choc
@export_group("Animations")
@export var walk_anim_speed: float = 1.4
@export var run_anim_speed: float = 4.0
@export var blend_time: float = 0.2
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
var loaded: bool = false ## porte ou tire un objet lourd
var is_wolf: bool = false ## rôle et état fixés par la manche
var dead: bool = false
var speed_factor: float = 1.0
var attack_slow: float = 0.5
var attack_delay: float = 1.0
var capturing: bool = false ## maintient F près du loup assommé
var watched: Player ## joueur observé une fois éliminé
var props: Array[Prop] = []
var charge: float = -1.0 ## 0-1 pendant l'appui, -1 sinon
var buffer := NetBuffer.new()

var _zoom: float
var _paint: StandardMaterial3D
var _tint := Color.WHITE
var _flash: float = 0.0
var _hp: int = 0
var _last_attack: float = -INF
var _was_using: bool = false
var _was_charging: bool = false
var _air_time: float = 0.0
var _attacking: bool = false
var _down_left: float = 0.0
var _tilt: float = 0.0 ## 0 debout, 1 allongé

@onready var _model: Node3D = $Model
@onready var _arm: SpringArm3D = $Arm
@onready var _camera: Camera3D = $Arm/Camera
@onready var _anim: AnimationPlayer = $Model.find_children("*", "AnimationPlayer")[0]


func _ready() -> void:
	_zoom = camera_distance
	_arm.spring_length = _zoom
	_arm.add_excluded_object(get_rid())
	_anim.playback_default_blend_time = blend_time
	_anim.animation_finished.connect(func(done: StringName) -> void:
		if done == &"Attack":
			_attacking = false)
	_anim.play(&"Idle")
	var mesh: MeshInstance3D = _model.find_children("*", "MeshInstance3D")[0]
	_paint = mesh.get_active_material(0).duplicate()
	_paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mesh.material_override = _paint
	intent.yaw = _arm.rotation.y
	intent.pitch = _arm.rotation.x
	if controller != null:
		controller.player = self
		add_child(controller)
	if is_me:
		show_view()


## Passe l'écran à la caméra de ce personnage.
func show_view() -> void:
	_camera.make_current()


func zoom(factor: float) -> void:
	_zoom = clampf(_zoom * factor, camera_min, camera_max)


func place(at: Vector3) -> void:
	global_position = at
	velocity = Vector3.ZERO
	reset_physics_interpolation()


func face(toward: Vector3) -> void:
	_model.rotation.y = atan2(toward.x, toward.z)
	intent.look_along(toward * Vector3(1, 0, 1))
	intent.pitch = -0.2
	_arm.rotation = Vector3(intent.pitch, intent.yaw, 0)


func dress(skin: Texture2D, tint: Color) -> void:
	_paint.albedo_texture = skin
	_tint = tint


## Une perte de PV fait clignoter le personnage sur tous les écrans.
func set_hp(points: int, fresh: bool) -> void:
	if points < _hp and not fresh:
		_flash = 1.0
	_hp = points


func set_dead(value: bool) -> void:
	dead = value
	collision_layer = 0 if dead else 4
	if dead:
		charge = -1.0


func revive() -> void:
	_down_left = 0.0
	_tilt = 0.0
	_attacking = false
	charge = -1.0


func hurt(push: Vector3) -> void:
	velocity += push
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


## Point devant la poitrine où l'objet porté est attiré ; monte et descend avec la visée.
func hold_point() -> Vector3:
	return global_position + facing() * 0.85 + Vector3.UP * (1.15 + clampf(aim().y, -0.6, 0.8) * 0.9)


func is_down() -> bool:
	return dead or _down_left > 0.0 or _tilt > 0.5


## Renversé par un objet lourd qui arrive dans cette direction.
func knock(direction: Vector3, seconds: float = 0.0) -> void:
	_down_left = maxf(_down_left, seconds if seconds > 0.0 else down_time)
	_attacking = false
	charge = -1.0
	velocity = direction * 2.5 + Vector3.UP * 1.5
	_model.rotation.y = atan2(-direction.x, -direction.z) # tombe en arrière


## Geste de lancer : l'attaque, accélérée.
func play_throw() -> void:
	_attacking = true
	_anim.play(&"Attack")
	_anim.speed_scale = 1.8


# --- Commandes -----------------------------------------------------------

## Transforme les intentions en gestes ; les demandes partent vers la session.
func _act() -> void:
	_arm.rotation = Vector3(intent.pitch, intent.yaw, 0)
	if is_down():
		charge = -1.0
	else:
		if intent.jump and _air_time < 0.1 and not _attacking:
			velocity.y = sqrt(2.0 * get_gravity().length() * settings.jump_height * (0.5 if loaded else 1.0))
			_air_time = 1.0
		if intent.grab:
			grab_pressed.emit()
		if intent.use and not _was_using:
			rope_pressed.emit()
		if intent.charge and not _was_charging and carrying:
			charge = 0.0
		elif not intent.charge and charge >= 0.0:
			throw_released.emit(aim(), charge)
			charge = -1.0
		if intent.strike and is_wolf and NetBuffer.now() - _last_attack >= attack_delay * 1000.0:
			_last_attack = NetBuffer.now()
			play_throw()
			attack_pressed.emit(aim())
	_was_using = intent.use
	_was_charging = intent.charge
	intent.clear_pulses()


## Direction voulue, à plat.
func _wanted_direction() -> Vector3:
	if is_down() or (_attacking and not is_wolf):
		return Vector3.ZERO
	return (intent.direction * Vector3(1, 0, 1)).limit_length(1.0)


# --- Personnage simulé ici -----------------------------------------------

func _physics_process(delta: float) -> void:
	_flash = maxf(_flash - delta * 2.5, 0.0)
	_paint.albedo_color = _tint.lerp(Color(1.0, 0.1, 0.05), _flash)
	if not simulated:
		_replay(delta)
		return
	if controller != null:
		controller.think(intent, delta)
	_act()
	_down_left = maxf(_down_left - delta, 0.0)
	_tilt = move_toward(_tilt, 1.0 if _down_left > 0.0 or dead else 0.0, delta * 4.0)
	if charge >= 0.0:
		charge = minf(charge + delta / charge_time, 1.0) if carrying else -1.0
	var direction := _wanted_direction()
	var speed := settings.run_speed if intent.run else settings.walk_speed
	speed *= speed_factor * (attack_slow if is_wolf and _attacking else 1.0)
	if loaded:
		speed *= heavy_factor
	var grip := settings.acceleration * (0.25 if is_down() else 1.0)
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(direction * speed, grip * delta)
	velocity = Vector3(flat.x, velocity.y + get_gravity().y * delta, flat.z)
	move_and_slide()
	_push_light_props(direction * speed)
	_push_props(direction * speed) # la vitesse voulue : la réelle est déjà freinée par le choc
	_air_time = 0.0 if is_on_floor() else _air_time + delta
	var look := direction
	if charge >= 0.0 or (is_wolf and _attacking):
		look = aim() * Vector3(1, 0, 1) # on se tourne vers la cible en armant
	if look != Vector3.ZERO:
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(look.x, look.z), 1.0 - exp(-turn_speed * delta))
	_animate()
	_lie_down()
	_arm.global_position = (watched if dead and is_instance_valid(watched) else self).global_position + Vector3.UP * 1.5
	_arm.spring_length = lerpf(_arm.spring_length, _zoom, 1.0 - exp(-12.0 * delta))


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


func _lie_down() -> void:
	_model.rotation.x = -_tilt * PI * 0.5
	_model.position.y = _tilt * 0.15


## La cadence suit la vitesse réelle : les pieds restent plantés.
func _animate() -> void:
	if _attacking:
		return
	var real := (get_real_velocity() * Vector3(1, 0, 1)).length()
	if _air_time > 0.12 or real < 0.15 or is_down():
		_anim.play(&"Idle")
		_anim.speed_scale = 1.0
	elif real > (walk_anim_speed + run_anim_speed) * 0.45:
		_anim.play(&"Run")
		_anim.speed_scale = real / run_anim_speed
	else:
		_anim.play(&"Walk")
		_anim.speed_scale = real / walk_anim_speed


# --- Réseau --------------------------------------------------------------

func net_state() -> Array:
	return [global_position, _model.rotation.y, _arm.rotation.y, _arm.rotation.x, _tilt,
		maxi(ANIMS.find(StringName(_anim.current_animation)), 0), _anim.speed_scale, capturing]


func _replay(_delta: float) -> void:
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
	_tilt = lerpf(a[4], b[4], w)
	_lie_down()
	_anim.play(ANIMS[clampi(a[5], 0, ANIMS.size() - 1)])
	_anim.speed_scale = a[6]
