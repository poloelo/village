class_name BodyMotion
extends Node
## Ce qui s'ajoute à l'animation, une fois l'AnimationTree passé : les pieds posés restent où ils
## sont, la tête et les mains suivent avec un léger retard. Dans l'ordre, sur le squelette :
## pieds -> ressorts de la tête et des mains -> limites.
## Les jambes sont pliées ici et non par TwoBoneIK3D : il lit sa cible avec une image de retard,
## soit 7 cm de glisse à 4 m/s.

const TITLE: String = "Appuis" ## nom du nœud, visé par les pistes de GaitCycles
const MAX_SLIP: float = 0.3 ## m, plus grand écart rattrapé par la jambe
const RELEASE: float = 14.0 ## par s, retour du pied à l'animation une fois en l'air
const TELEPORT: float = 1.0 ## m en une image : on repart de zéro
const REACH: float = 0.998 ## part de la jambe tendue à ne pas dépasser
const MAX_DROP: float = 0.08 ## m, le bassin descend un peu quand la jambe est trop courte
const CALM: float = 0.25 ## s pour que les ressorts oublient une vitesse constante
const SENSE: float = 0.35 ## part des à-coups du déplacement transmise aux ressorts
const GAIN: float = 0.35 ## part de l'angle des ressorts gardée : le mouvement reste discret
## Plus grand angle ajouté à chaque os par les ressorts, en degrés.
const LIMITS: Dictionary[String, float] = {"Neck": 9.0, "Head": 13.0,
	"LeftLowerArm": 12.0, "LeftHand": 16.0, "RightLowerArm": 12.0, "RightHand": 16.0}
const HEAD_LENGTH: float = 0.2
const HAND_LENGTH: float = 0.12

# Remplis par les pistes des cycles, mélangés par l'AnimationTree ; 0 hors de la marche.
var left: float = 0.0
var right: float = 0.0
var left_shift := Vector3.ZERO
var right_shift := Vector3.ZERO
var twist: float = 0.0 ## angle du bassin dans les pas de côté

var untwist: float = 0.0 ## 1 quand les bras ont leur propre pose : le buste reste alors face à la cible

var hands_free: bool = true ## faux quand elles portent, grimpent ou se battent
var head := SpringBoneSimulator3D.new()
var hands := SpringBoneSimulator3D.new()
var on: bool = true

var _skeleton: Skeleton3D
var _soles: Array[Array]
var _legs: Array[PackedInt32Array] = [] ## [cuisse, tibia, pied]
var _hips: int
var _drop: float = 0.0
var _slip: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] ## décalage rattrapé, dans le monde
var _down: Array[bool] = [false, false] ## posé à l'image d'avant
var _last: Array[PackedVector3Array] = [[], []] ## talon et pointe à l'image d'avant, dans le monde
var _center := Node3D.new() ## avance à la vitesse moyenne : les ressorts ne sentent que ses variations
var _drift := Vector3.ZERO
var _where: Vector3
var _fresh: bool = true
var _limited: Dictionary[int, float] = {}
var _before: Dictionary[int, Quaternion] = {}
var _tuned := PackedFloat32Array()


static func make(model: Node3D, cycles: GaitCycles) -> BodyMotion:
	var made := BodyMotion.new()
	made.name = TITLE
	made._soles = cycles.soles
	made._skeleton = model.find_children("*", "Skeleton3D")[0]
	model.add_child(made)
	made._build(cycles.torso_radius)
	return made


func _build(torso: float) -> void:
	_hips = _skeleton.find_bone("Hips")
	for side: String in GaitCycles.LEGS:
		_legs.append(PackedInt32Array([_skeleton.find_bone(side + "UpperLeg"), _skeleton.find_bone(side + "LowerLeg"), _skeleton.find_bone(side + "Foot")]))
	_skeleton.add_child(PoseStep.make("Pieds", _place_feet))
	_center.top_level = true
	_center.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_center)
	head.name = "RessortTete"
	hands.name = "RessortMains"
	_skeleton.add_child(head)
	_skeleton.add_child(hands)
	head.setting_count = 1
	_chain(head, 0, "Neck", "Head", HEAD_LENGTH)
	hands.setting_count = 2
	for k: int in 2:
		_chain(hands, k, GaitCycles.LEGS[k] + "LowerArm", GaitCycles.LEGS[k] + "Hand", HAND_LENGTH)
		hands.set_radius(k, 0.04)
		hands.set_enable_all_child_collisions(k, true)
	hands.add_child(_torso(torso))
	_skeleton.add_child(PoseStep.make("Limites", _limit))
	for bone: String in LIMITS:
		_limited[_skeleton.find_bone(bone)] = deg_to_rad(LIMITS[bone])


func _chain(springs: SpringBoneSimulator3D, k: int, root: String, end: String, tip: float) -> void:
	springs.set_root_bone_name(k, root)
	springs.set_end_bone_name(k, end)
	springs.set_extend_end_bone(k, true)
	springs.set_end_bone_direction(k, SkeletonModifier3D.BONE_DIRECTION_PLUS_Y)
	springs.set_end_bone_length(k, tip)
	springs.set_center_from(k, SpringBoneSimulator3D.CENTER_FROM_NODE)
	springs.set_center_node(k, springs.get_path_to(_center))


## Capsule du bas du dos au haut de la poitrine.
func _torso(radius: float) -> SpringBoneCollisionCapsule3D:
	var spine := _skeleton.get_bone_global_rest(_skeleton.find_bone("Spine"))
	var chest := _skeleton.get_bone_global_rest(_skeleton.find_bone("Chest"))
	var neck := _skeleton.get_bone_global_rest(_skeleton.find_bone("Neck"))
	var capsule := SpringBoneCollisionCapsule3D.new()
	capsule.name = "Torse"
	capsule.radius = radius
	capsule.height = maxf(neck.origin.y - spine.origin.y + radius * 0.5, radius * 2.0)
	capsule.bone_name = "Chest"
	var middle := (spine.origin + neck.origin) * 0.5
	capsule.position_offset = chest.affine_inverse() * middle
	capsule.rotation_offset = chest.basis.get_rotation_quaternion().inverse()
	return capsule


## Réglages du panneau F1.
func tune(settings: Settings) -> void:
	var wanted := PackedFloat32Array([settings.head_stiffness, settings.head_drag, settings.head_gravity,
		settings.hand_stiffness, settings.hand_drag, settings.hand_gravity, float(settings.secondary_motion)])
	if wanted == _tuned:
		return
	if settings.secondary_motion and not on:
		_fresh = true
	_tuned = wanted
	on = settings.secondary_motion
	head.active = on
	hands.active = on
	head.set_stiffness(0, settings.head_stiffness)
	head.set_drag(0, settings.head_drag)
	head.set_gravity(0, settings.head_gravity)
	for k: int in 2:
		hands.set_stiffness(k, settings.hand_stiffness)
		hands.set_drag(k, settings.hand_drag)
		hands.set_gravity(k, settings.hand_gravity)


func restart() -> void:
	_fresh = true


# --- Pieds ---------------------------------------------------------------

func _place_feet(delta: float) -> void:
	# La position affichée, lissée entre deux pas physiques : c'est là que le pied doit rester immobile.
	var world := _skeleton.get_global_transform_interpolated()
	if _fresh or world.origin.distance_to(_where) > TELEPORT:
		_fresh = false
		_where = world.origin
		_drift = Vector3.ZERO
		_center.global_position = _where
		_slip = [Vector3.ZERO, Vector3.ZERO]
		_last = [PackedVector3Array(), PackedVector3Array()]
		head.reset()
		hands.reset()
	_follow(world.origin, delta)
	var feet: Array[Transform3D] = []
	var need := 0.0
	for k: int in 2:
		var foot := _skeleton.get_bone_global_pose(_legs[k][2])
		foot.origin += [left_shift, right_shift][k]
		var points := PackedVector3Array([world * (foot * (_soles[k][0] as Vector3)), world * (foot * (_soles[k][1] as Vector3))])
		var down: bool = [left, right][k] > 0.5
		if down and _down[k] and not _last[k].is_empty():
			var low := 0 if points[0].y + _last[k][0].y < points[1].y + _last[k][1].y else 1
			_slip[k] = (_slip[k] - (points[low] - _last[k][low]) * Vector3(1, 0, 1)).limit_length(MAX_SLIP)
		elif not down:
			_slip[k] *= exp(-RELEASE * delta)
		_down[k] = down
		_last[k] = points
		foot.origin += world.basis.inverse() * _slip[k]
		feet.append(foot)
		if down:
			var to := foot.origin - _skeleton.get_bone_global_pose(_legs[k][0]).origin
			var far := Vector2(to.x, to.z).length()
			need = maxf(need, -to.y - sqrt(maxf(pow(_leg_length(k) * REACH, 2.0) - far * far, 0.0)))
	_drop = clampf(maxf(need, _drop * exp(-10.0 * delta)), 0.0, MAX_DROP)
	if _drop > 0.0005:
		var above := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(_hips)).basis
		_skeleton.set_bone_pose_position(_hips, _skeleton.get_bone_pose_position(_hips) + above.inverse() * (Vector3.DOWN * _drop))
	for k: int in 2:
		_bend_leg(k, feet[k])
	_face_target()
	for bone: int in _limited:
		_before[bone] = _skeleton.get_bone_pose_rotation(bone)


## Le bassin part de côté, le buste non : le bas et le haut du dos se partagent la torsion.
func _face_target() -> void:
	var angle := -twist * untwist
	if absf(angle) < 0.01:
		return
	for bone: int in [_skeleton.find_bone("Spine"), _skeleton.find_bone("Chest")]:
		var above := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
		var turn := above.inverse() * Quaternion(Vector3.UP, angle * 0.5) * above
		_skeleton.set_bone_pose_rotation(bone, turn * _skeleton.get_bone_pose_rotation(bone))


func _leg_length(k: int) -> float:
	return _skeleton.get_bone_pose_position(_legs[k][1]).length() + _skeleton.get_bone_pose_position(_legs[k][2]).length()


## Amène la cheville à sa place sans changer le côté où plie le genou ni l'inclinaison du pied.
func _bend_leg(k: int, foot: Transform3D) -> void:
	var thigh := _skeleton.get_bone_global_pose(_legs[k][0])
	var shin := _skeleton.get_bone_global_pose(_legs[k][1])
	var ankle := _skeleton.get_bone_global_pose(_legs[k][2]).origin
	var upper := (shin.origin - thigh.origin).length()
	var lower := (ankle - shin.origin).length()
	var way := (foot.origin - thigh.origin).normalized()
	var far := clampf((foot.origin - thigh.origin).length(), absf(upper - lower) + 0.01, (upper + lower) * REACH)
	var ahead := foot.basis * ((_soles[k][1] as Vector3) - (_soles[k][0] as Vector3)) # jambe tendue : vers la pointe du pied
	var line := (ankle - thigh.origin).normalized()
	var bend := (shin.origin - thigh.origin).slide(line) + ahead.slide(line) * 0.05
	bend = (Quaternion(line, way) * bend).slide(way).normalized()
	var along := (upper * upper + far * far - lower * lower) / (2.0 * far)
	var knee := thigh.origin + way * along + bend * sqrt(maxf(upper * upper - along * along, 0.0))
	var end := thigh.origin + way * far
	thigh.basis = Basis(Quaternion((shin.origin - thigh.origin).normalized(), (knee - thigh.origin).normalized())) * thigh.basis
	shin.basis = Basis(Quaternion((ankle - shin.origin).normalized(), (end - knee).normalized())) * shin.basis
	var hips := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(_legs[k][0])).basis
	_skeleton.set_bone_pose_rotation(_legs[k][0], (hips.inverse() * thigh.basis).get_rotation_quaternion())
	_skeleton.set_bone_pose_rotation(_legs[k][1], (thigh.basis.inverse() * shin.basis).get_rotation_quaternion())
	_skeleton.set_bone_pose_rotation(_legs[k][2], (shin.basis.inverse() * foot.basis).get_rotation_quaternion())


# --- Ressorts ------------------------------------------------------------

func _follow(at: Vector3, delta: float) -> void:
	if delta <= 0.0:
		return
	_drift = _drift.lerp((at - _where) / delta, 1.0 - exp(-delta / CALM))
	_center.global_position += (at - _where).lerp(_drift * delta, SENSE)
	_where = at
	hands.influence = move_toward(hands.influence, 1.0 if hands_free else 0.0, delta * 6.0)


## Un ressort ne dépasse jamais son angle, même après un choc : la limite s'approche en douceur.
func _limit(_delta: float) -> void:
	if not on:
		return
	for bone: int in _limited:
		var extra := (_before[bone].inverse() * _skeleton.get_bone_pose_rotation(bone)).normalized()
		if not extra.is_finite():
			_skeleton.set_bone_pose_rotation(bone, _before[bone])
			_fresh = true
			continue
		if extra.w < 0.0:
			extra = -extra
		var angle := extra.get_angle()
		if angle > 0.001:
			extra = Quaternion(extra.get_axis().normalized(), _limited[bone] * tanh(angle * GAIN / _limited[bone]))
			_skeleton.set_bone_pose_rotation(bone, _before[bone] * extra)
