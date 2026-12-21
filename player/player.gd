class_name Player
extends CharacterBody3D
## Personnage à la troisième personne, repris de « royaume ».
## Local : piloté au clavier. Distant : rejoue les états reçus du réseau.
## Touches physiques : ZQSD / WASD, Maj, Espace, E (prendre / lâcher), F (corde),
## clic droit maintenu (lancer), clic gauche (attaque), molette, Échap.

signal grab_pressed
signal rope_pressed
signal throw_released(direction: Vector3, power: float)
signal prop_pushed(prop: Prop, direction: Vector3, speed: float)

const ANIMS: Array[StringName] = [&"Idle", &"Walk", &"Run", &"Attack"]

@export_group("Déplacement")
@export var walk_speed: float = 1.4 ## m/s
@export var run_speed: float = 4.0
@export var acceleration: float = 12.0
@export var turn_speed: float = 10.0 ## vivacité du demi-tour
@export var jump_height: float = 0.9 ## m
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
@export var mouse_sensitivity: float = 0.0025
@export_group("Apparence")
@export var skin: Texture2D

var peer: int = 1
var is_local: bool = false
var carrying: bool = false ## tenu à jour par la session
var loaded: bool = false ## porte ou tire un objet lourd
var charge: float = -1.0 ## 0-1 pendant l'appui, -1 sinon
var buffer := NetBuffer.new()

var _zoom: float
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
	var paint: StandardMaterial3D = mesh.get_active_material(0).duplicate()
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	if skin != null:
		paint.albedo_texture = skin
	mesh.material_override = paint
	set_process_unhandled_input(is_local)
	if is_local:
		_camera.make_current()


func place(at: Vector3) -> void:
	global_position = at
	velocity = Vector3.ZERO
	reset_physics_interpolation()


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
	return _down_left > 0.0 or _tilt > 0.5


## Renversé par un objet lourd qui arrive dans cette direction.
func knock(direction: Vector3) -> void:
	if _down_left > 0.0:
		return
	_down_left = down_time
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

func _unhandled_input(event: InputEvent) -> void:
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_E: if not is_down(): grab_pressed.emit()
			KEY_F: if not is_down(): rope_pressed.emit()
			KEY_SPACE:
				if _air_time < 0.1 and not _attacking and not is_down():
					velocity.y = sqrt(2.0 * get_gravity().length() * jump_height * (0.5 if loaded else 1.0))
					_air_time = 1.0
	elif event is InputEventMouseMotion and captured:
		_arm.rotation.y = wrapf(_arm.rotation.y - event.relative.x * mouse_sensitivity, -PI, PI)
		_arm.rotation.x = clampf(_arm.rotation.x - event.relative.y * mouse_sensitivity, -1.4, 0.9)
	elif event is InputEventMouseButton:
		_mouse_button(event, captured)


func _mouse_button(event: InputEventMouseButton, captured: bool) -> void:
	if event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and carrying and not is_down():
			charge = 0.0
		elif not event.pressed and charge >= 0.0:
			throw_released.emit(aim(), charge)
			charge = -1.0
	elif event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: _zoom = maxf(_zoom / 1.12, camera_min)
			MOUSE_BUTTON_WHEEL_DOWN: _zoom = minf(_zoom * 1.12, camera_max)
			MOUSE_BUTTON_LEFT:
				if not captured:
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED # premier clic : reprendre la souris
				elif not _attacking and is_on_floor() and not carrying and not is_down():
					_attacking = true
					_anim.speed_scale = 1.0
					_anim.play(&"Attack")


## Direction voulue, relative à la caméra, à plat.
func _wanted_direction() -> Vector3:
	if _attacking or is_down():
		return Vector3.ZERO
	var keys := Vector3(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), 0,
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
	return keys.normalized().rotated(Vector3.UP, _arm.rotation.y)


# --- Joueur local --------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not is_local:
		_replay(delta)
		return
	_down_left = maxf(_down_left - delta, 0.0)
	_tilt = move_toward(_tilt, 1.0 if _down_left > 0.0 else 0.0, delta * 4.0)
	if charge >= 0.0:
		charge = minf(charge + delta / charge_time, 1.0) if carrying else -1.0
	var direction := _wanted_direction()
	var speed := run_speed if Input.is_physical_key_pressed(KEY_SHIFT) else walk_speed
	if loaded:
		speed *= heavy_factor
	var grip := acceleration * (0.25 if is_down() else 1.0)
	var flat := Vector3(velocity.x, 0, velocity.z).move_toward(direction * speed, grip * delta)
	velocity = Vector3(flat.x, velocity.y + get_gravity().y * delta, flat.z)
	move_and_slide()
	_push_props(direction * speed) # la vitesse voulue : la réelle est déjà freinée par le choc
	_air_time = 0.0 if is_on_floor() else _air_time + delta
	var look := direction
	if charge >= 0.0:
		look = aim() * Vector3(1, 0, 1) # on se tourne vers la cible en armant
	if look != Vector3.ZERO:
		_model.rotation.y = lerp_angle(_model.rotation.y, atan2(look.x, look.z), 1.0 - exp(-turn_speed * delta))
	_animate()
	_lie_down()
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
		maxi(ANIMS.find(StringName(_anim.current_animation)), 0), _anim.speed_scale]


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
