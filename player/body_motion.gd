class_name BodyMotion
extends Node
## Ce qui s'ajoute à l'animation, une fois l'AnimationTree passé : les pieds posés restent où ils
## sont, la tête et les mains suivent avec un léger retard. Dans l'ordre, sur le squelette :
## pieds et torsion du dos -> regard (cou, puis tête) -> ressorts de la tête et des mains -> limites -> yeux (Eyes).
## Les jambes sont pliées ici et non par TwoBoneIK3D : il lit sa cible avec une image de retard,
## soit 7 cm de glisse à 4 m/s.

const TITLE: String = "Appuis" ## nom du nœud, visé par les pistes de GaitCycles
const MAX_SLIP: float = 0.16 ## m, rayon autour de sa place normale où un pied peut rester ; au bord, il se lève
const CATCH_TIME: float = 0.14 ## s, petit pas de rattrapage
const CATCH_HIGH: float = 0.07 ## m
const LOOSEN: float = 16.0 ## par s, retour d'un pied posé vers l'animation quand il n'est pas du tout collé (`foot_lock` à 0)
const RELEASE: float = 14.0 ## par s, retour du pied à l'animation une fois en l'air
const TELEPORT: float = 1.0 ## m en une image : on repart de zéro
const REACH: float = 0.998 ## part de la jambe tendue à ne pas dépasser
const SOFT: float = 0.02 ## part de la jambe : le genou se tend en douceur au lieu de claquer
const DROP_SPEED: float = 22.0 ## vivacité du bassin quand il descend ou remonte ; jamais d'un coup
const SLOPE_SPEED: float = 48.0 ## la même quand le sol n'est pas plat
const MAX_DROP: float = 0.08 ## m, le bassin descend un peu quand la jambe est trop courte
const CALM: float = 0.25 ## s pour que les ressorts oublient une vitesse constante
const SENSE: float = 0.35 ## part des à-coups du déplacement transmise aux ressorts
const GAIN: float = 0.35 ## part de l'angle des ressorts gardée : le mouvement reste discret
## Plus grand angle ajouté à chaque os par les ressorts, en degrés.
const LIMITS: Dictionary[String, float] = {"Neck": 9.0, "Head": 13.0,
	"LeftLowerArm": 12.0, "LeftHand": 16.0, "RightLowerArm": 12.0, "RightHand": 16.0}
## Torsion des pas de côté pendant la visée, retirée à chaque étage : bassin, bas du dos, haut du dos.
const UNTWIST: Array[float] = [0.5, 0.2, 0.2]
## Part du regard prise par le cou et par la tête ; le reste vient de l'animation.
const GAZE: Dictionary[String, float] = {"Neck": 0.35, "Head": 0.75}
const GAZE_YAW: float = 50.0 ## degrés, de chaque côté
const GAZE_PITCH: float = 25.0
const GAZE_LAG: float = 0.12 ## s, retard du regard sur la visée, de haut en bas
const GAZE_PACE: float = 20.0 ## vivacité de la tête vers les côtés, par s
## Virages : le pied en l'air se pose déjà tourné vers là où le corps sera au milieu de l'appui.
const STANCE: float = 0.3 ## part du cycle entre la pose du pied et le milieu de son appui
const MAX_LEAD: float = 32.0 ## degrés d'avance au plus
const APART: float = 0.19 ## m, écart de côté gardé entre les chevilles en tournant : les jambes ne se croisent pas
const UNCROSSED: float = 0.05 ## m, écart de côté minimum, même pour un pied posé ; moins si l'animation croise elle-même les jambes
const WIDER: float = 0.02 ## m, écart de côté permis en plus de celui de l'animation quand un pied se pose : il revient près de l'autre dès le premier pas
const MAX_YAW: float = 30.0 ## degrés entre un pied posé et l'animation ; au-delà il pivote
## Petits pas sur place, quand le corps tourne ou vient de s'arrêter.
const STEP_AT: float = 12.0 ## degrés d'écart qui font lever le pied pendant qu'il tourne
const SETTLE_AT: float = 7.0 ## degrés, une fois arrêté
const STEP_TIME: float = 0.34 ## s ; assez lent pour qu'on voie le pied se lever, avancer et se poser
const STEP_HIGH: float = 0.07 ## m
const LEAN: float = 7.0 ## degrés d'inclinaison du dos dans un virage, au plus
const TURN_AHEAD: float = 14.0 ## degrés d'avance du buste sur le bassin, au plus
## Torsion du dos vers le regard, hors de la visée : la tête part la première, le dos suit.
const TORSION: float = 28.0 ## degrés au plus, approchés en douceur
const TORSION_PACE: float = 8.0 ## vivacité du dos, par s ; moins que GAZE_PACE
## En changeant de direction, la tête puis le dos y vont avant le bassin.
const LEAD_MAX: float = 35.0 ## degrés d'avance au plus
const LEAD_KEEP: float = 0.25 ## s, direction gardée après avoir lâché les touches
const LEAD_PACE: float = 23.0 ## vivacité de la tête quand elle annonce un virage : le corps tourne vite, elle doit partir avant
const TORSION_SHARE: Dictionary[String, float] = {"Spine": 0.35, "Chest": 0.65}
## Sol sous chaque pied : pentes et marches.
const FEEL_UP: float = 0.45 ## m au-dessus et en dessous du personnage où chercher le sol
const ANKLE: float = 0.08 ## m, de la semelle à la cheville
const FEEL_PACE: float = 28.0 ## par s, vivacité du pied vers l'inclinaison du sol
const RISE_PACE: float = 13.0 ## par s, le bassin avale les marches au lieu de sauter avec elles
const MAX_TILT: float = 35.0 ## degrés
const TOO_LOW: float = 0.27 ## m, un pied resté plus bas que ça derrière lui se lève
const SLOPE_DROP: float = 0.3 ## m, le bassin peut descendre d'autant pour le pied le plus bas
## Poids du corps : penché vers l'avant en partant, vers l'arrière en freinant ; genoux qui plient en se recevant.
const PUSH_LEAN: float = 9.0 ## degrés au plus
const LAND_DIP: float = 0.16 ## m, descente du bassin au plus
const LAND_FROM: float = 1.5 ## m/s, chute à partir de laquelle il plie les genoux
const LAND_PACE: float = 13.0 ## par s, vivacité de la descente et de la remontée
## Dos : rond quand le corps se tasse sur sa jambe, il se déplie en poussant. [à l'arrêt, marche, course, sprint] à [0, 1,4, 3,5, 5,6] m/s
const CURVE_SPEEDS: Array[float] = [0.0, 1.4, 3.5, 5.6]
const CURVE_BASE: Array[float] = [7.0, 8.0, 12.0, 15.0] ## degrés, toujours là
const CURVE_BEAT: Array[float] = [0.0, 4.0, 10.0, 12.0] ## degrés, ajoutés ou retirés à chaque pas
const CURVE_SIDE: Array[float] = [0.0, 3.0, 5.0, 5.0] ## degrés, vers la jambe qui porte
const CURVE_SHARE: Dictionary[String, float] = {"Spine": 0.3, "Chest": 0.7, "Neck": 0.25, "Head": -0.55}
const CURVE_LAG: float = 0.045 ## s, retard du haut du dos sur le bas
const HEAD_LENGTH: float = 0.2
const HAND_LENGTH: float = 0.12
const MAX_WRIST: float = 60.0 ## degrés, pli du poignet ajouté au plus pour tenir un objet

# Remplis par les pistes des cycles, mélangés par l'AnimationTree ; 0 hors de la marche.
var left: float = 0.0
var right: float = 0.0
var left_shift := Vector3.ZERO
var right_shift := Vector3.ZERO
var left_step: float = 0.0 ## 1 quand l'attente fait elle-même un pas de ce pied, rempli par son clip
var right_step: float = 0.0
var grips := Vector4.ZERO ## mains puis pieds qui tiennent le mur, rempli par le clip d'escalade
var grip: WallGrips
var carried: Prop ## objet dans les mains : elles restent posées dessus
var carry_time: float = 0.1 ## s pour que les mains le rejoignent
var twist: float = 0.0 ## angle du bassin dans les pas de côté

var still: bool = false ## immobile, debout : les pieds ne bougent que par petits pas
var cadence: float = 1.0 ## cycles par seconde
var spin: float = 0.0 ## rad par s, vitesse à laquelle le corps tourne, lissée
var untwist: float = 0.0 ## 1 quand les bras ont leur propre pose : le buste reste alors face à la cible

var gaze: float = 0.0 ## 1 quand la tête doit regarder la cible
var way := Vector3.ZERO ## direction où il veut aller, dans le monde ; nulle à l'arrêt
var aiming: bool = false ## il vise : il regarde sa cible, pas son chemin
var torsion: float = 0.0 ## 1 quand le dos peut se tourner vers le regard
var head_follow: float = 0.8 ## réglages du panneau F1
var torso_follow: float = 0.4
signal stepped(at: Vector3, speed: float) ## un pied se pose ; vitesse à plat, en m/s
signal landed(at: Vector3, speed: float) ## il touche le sol ; vitesse de chute, en m/s

var grounded: bool = true ## debout sur le sol : les pieds en suivent la forme
var foot_ground: float = 1.0
var weight: float = 1.0
var curve: float = 1.0
var foot_lock: float = 1.0 ## 1 : un pied posé ne glisse pas du tout ; 0 : il suit l'animation
var aim := Vector3.BACK ## direction de la cible, dans le monde
var hands_free: bool = true ## faux quand elles portent, grimpent ou se battent
var head := SpringBoneSimulator3D.new()
var hands := SpringBoneSimulator3D.new()
var on: bool = true
var eyes: Eyes

var _skeleton: Skeleton3D
var _soles: Array[Array]
var _legs: Array[PackedInt32Array] = [] ## [cuisse, tibia, pied]
var _sides: Array[Vector3] = [] ## axe de côté de chaque pied, dans le repère de son os
var _hips: int
var _poses: Array[Transform3D] = [] ## pose animée de l'image d'avant
var _from: Array[Transform3D] = [] ## pose d'où repart un geste qui en coupe un autre
var _settle_left: float = 0.0
var _settle_time: float = 0.1
var _torsion := Vector2.ZERO ## torsion affichée : rad, rad par s
var _turned := Vector2.ZERO ## regard par rapport au corps : rad, rad par s
var _way_kept := Vector3.ZERO ## dernière direction voulue
var _lead_left: float = 0.0
var _drop: float = 0.0
var _drop_speed: float = 0.0
var _weight: Array[float] = [0.0, 0.0] ## poids porté par chaque pied, lissé
var _raw_spin: float = 0.0
var _slip: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] ## décalage rattrapé, dans le monde
var _down: Array[bool] = [false, false] ## posé à l'image d'avant
var _yaw: Array[float] = [0.0, 0.0] ## angle ajouté à chaque pied, en radians
var _heading: Array[float] = [0.0, 0.0] ## orientation de chaque pied à l'image d'avant, dans le monde
var _lift: Array[float] = [0.0, 0.0] ## m, hauteur du petit pas
var _catch: Array[float] = [0.0, 0.0] ## s restantes du pas de rattrapage
var _ankle: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] ## chevilles à l'image d'avant, dans le monde
var _catch_from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO] ## cheville et orientation au départ de ce pas, dans le monde
var _catch_yaw: Array[float] = [0.0, 0.0]
var _stepping: int = -1 ## pied levé pour un petit pas
var _stepped: int = 1 ## le dernier à l'avoir fait
var _step_time: float = 0.0
var _step_from := Vector3.ZERO ## cheville et orientation au départ du petit pas, dans le monde
var _step_yaw: float = 0.0
var _body_yaw: float = 0.0
var _speed: float = 0.0 ## m/s
var _last: Array[PackedVector3Array] = [[], []] ## talon et pointe à l'image d'avant, dans le monde
var _ground: Array[float] = [0.0, 0.0] ## m, hauteur du sol sous chaque pied, par rapport au personnage
var _floor: Array[float] = [0.0, 0.0] ## m, la même dans le monde, lissée
var _height: float = 0.0 ## m, hauteur du bassin dans le monde, lissée
var _slope: Array[Vector3] = [Vector3.UP, Vector3.UP] ## sa pente, dans le monde
var _fall: float = 0.0 ## m/s, vitesse de chute, lissée
var _was_grounded: bool = true
var _dip := Vector2.ZERO ## m et m/s, genoux pliés à la réception
var _travel := Vector3.ZERO ## m/s, vitesse à plat lissée
var _push := Vector3.ZERO ## m/s², élan ressenti par le corps
var _mean: float = 0.0 ## m, hauteur moyenne du bassin animé
var _swing: float = 0.01 ## m, de combien il monte et descend
var _squash := Vector2.ZERO ## 1 : le corps se tasse, -1 : il se déplie ; bas du dos puis haut du dos, en retard
var _hang: float = 0.0 ## -1 à 1, jambe qui porte, lissé
var _curve: float = 0.0
var _center := Node3D.new() ## avance à la vitesse moyenne : les ressorts ne sentent que ses variations
var _drift := Vector3.ZERO
var _where: Vector3
var _fresh: bool = true
var _limited: Dictionary[int, float] = {}
var _before: Dictionary[int, Quaternion] = {}
var _tuned := PackedFloat32Array()
var _carry: float = 0.0
var _carry_at := Vector3.ZERO
var _wrists := Vector3.ZERO
var _target := Node3D.new() ## point regardé, suit la visée avec un peu de retard
var _looking: float = 0.0 ## hauteur du regard, de -1 à 1
var _looks: Array[LookAtModifier3D] = [] ## [cou, tête]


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
		_sides.append(_skeleton.get_bone_global_rest(_legs[-1][2]).basis.inverse() * Vector3.RIGHT)
	_skeleton.add_child(PoseStep.make("Fondu", _settle))
	_skeleton.add_child(PoseStep.make("Pieds", _place_feet))
	grip = WallGrips.new(_skeleton)
	_skeleton.add_child(PoseStep.make("Prises", func(delta: float) -> void: grip.apply(_skeleton, grips, delta)))
	_skeleton.add_child(PoseStep.make("Porte", _hold_object))
	_center.top_level = true
	_center.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_center)
	_target.name = "CibleDuRegard"
	_target.top_level = true
	_target.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_target)
	for bone: String in GAZE:
		_look_with(bone)
	_skeleton.add_child(PoseStep.make("AvantRessorts", _remember))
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
	eyes = Eyes.new(_skeleton)
	_skeleton.add_child(PoseStep.make("Yeux", func(delta: float) -> void: eyes.apply(_wanted_turn(_body_yaw), aim.y, delta)))


## Regard d'un os vers la cible, limité, avec un amorti avant la limite.
func _look_with(bone: String) -> void:
	var look := LookAtModifier3D.new()
	look.name = "Regard" + bone
	_skeleton.add_child(look)
	var id := _skeleton.find_bone(bone)
	var rest := _skeleton.get_bone_global_rest(id).basis.orthonormalized().inverse()
	var ahead := rest * Vector3.BACK # l'avant du personnage est +Z
	var up := rest * Vector3.UP
	look.bone = id
	look.forward_axis = (ahead.abs().max_axis_index() * 2 + int(ahead[ahead.abs().max_axis_index()] < 0.0)) as SkeletonModifier3D.BoneAxis
	look.primary_rotation_axis = up.abs().max_axis_index() as Vector3.Axis
	look.use_angle_limitation = true
	look.symmetry_limitation = true
	look.primary_limit_angle = deg_to_rad(GAZE_YAW * 2.0)
	look.primary_damp_threshold = 0.6
	look.secondary_limit_angle = deg_to_rad(GAZE_PITCH * 2.0)
	look.secondary_damp_threshold = 0.6
	look.target_node = look.get_path_to(_target)
	look.influence = 0.0
	_looks.append(look)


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
	head_follow = settings.head_follow
	torso_follow = settings.torso_follow
	foot_lock = settings.foot_lock
	foot_ground = settings.foot_ground
	weight = settings.body_weight
	curve = settings.back_curve
	eyes.follow = settings.eye_follow
	eyes.blink_every = settings.blink_every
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


## À appeler quand un geste en coupe un autre en plein fondu : l'AnimationTree sauterait à la nouvelle pose.
func settle(seconds: float) -> void:
	_from = _poses.duplicate()
	_settle_time = seconds
	_settle_left = seconds


func _settle(delta: float) -> void:
	_settle_left = 0.0 if _fresh or _from.is_empty() else maxf(_settle_left - delta, 0.0)
	var share := smoothstep(0.0, 1.0, 1.0 - _settle_left / _settle_time)
	_poses.resize(_skeleton.get_bone_count())
	for bone: int in _poses.size():
		var pose := _skeleton.get_bone_pose(bone)
		if _settle_left > 0.0:
			pose = _from[bone].interpolate_with(pose, share)
			_skeleton.set_bone_pose_position(bone, pose.origin)
			_skeleton.set_bone_pose_rotation(bone, pose.basis.get_rotation_quaternion())
		_poses[bone] = pose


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
		_yaw = [0.0, 0.0]
		_lift = [0.0, 0.0]
		_catch = [0.0, 0.0]
		_stepping = -1
		spin = 0.0
		_raw_spin = 0.0
		_drop = 0.0
		_drop_speed = 0.0
		_ground = [0.0, 0.0]
		_floor = [world.origin.y, world.origin.y]
		_height = world.origin.y
		_slope = [Vector3.UP, Vector3.UP]
		_fall = 0.0
		_was_grounded = grounded
		_dip = Vector2.ZERO
		_travel = Vector3.ZERO
		_push = Vector3.ZERO
		_torsion = Vector2.ZERO
		_turned = Vector2.ZERO
		_lead_left = 0.0
		_body_yaw = _flat_angle(world.basis.z)
		_last = [PackedVector3Array(), PackedVector3Array()]
		head.reset()
		hands.reset()
	_speed = lerpf(_speed, ((world.origin - _where) * Vector3(1, 0, 1)).length() / maxf(delta, 0.001), 1.0 - exp(-10.0 * delta))
	_feel_weight((world.origin - _where) / maxf(delta, 0.001), world.origin, delta)
	_follow(world.origin, delta)
	var body_yaw := _flat_angle(world.basis.z)
	# Lissé deux fois : la physique avance par à-coups de 1/60 s, l'écran non.
	_raw_spin = lerpf(_raw_spin, angle_difference(_body_yaw, body_yaw) / maxf(delta, 0.001), 1.0 - exp(-28.0 * delta))
	spin = lerpf(spin, _raw_spin, 1.0 - exp(-28.0 * delta))
	_body_yaw = body_yaw
	var feet: Array[Transform3D] = []
	for k: int in 2:
		feet.append(_skeleton.get_bone_global_pose(_legs[k][2]))
	_face_target()
	_lean_into_turn()
	_lean_into_push(world)
	_curve_back(delta)
	_follow_way(delta)
	_twist_to_gaze(body_yaw, delta)
	var lead := clampf(spin * STANCE / maxf(cadence, 0.5), -deg_to_rad(MAX_LEAD), deg_to_rad(MAX_LEAD))
	if still:
		_small_steps(feet, world, delta)
	else:
		_stepping = -1
	var need := 0.0
	var apart := feet[0].origin.x - feet[1].origin.x # écart voulu par l'animation
	if not still:
		apart += left_shift.x - right_shift.x
	var loose := 1.0 if still else exp(-LOOSEN * (1.0 - foot_lock) * delta) # à l'arrêt, rien ne doit glisser
	for k: int in 2:
		var foot := feet[k]
		if not still:
			foot.origin += [left_shift, right_shift][k]
		var plain := _foot_angle(k, world.basis * foot.basis) # orientation donnée par l'animation
		var down: bool = not _steps_alone(k) if still else [left, right][k] > 0.5
		# Trop loin de sa place : il se lève et se repose, au lieu d'étirer la jambe ou de traîner.
		if down and not still and _catch[k] <= 0.0 and _catch[1 - k] <= 0.0 and _down[k] \
				and (_slip[k].length() > MAX_SLIP * 0.97 or _ground[k] < -TOO_LOW or absf(_yaw[k]) > deg_to_rad(MAX_YAW) * 0.97):
			_catch[k] = CATCH_TIME
			_catch_from[k] = _ankle[k]
			_catch_yaw[k] = _heading[k]
		_catch[k] = maxf(_catch[k] - delta, 0.0) if down and not still else 0.0
		var catching := _catch[k] > 0.0
		var moved := smoothstep(0.15, 0.95, 1.0 - _catch[k] / CATCH_TIME) # il se lève d'abord, puis avance
		if catching:
			down = false
			_lift[k] = maxf(_lift[k], sin(PI * (1.0 - _catch[k] / CATCH_TIME)) * CATCH_HIGH)
		if k == _stepping:
			down = false
		elif down and _down[k]:
			_yaw[k] = clampf(angle_difference(plain, _heading[k]), -deg_to_rad(MAX_YAW), deg_to_rad(MAX_YAW)) * loose
		elif catching:
			_yaw[k] = angle_difference(plain, lerp_angle(_catch_yaw[k], plain + lead, moved))
		elif not down:
			_yaw[k] = lerp_angle(_yaw[k], lead, 1.0 - exp(-RELEASE * delta))
		foot.basis = Basis(Vector3.UP, _yaw[k]) * foot.basis
		_heading[k] = plain + _yaw[k]
		var points := PackedVector3Array([world * (foot * (_soles[k][0] as Vector3)), world * (foot * (_soles[k][1] as Vector3))])
		if k == _stepping:
			pass # `_small_steps` a déjà choisi sa place
		elif down and _down[k] and not _last[k].is_empty():
			var low := 0 if points[0].y + _last[k][0].y < points[1].y + _last[k][1].y else 1
			_slip[k] = (_slip[k] - (points[low] - _last[k][low]) * Vector3(1, 0, 1)).limit_length(MAX_SLIP) * loose
		elif not down:
			# Tourner autour du bassin : le pied tombe là où la hanche sera, pas là où elle est.
			var ahead := (foot.origin * Vector3(1, 0, 1)).rotated(Vector3.UP, lead) - foot.origin * Vector3(1, 0, 1)
			var side := 1.0 if k == 0 else -1.0 # la gauche du personnage est +X
			var other := feet[1 - k].origin.x + (0.0 if k == 1 else (world.basis.inverse() * _slip[1]).x)
			var gap := side * (foot.origin.x + ahead.x - other)
			ahead.x += side * maxf(APART - gap, 0.0) * minf(absf(spin), 1.0)
			ahead.x -= side * maxf(gap - maxf(apart + WIDER, APART), 0.0) * (1.0 - smoothstep(2.0, 3.0, _speed)) # à la marche seulement
			var goal := world.basis * ahead.limit_length(MAX_SLIP * 0.8)
			if catching:
				var now := world * foot.origin
				_slip[k] = ((_catch_from[k].lerp(now + goal, moved) - now) * Vector3(1, 0, 1)).limit_length(MAX_SLIP * 1.25)
			else:
				_slip[k] = _slip[k].lerp(goal, 1.0 - exp(-RELEASE * delta))
		if down and not _down[k] and grounded and not still:
			stepped.emit(points[1] + _slip[k], _speed)
		_down[k] = down
		_last[k] = points
		if k != _stepping:
			_lift[k] *= exp(-RELEASE * delta)
		if not still and not aiming: # un pied retenu ne passe pas de l'autre côté de l'autre ; les pas de côté, eux, se croisent exprès
			var out := 1.0 if k == 0 else -1.0
			var beside := feet[0].origin.x if k == 1 else feet[1].origin.x + (world.basis.inverse() * _slip[1]).x
			var room := out * (foot.origin.x + (world.basis.inverse() * _slip[k]).x - beside)
			_slip[k] += world.basis * Vector3(out * maxf(minf(UNCROSSED, apart - UNCROSSED) - room, 0.0), 0, 0)
		foot.origin += world.basis.inverse() * _slip[k] + Vector3.UP * _lift[k]
		foot = _on_ground(k, foot, world, delta)
		_ankle[k] = world * foot.origin - Vector3.UP * _ground[k]
		feet[k] = foot
		_weight[k] = lerpf(_weight[k], 1.0 if down else 0.0, 1.0 - exp(-20.0 * delta))
		if _weight[k] > 0.01:
			var to := foot.origin - _skeleton.get_bone_global_pose(_legs[k][0]).origin
			var far := Vector2(to.x, to.z).length()
			need = maxf(need, _weight[k] * (-to.y - sqrt(maxf(pow(_leg_length(k) * REACH, 2.0) - far * far, 0.0))))
	# Ressort sans rebond : le bassin accélère et freine, il ne saute pas.
	var low := maxf(-minf(_ground[0], _ground[1]), 0.0)
	var most := MAX_DROP + minf(low, SLOPE_DROP)
	var left_over := _drop - minf(need, most)
	var pace := lerpf(DROP_SPEED, SLOPE_SPEED, smoothstep(0.02, 0.1, low)) # sur une pente, il suit la jambe la plus basse
	var push := (_drop_speed + pace * left_over) * delta
	var fade := exp(-pace * delta)
	_drop_speed = (_drop_speed - pace * push) * fade
	_drop = clampf(minf(need, most) + (left_over + push) * fade, 0.0, MAX_DROP + SLOPE_DROP)
	_height = lerpf(_height, world.origin.y, 1.0 - exp(-RISE_PACE * delta)) if grounded else world.origin.y
	var late := clampf(world.origin.y - _height, -0.12, 0.2)
	var down_by := (maxf(_drop, late) if late > 0.0 else _drop + late) + _dip.x
	if absf(down_by) > 0.0005:
		var above := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(_hips)).basis
		_skeleton.set_bone_pose_position(_hips, _skeleton.get_bone_pose_position(_hips) + above.inverse() * (Vector3.DOWN * down_by))
	for k: int in 2:
		_bend_leg(k, feet[k], _yaw[k])
	_aim_gaze(delta)


## Pose le pied à la hauteur du sol sous lui, et le couche sur la pente. La hauteur se lisse dans le monde :
## un pied posé garde la sienne pendant que le corps monte.
func _on_ground(k: int, foot: Transform3D, world: Transform3D, delta: float) -> Transform3D:
	var height := world.origin.y
	var normal := Vector3.UP
	if grounded and foot_ground > 0.0:
		var at := world * foot.origin
		var hit := _floor_under(at, world.origin.y)
		if not hit.is_empty():
			normal = Vector3.UP.slerp(hit.normal, foot_ground).normalized()
			height = hit.position.y + ANKLE * (1.0 / normal.y - 1.0)
			# La pointe au bord d'une marche : le pied se pose dessus, pas dedans.
			var toe := world * (foot * (_soles[k][1] as Vector3))
			var front := _floor_under(toe, world.origin.y)
			if not front.is_empty():
				var expected: float = hit.position.y - (hit.normal.x * (toe.x - at.x) + hit.normal.z * (toe.z - at.z)) / hit.normal.y
				height += maxf(front.position.y - expected, 0.0)
			height = lerpf(world.origin.y, height, foot_ground)
	var part := 1.0 - exp(-FEEL_PACE * delta)
	_floor[k] = move_toward(_floor[k], height, (1.8 + 1.5 * _speed) * delta) if grounded else height # sans retard sur une pente
	_slope[k] = _slope[k].lerp(normal, part).normalized()
	_ground[k] = clampf(_floor[k] - world.origin.y, -FEEL_UP, FEEL_UP)
	if absf(_ground[k]) < 0.0005 and _slope[k].y > 0.99999:
		return foot
	foot.origin.y += _ground[k]
	var tilt := Quaternion(Vector3.UP, (world.basis.inverse() * _slope[k]).normalized())
	var angle := tilt.get_angle()
	if angle > 0.001:
		foot.basis = Basis(Quaternion.IDENTITY.slerp(tilt, minf(1.0, deg_to_rad(MAX_TILT) / angle))) * foot.basis
	return foot


func _floor_under(at: Vector3, level: float) -> Dictionary:
	at.y = level
	var hit := _skeleton.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(at + Vector3.UP * FEEL_UP, at + Vector3.DOWN * FEEL_UP, 1))
	return hit if not hit.is_empty() and hit.normal.y > 0.6 else {}


## Mesure l'élan et les réceptions sur le déplacement affiché : juste aussi chez les autres joueurs.
func _feel_weight(speed: Vector3, at: Vector3, delta: float) -> void:
	if delta <= 0.0:
		return
	if grounded and not _was_grounded and _fall > LAND_FROM:
		_dip.y += minf((_fall - LAND_FROM) * 1.0, LAND_DIP * LAND_PACE * 2.7) * weight # le ressort en rend 1 / (2,7 vivacité)
		landed.emit(at, _fall)
	_was_grounded = grounded
	_fall = 0.0 if grounded else lerpf(_fall, maxf(-speed.y, 0.0), 1.0 - exp(-30.0 * delta))
	_dip = _ease(_dip, 0.0, LAND_PACE, delta)
	_dip.x = clampf(_dip.x, 0.0, LAND_DIP * maxf(weight, 0.01))
	var before := _travel
	_travel = _travel.lerp(speed * Vector3(1, 0, 1), 1.0 - exp(-14.0 * delta))
	_push = _push.lerp((_travel - before) / delta if grounded else Vector3.ZERO, 1.0 - exp(-12.0 * delta))


## Penché dans le sens de l'accélération, comme pour garder l'équilibre.
func _lean_into_push(world: Transform3D) -> void:
	var push := (world.basis.inverse() * _push).z
	var angle := deg_to_rad(PUSH_LEAN) * weight * tanh(push * 0.1)
	if absf(angle) < 0.003:
		return
	for bone: String in ["Spine", "Chest"]:
		var id := _skeleton.find_bone(bone)
		var above := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(id)).basis.get_rotation_quaternion()
		_skeleton.set_bone_pose_rotation(id, above.inverse() * Quaternion(Vector3.RIGHT, angle * 0.5) * above * _skeleton.get_bone_pose_rotation(id))


## Le dos se courbe os par os, vers l'avant et vers la jambe d'appui, au lieu de pencher d'un bloc.
func _curve_back(delta: float) -> void:
	var high := _skeleton.get_bone_global_pose(_hips).origin.y
	_mean = high if _mean == 0.0 else lerpf(_mean, high, 1.0 - exp(-2.5 * delta))
	_swing = maxf(lerpf(_swing, absf(high - _mean) * 1.4, 1.0 - exp(-4.0 * delta)), 0.008)
	var low := clampf((_mean - high) / _swing, -1.0, 1.0) if not still and grounded else 0.0
	_squash.x = lerpf(_squash.x, low, 1.0 - exp(-40.0 * delta))
	_squash.y = lerpf(_squash.y, _squash.x, 1.0 - exp(-delta / CURVE_LAG))
	_hang = lerpf(_hang, _weight[0] - _weight[1] if not still else 0.0, 1.0 - exp(-12.0 * delta))
	_curve = move_toward(_curve, curve * (1.0 - untwist) if grounded and not aiming else 0.0, delta * 5.0)
	if _curve <= 0.001:
		return
	var base := _by_speed(CURVE_BASE)
	var beat := _by_speed(CURVE_BEAT)
	var side := _by_speed(CURVE_SIDE)
	for bone: String in CURVE_SHARE:
		var id := _skeleton.find_bone(bone)
		var ahead := deg_to_rad(base + beat * (_squash.x if bone == "Spine" else _squash.y)) * CURVE_SHARE[bone] * _curve
		var aside := -deg_to_rad(side) * _hang * CURVE_SHARE[bone] * _curve
		var above := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(id)).basis.get_rotation_quaternion()
		_skeleton.set_bone_pose_rotation(id, above.inverse() * Quaternion(Vector3.RIGHT, ahead) * Quaternion(Vector3.BACK, aside) * above * _skeleton.get_bone_pose_rotation(id))


func _by_speed(values: Array[float]) -> float:
	for k: int in range(1, CURVE_SPEEDS.size()):
		if _speed < CURVE_SPEEDS[k]:
			return lerpf(values[k - 1], values[k], inverse_lerp(CURVE_SPEEDS[k - 1], CURVE_SPEEDS[k], _speed))
	return values[-1]


## L'objet suit les mains avec du retard, surtout s'il est lourd : les bras se tendent vers lui au lieu de se fermer dans le vide.
func _hold_object(delta: float) -> void:
	if is_instance_valid(carried):
		_carry_at = carried.get_global_transform_interpolated().origin
		_wrists = carried.poignets
		_carry = move_toward(_carry, 1.0, delta / maxf(carry_time, 0.01))
	else:
		_carry = move_toward(_carry, 0.0, delta * 9.0)
	if _carry <= 0.0:
		return
	var center := _skeleton.get_global_transform_interpolated().affine_inverse() * _carry_at
	for k: int in 2:
		var side := 1.0 if k == 0 else -1.0
		var hand := _skeleton.get_bone_global_pose(grip._bones[k][2]).origin
		var goal := center + Vector3(side * _wrists.x, _wrists.y, _wrists.z)
		goal.y = maxf(goal.y, 0.06) # pas dans le sol
		WallGrips._reach(_skeleton, grip._bones[k], (goal - hand) * smoothstep(0.0, 1.0, _carry), side, INF)
		# Les doigts passent sous l'objet ou le long de ses côtés, au lieu de pendre.
		var bone := grip._bones[k][2]
		var turn := _skeleton.get_bone_global_pose(bone).basis.get_rotation_quaternion()
		var fingers := Quaternion(turn * Vector3.UP, Vector3(-side * 0.25, 0.1, 1.0).normalized())
		var part := smoothstep(0.0, 1.0, _carry) * minf(1.0, deg_to_rad(MAX_WRIST) / maxf(fingers.get_angle(), 0.01))
		var above := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
		_skeleton.set_bone_pose_rotation(bone, above.inverse() * Quaternion.IDENTITY.slerp(fingers, part) * turn)


static func _flat_angle(way: Vector3) -> float:
	return atan2(way.x, way.z)


## Vers où pointe le pied dans le monde, lu sur son axe de côté : juste même talon levé.
func _foot_angle(k: int, foot: Basis) -> float:
	return _flat_angle((foot * _sides[k]).cross(Vector3.UP))


## L'attente lève ce pied elle-même : on ne le retient pas au sol.
func _steps_alone(k: int) -> bool:
	return still and [left_step, right_step][k] > 0.5


## Un pied à la fois : le pied du côté où l'on tourne part le premier, l'autre le rejoint.
func _small_steps(feet: Array[Transform3D], world: Transform3D, delta: float) -> void:
	var turning := absf(spin) > 0.4
	if _stepping < 0:
		var limit := deg_to_rad(STEP_AT if turning else SETTLE_AT)
		var errors: Array[float] = []
		for k: int in 2:
			errors.append(0.0 if _steps_alone(k) else maxf(absf(_yaw[k]) / limit, _slip[k].length() / (0.12 if turning else 0.04)))
		if maxf(errors[0], errors[1]) < 1.0:
			return
		if minf(errors[0], errors[1]) < 1.0:
			_stepping = 0 if errors[0] > errors[1] else 1
		elif turning and _step_time > STEP_TIME * 2.0:
			_stepping = 0 if spin > 0.0 else 1 # premier pas : côté du virage (à gauche si l'angle augmente)
		else:
			_stepping = 1 - _stepped
		_step_time = 0.0
		_step_from = world * feet[_stepping].origin + _slip[_stepping]
		_step_yaw = _heading[_stepping]
	_step_time += delta
	var k := _stepping
	if k < 0:
		return
	# Plus il tourne vite, plus le pas est rapide et va loin.
	var length := STEP_TIME / clampf(1.0 + absf(spin) * 0.08, 1.0, 1.35)
	var part := clampf(_step_time / length, 0.0, 1.0)
	var ease_in := smoothstep(0.0, 1.0, part)
	var lead := clampf(spin * 0.2, -deg_to_rad(MAX_LEAD), deg_to_rad(MAX_LEAD))
	var goal := world * (feet[k].origin.rotated(Vector3.UP, lead))
	var plain := _foot_angle(k, world.basis * feet[k].basis)
	_yaw[k] = angle_difference(plain, lerp_angle(_step_yaw, plain + lead, ease_in))
	_slip[k] = (_step_from.lerp(goal, ease_in) - world * feet[k].origin) * Vector3(1, 0, 1)
	_lift[k] = sin(PI * part) * STEP_HIGH
	if part >= 1.0:
		_stepped = k
		_stepping = -1
		_step_time = 0.0
		_down[k] = false # il se verrouille ici à partir de cette image


## Le buste part le premier vers la nouvelle direction, et penche un peu vers l'intérieur en avançant.
func _lean_into_turn() -> void:
	var ahead := deg_to_rad(TURN_AHEAD) * tanh(spin * 0.3)
	var lean := -deg_to_rad(LEAN) * tanh(spin * _speed * 0.12)
	if absf(ahead) + absf(lean) < 0.005:
		return
	for bone: String in ["Spine", "Chest"]:
		var id := _skeleton.find_bone(bone)
		var above := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(id)).basis.get_rotation_quaternion()
		var turn := above.inverse() * Quaternion(Vector3.UP, ahead * 0.5) * Quaternion(Vector3.BACK, lean * 0.5) * above
		_skeleton.set_bone_pose_rotation(id, turn * _skeleton.get_bone_pose_rotation(id))


## Il se déplace sans viser : son regard annonce sa direction.
func leads() -> bool:
	return _lead_left > 0.0 and not aiming


## Garde la dernière direction un instant : entre deux touches, la tête ne repart pas vers la caméra.
func _follow_way(delta: float) -> void:
	_lead_left = maxf(_lead_left - delta, 0.0)
	if way != Vector3.ZERO:
		_way_kept = way
		_lead_left = LEAD_KEEP


## Angle entre le corps et ce qu'il regarde. Vers l'arrière, il va du côté où le corps
## tourne déjà : la tête ne saute jamais d'une épaule à l'autre.
func _wanted_turn(body_yaw: float) -> float:
	var angle := angle_difference(body_yaw, _flat_angle(_way_kept if leads() else aim))
	if aiming:
		return angle
	var top := deg_to_rad(LEAD_MAX if leads() else GAZE_YAW * 2.0)
	var behind := smoothstep(deg_to_rad(140.0), PI, absf(angle))
	return lerpf(clampf(angle, -top, top), top * tanh(spin) if leads() else 0.0, behind)


## Ressort sans rebond : (angle, vitesse) rejoint `goal` en démarrant et en finissant en douceur.
static func _ease(now: Vector2, goal: float, quickness: float, delta: float) -> Vector2:
	var gap := now.x - goal
	var pull := (now.y + quickness * gap) * delta
	return Vector2(goal + (gap + pull) * exp(-quickness * delta), (now.y - quickness * pull) * exp(-quickness * delta))


## Le dos se tord vers là où il regarde ; le bassin et les jambes gardent leur direction.
func _twist_to_gaze(body_yaw: float, delta: float) -> void:
	var top := deg_to_rad(TORSION)
	var wanted := _wanted_turn(body_yaw) * torso_follow * torsion
	wanted = move_toward(wanted, 0.0, absf(deg_to_rad(TURN_AHEAD) * tanh(spin * 0.3))) # déjà donnée par `_lean_into_turn`
	_torsion = _ease(_torsion, top * tanh(wanted / top), TORSION_PACE, delta)
	if absf(_torsion.x) < 0.002:
		return
	for bone: String in TORSION_SHARE:
		var id := _skeleton.find_bone(bone)
		var above := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(id)).basis.get_rotation_quaternion()
		_skeleton.set_bone_pose_rotation(id, above.inverse() * Quaternion(Vector3.UP, _torsion.x * TORSION_SHARE[bone]) * above * _skeleton.get_bone_pose_rotation(id))


## Dernière pose avant les ressorts : leurs limites se comptent à partir d'elle.
func _remember(_delta: float) -> void:
	for bone: int in _limited:
		_before[bone] = _skeleton.get_bone_pose_rotation(bone)


## Les pas de côté tournent le bassin, le buste vise : la torsion se répartit du bassin au haut du dos.
## Les cuisses gardent leur direction, donc les genoux et les pieds aussi.
func _face_target() -> void:
	var angle := -twist * untwist
	if absf(angle) < 0.01:
		return
	var thighs: Array[Basis] = []
	for k: int in 2:
		thighs.append(_skeleton.get_bone_global_pose(_legs[k][0]).basis)
	var chain: Array[int] = [_hips, _skeleton.find_bone("Spine"), _skeleton.find_bone("Chest")]
	for k: int in 3:
		var above := _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(chain[k])).basis.get_rotation_quaternion()
		var turn := above.inverse() * Quaternion(Vector3.UP, angle * UNTWIST[k]) * above
		_skeleton.set_bone_pose_rotation(chain[k], turn * _skeleton.get_bone_pose_rotation(chain[k]))
	var hips := _skeleton.get_bone_global_pose(_hips).basis
	for k: int in 2:
		_skeleton.set_bone_pose_rotation(_legs[k][0], (hips.inverse() * thighs[k]).get_rotation_quaternion())


## Le point regardé rejoint la visée avec un léger retard ; le cou n'en prend qu'une petite part.
func _aim_gaze(delta: float) -> void:
	var where := _skeleton.get_global_transform_interpolated() * _skeleton.get_bone_global_pose(_looks[1].bone).origin
	if gaze <= 0.0:
		_turned = Vector2(_wanted_turn(_body_yaw), 0.0)
		_looking = aim.y
	_turned = _ease(_turned, _wanted_turn(_body_yaw), LEAD_PACE if leads() else GAZE_PACE, delta)
	_looking = lerpf(_looking, aim.y, 1.0 - exp(-delta / GAZE_LAG))
	var flat := Vector3.BACK.rotated(Vector3.UP, _body_yaw + _turned.x) * sqrt(maxf(1.0 - _looking * _looking, 0.0))
	_target.global_position = where + (flat + Vector3.UP * _looking) * 10.0
	for k: int in 2:
		_looks[k].influence = gaze * (GAZE.values()[k] as float)


func _leg_length(k: int) -> float:
	return _skeleton.get_bone_pose_position(_legs[k][1]).length() + _skeleton.get_bone_pose_position(_legs[k][2]).length()


## Amène la cheville à sa place sans changer le côté où plie le genou ni l'inclinaison du pied.
func _bend_leg(k: int, foot: Transform3D, yaw: float) -> void:
	var thigh := _skeleton.get_bone_global_pose(_legs[k][0])
	var shin := _skeleton.get_bone_global_pose(_legs[k][1])
	var ankle := _skeleton.get_bone_global_pose(_legs[k][2]).origin
	var upper := (shin.origin - thigh.origin).length()
	var lower := (ankle - shin.origin).length()
	var way := (foot.origin - thigh.origin).normalized()
	var far := maxf((foot.origin - thigh.origin).length(), absf(upper - lower) + 0.01)
	var full := (upper + lower) * REACH
	var soft := (upper + lower) * SOFT
	if far > full - soft: # près d'être tendue, elle ralentit
		far = full - soft * exp(-(far - full + soft) / soft)
	var ahead := foot.basis * ((_soles[k][1] as Vector3) - (_soles[k][0] as Vector3)) # jambe tendue : vers la pointe du pied
	var line := (ankle - thigh.origin).normalized()
	var bend := (shin.origin - thigh.origin).slide(line) + ahead.slide(line) * 0.05
	bend = (Quaternion(Vector3.UP, yaw * 0.5) * Quaternion(line, way) * bend).slide(way).normalized() # le genou suit la pointe du pied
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
