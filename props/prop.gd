class_name Prop
extends RigidBody3D
## Script unique de tous les objets. Chez l'hôte, l'objet est simulé. Chez l'invité, il
## affiche l'état reçu, sauf l'objet que l'invité porte ou vient de lancer : celui-là est
## anticipé localement pour répondre sans retard, puis rejoint l'état de l'hôte.

@export var title: String = "objet"
@export_group("Propriétés")
@export var lourd: bool = false ## ralentit le porteur, fait tomber le joueur touché
@export var tranchant: bool = false ## sans effet dans ce test
@export var inflammable: bool = false ## sans effet dans ce test
@export var bruyant: bool = false ## sans effet dans ce test
@export var attachable: bool = false ## une corde peut s'y fixer
@export_group("Prise")
@export var poignets := Vector3(0.18, -0.05, 0.0) ## m, place des poignets depuis le centre : de côté, en hauteur, vers l'avant
@export_group("Corde")
@export var est_corde: bool = false ## cet objet relie deux objets attachables
@export var longueur: float = 2.5 ## m
@export_group("Lancer")
@export var throw_min: float = 2.5 ## m/s
@export var throw_max: float = 11.0
@export var knock_speed: float = 4.0 ## vitesse de choc qui renverse, si lourd

var id: int = -1
var session: Session
var holder: Player
var end_a: Prop ## pour une corde : objets reliés
var end_b: Prop
var buffer := NetBuffer.new()

var _start: Transform3D
var _last_velocity := Vector3.ZERO
var _ignored: Player ## dernier porteur, pas encore heurté par l'objet
var _ignored_until: float = 0.0
# Anticipation côté invité
var _grab_until: float = 0.0 ## pris ici, réponse de l'hôte attendue jusque-là
var _layer: int = 2
var _released: bool = false ## lâché ici, l'hôte ne l'a pas encore confirmé
var _released_at: float = 0.0
var _free_until: float = 0.0
var _following: bool = false ## vrai si l'affichage suit l'hôte
var _offset := Vector3.ZERO
var _turn := Quaternion.IDENTITY
var _lines: Array[MeshInstance3D] = []


func _ready() -> void:
	_start = global_transform
	# Les légers ont leur propre couche : les joueurs les bousculent sans grimper dessus.
	_layer = 2 if lourd else 8
	collision_layer = _layer
	collision_mask = 15
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 6
	body_entered.connect(_on_hit)
	if est_corde:
		_make_lines()


func reset() -> void:
	set_holder(null)
	end_a = null
	end_b = null
	freeze = false
	buffer = NetBuffer.new()
	forget()
	collision_layer = _layer
	_teleport(_start)


## Oublie toute anticipation locale.
func forget() -> void:
	_released = false
	_grab_until = 0.0
	_free_until = 0.0


func put(at: Vector3) -> void:
	set_holder(null)
	_teleport(Transform3D(Basis.IDENTITY, at))


func _teleport(where: Transform3D) -> void:
	global_transform = where
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()


func is_linked() -> bool:
	return end_a != null and end_b != null


## Même calcul chez l'hôte et chez l'invité qui anticipe.
func throw_velocity(direction: Vector3, power: float, carrier: Player) -> Vector3:
	if power < 0.0: # simplement lâché
		return carrier.velocity
	var speed := lerpf(throw_min, throw_max, clampf(power, 0.0, 1.0)) * (0.65 if lourd else 1.0) * session.settings.throw_factor
	return (direction + Vector3.UP * 0.25).normalized() * speed + carrier.velocity * 0.5


## L'objet porté traverse son porteur, et encore un instant après un lancer.
func set_holder(player: Player) -> void:
	if player == holder:
		return
	_clear_ignored()
	if holder != null:
		_ignored = holder
		_ignored_until = NetBuffer.now() + 500.0
	holder = player
	if holder != null:
		add_collision_exception_with(holder)
	gravity_scale = 0.0 if holder != null else 1.0


func _clear_ignored() -> void:
	if is_instance_valid(_ignored) and _ignored != holder:
		remove_collision_exception_with(_ignored)
	_ignored = null


func _physics_process(delta: float) -> void:
	if _ignored != null and NetBuffer.now() > _ignored_until:
		_clear_ignored()
	if session == null or session.is_host():
		_simulate()
	else:
		_display(delta)


# --- Hôte ----------------------------------------------------------------

func _simulate() -> void:
	_last_velocity = linear_velocity
	if holder != null:
		linear_velocity = _carry_velocity(linear_velocity)
		angular_velocity = _carry_spin()
	if est_corde:
		_pull_rope()
	if global_position.y < -5.0:
		_teleport(_start)


## Principe de _handle_grab : la vitesse vise le point de portage au lieu d'y téléporter l'objet.
func _carry_velocity(current: Vector3) -> Vector3:
	if holder.is_aiming(): # il suit la main de près, sinon il traîne derrière le geste
		var close := holder.anim.is_letting_go()
		return current.lerp(((holder.hold_point() - global_position) * (55.0 if close else 30.0) + holder.velocity).limit_length(25.0), 1.0 if close else 0.8)
	var wanted := (holder.hold_point() - global_position) * (9.0 if lourd else 14.0) * (1.6 if holder.is_lifting() else 1.0) + holder.velocity
	return current.lerp(wanted.limit_length(12.0), 0.25 if lourd else 0.4)


func _carry_spin() -> Vector3:
	var turn := Quaternion(Vector3.UP, holder.facing_yaw()) * global_basis.get_rotation_quaternion().inverse()
	if turn.w < 0.0:
		turn = -turn
	return turn.get_axis() * turn.get_angle() * 8.0 if turn.get_angle() > 0.01 else Vector3.ZERO


## Tire les deux bouts l'un vers l'autre quand la corde est tendue.
func _pull_rope() -> void:
	freeze = is_linked()
	collision_layer = 0 if is_linked() else _layer
	if end_a == null:
		return
	var other: Prop = end_b if end_b != null else self
	if is_linked():
		global_position = (end_a.global_position + end_b.global_position) * 0.5
	var gap := other.global_position - end_a.global_position
	var excess := gap.length() - longueur
	if excess <= 0.0:
		return
	var along := gap.normalized()
	# Un objet tenu est comme fixé au porteur : c'est l'autre bout qui vient.
	var give_a := 0.05 / end_a.mass if end_a.holder != null else 1.0 / end_a.mass
	var give_b := 0.05 / other.mass if other.holder != null else 1.0 / other.mass
	var parting := (other.linear_velocity - end_a.linear_velocity).dot(along)
	var pull := maxf(parting + minf(excess * 8.0, 5.0), 0.0) / (give_a + give_b)
	end_a.linear_velocity += along * pull * give_a
	other.linear_velocity -= along * pull * give_b
	end_a.sleeping = false
	other.sleeping = false


## Poussé par un joueur qui marche dedans ; un objet lourd avance au pas.
func pushed(direction: Vector3, speed: float, grip: float) -> void:
	var missing := minf(speed, 4.0) * (0.4 if lourd else 1.0) - linear_velocity.dot(direction)
	if holder == null and not freeze and missing > 0.0:
		apply_central_impulse(direction * missing * mass * grip)


func _on_hit(body: Node) -> void:
	var player := body as Player
	if player == null or not lourd or player == holder or session == null or not session.is_host():
		return
	if _last_velocity.length() > knock_speed * 0.7 and (_last_velocity - player.velocity).length() > knock_speed:
		session.knock(player, holder == null, (_last_velocity * Vector3(1, 0, 1)).normalized())


# --- Invité --------------------------------------------------------------

## État reçu de l'hôte : porteur et bouts de corde font foi.
func receive(sent: float, at: Vector3, rotation_now: Quaternion, new_holder: Player, a: Prop, b: Prop) -> void:
	buffer.push(sent, [at, rotation_now])
	end_a = a
	end_b = b
	if _released:
		var waited := NetBuffer.now() - _released_at
		if (new_holder != null and new_holder.simulated and waited < 1000.0) or waited < session.ping_ms + 50.0:
			return # l'hôte n'a pas encore reçu notre lâcher
		_released = false
	if _grab_until > 0.0:
		if new_holder == null and NetBuffer.now() < _grab_until:
			return # prise anticipée, pas encore confirmée
		_grab_until = 0.0
	set_holder(new_holder)


## Prise anticipée : l'objet vient en main tout de suite ; l'hôte confirme ou refuse.
func predict_grab(player: Player) -> void:
	_grab_until = NetBuffer.now() + 1000.0
	_released = false
	_free_until = 0.0
	set_holder(player)


func cancel_grab() -> void:
	if _grab_until > 0.0:
		_grab_until = 0.0
		set_holder(null)


## Bousculade anticipée : l'objet roule tout de suite, puis rejoint l'état de l'hôte.
func predict_push(direction: Vector3, speed: float, grip: float) -> void:
	freeze = false
	_free_until = NetBuffer.now() + session.ping_ms + NetBuffer.DELAY
	pushed(direction, speed, grip)


## Lâcher ou lancer anticipé : l'objet part tout de suite à l'écran de l'invité.
func predict_release(direction: Vector3, power: float) -> void:
	var speed := throw_velocity(direction, power, holder)
	_released = true
	_grab_until = 0.0
	_released_at = NetBuffer.now()
	_free_until = _released_at + session.ping_ms + NetBuffer.DELAY
	set_holder(null)
	freeze = false
	linear_velocity = speed


func _display(delta: float) -> void:
	if holder != null and holder.simulated:
		freeze = true
		_following = false
		_last_velocity = _carry_velocity(_last_velocity)
		move_and_collide(_last_velocity * delta)
		var turn := Quaternion(Vector3.UP, holder.facing_yaw())
		quaternion = quaternion.slerp(turn, 1.0 - exp(-8.0 * delta))
		return
	_last_velocity = Vector3.ZERO
	if NetBuffer.now() < _free_until and holder == null:
		_following = false
		return # simulation locale brève
	if buffer.is_empty():
		return
	freeze = true
	var part := buffer.sample()
	var at: Vector3 = (part[0][0] as Vector3).lerp(part[1][0], part[2])
	var turned: Quaternion = (part[0][1] as Quaternion).slerp(part[1][1], part[2])
	if not _following:
		# Reprise en douceur : l'écart avec l'hôte se résorbe au lieu de sauter.
		_following = true
		_offset = global_position - at
		_turn = global_basis.get_rotation_quaternion() * turned.inverse()
	# Rattrapage plus lent que l'objet : il ralentit à l'écran, sans jamais reculer.
	var speed := (part[1][0] as Vector3).distance_to(part[0][0]) / float(part[3])
	_offset = _offset.move_toward(Vector3.ZERO, delta * minf(_offset.length() * 7.0, maxf(speed * 0.7, 2.0)))
	_turn = _turn.slerp(Quaternion.IDENTITY, 1.0 - exp(-7.0 * delta))
	global_transform = Transform3D(Basis(_turn * turned), at + _offset)


# --- Corde affichée ------------------------------------------------------

func _make_lines() -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("c9a66b")
	for k: int in 2:
		var tube := CylinderMesh.new()
		tube.top_radius = 0.03
		tube.bottom_radius = 0.03
		tube.height = 1.0
		tube.radial_segments = 6
		var line := MeshInstance3D.new()
		line.mesh = tube
		line.material_override = paint
		line.top_level = true
		line.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(line)
		_lines.append(line)


func _process(_delta: float) -> void:
	for k: int in _lines.size():
		var end: Prop = [end_a, end_b][k]
		_lines[k].visible = end != null
		if end == null:
			continue
		var from := get_global_transform_interpolated().origin
		var to := end.get_global_transform_interpolated().origin
		var length := maxf(from.distance_to(to), 0.01)
		var turn := Basis(Quaternion(Vector3.UP, (to - from) / length)) if length > 0.02 else Basis.IDENTITY
		_lines[k].global_transform = Transform3D(turn * Basis.from_scale(Vector3(1, length, 1)), (from + to) * 0.5)
