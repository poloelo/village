class_name Eyes
extends RefCounted
## Les yeux : ils partent vers ce qu'il regarde avant la tête, bougent un peu tout seuls et clignent.
## Affichage seulement, calculé sur chaque machine : les coups d'œil au hasard ne passent pas par le réseau.
## Un corps sans os `LeftEye` et `RightEye` (le loup) n'en a pas : rien ne se passe.

const BONES: Array[String] = ["LeftEye", "RightEye"]
const LID: StringName = &"Eye_closed"
const MAX_YAW: float = 26.0 ## degrés, avant que l'iris ne passe sous le coin de la paupière
const MAX_PITCH: float = 12.0
const PACE: float = 45.0 ## vivacité, par s : bien plus que la tête (BodyMotion.GAZE_PACE)
const HEIGHT: float = 0.6 ## part de l'écart de haut en bas ; la caméra est au-dessus de lui, il ne fixe pas le sol
const FORESEE: float = 0.18 ## s : quand la tête tourne d'elle-même, les yeux sont déjà là où elle va
## Petits mouvements au hasard : [degrés, durée la plus courte, la plus longue en s].
const DART: Array[float] = [4.0, 0.5, 1.8]
const GLANCE: Array[float] = [20.0, 0.6, 1.3] ## coup d'œil de côté, à l'arrêt seulement
const GLANCE_ODDS: float = 0.22
## Clignement : fermeture, yeux clos, ouverture, en s.
const CLOSING: float = 0.06
const SHUT: float = 0.04
const OPENING: float = 0.14
const TWICE_ODDS: float = 0.15
const JUMP: float = 14.0 ## degrés de saut du regard qui peuvent faire cligner
const FULL: float = 1.1 ## un peu plus que 1 : à 1, il reste une fente
const LID_FOLLOW: float = 0.018 ## la paupière descend quand il regarde en bas, par degré

var share: float = 0.0 ## 1 quand il regarde sa cible, 0 quand l'animation décide
var follow: float = 1.0 ## réglages du panneau F1
var blink_every: float = 4.0
var calm: bool = false ## à l'arrêt, sans viser : il peut jeter un œil de côté
var asleep: bool = false ## assommé : yeux fermés
var turn := Vector2.ZERO ## degrés affichés par rapport à la tête : vers la gauche, vers le haut
var closed: float = 0.0 ## paupières affichées, 1 fermées

var _skeleton: Skeleton3D
var _mesh: MeshInstance3D
var _lid: int = -1
var _head: int
var _eyes: Array[int] = []
var _yaw := Vector2.ZERO ## degrés, degrés par s
var _pitch := Vector2.ZERO
var _head_yaw: float = 0.0
var _head_speed: float = 0.0
var _dart := Vector2.ZERO
var _dart_left: float = 0.0
var _blink: float = INF ## s depuis le début du clignement
var _next_blink: float = 1.0
var _drowsy: float = 0.0


func _init(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	_head = skeleton.find_bone("Head")
	for bone: String in BONES:
		if skeleton.find_bone(bone) >= 0:
			_eyes.append(skeleton.find_bone(bone))
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		if mesh.find_blend_shape_by_name(LID) >= 0:
			_mesh = mesh
			_lid = mesh.find_blend_shape_by_name(LID)


## `yaw` : ce qu'il veut regarder, par rapport au corps, en radians, positif à gauche. `height` : de -1 à 1.
func apply(yaw: float, height: float, delta: float) -> void:
	if _eyes.is_empty() or delta <= 0.0:
		return
	var rest := _skeleton.get_bone_global_rest(_head).basis.get_rotation_quaternion()
	var ahead := _skeleton.get_bone_global_pose(_head).basis.get_rotation_quaternion() * rest.inverse() * Vector3.BACK
	var head_yaw := rad_to_deg(atan2(ahead.x, ahead.z))
	_head_speed = lerpf(_head_speed, wrapf(head_yaw - _head_yaw, -180.0, 180.0) / delta, 1.0 - exp(-12.0 * delta))
	_head_yaw = head_yaw
	_wander(delta)
	var part := share * follow
	var aside := lerpf(_head_speed * FORESEE * follow, wrapf(rad_to_deg(yaw) - head_yaw, -180.0, 180.0), part)
	var up := rad_to_deg(asin(clampf(height, -1.0, 1.0)) - asin(clampf(ahead.y, -1.0, 1.0))) * HEIGHT * part
	var goal := Vector2(_soft(aside + _dart.x, MAX_YAW), _soft(up + _dart.y, MAX_PITCH))
	if goal.distance_to(turn) > JUMP and _blink > 1.5 and randf() < 0.4:
		_start_blink()
	_yaw = BodyMotion._ease(_yaw, goal.x, PACE, delta)
	_pitch = BodyMotion._ease(_pitch, goal.y, PACE, delta)
	turn = Vector2(_yaw.x, _pitch.x)
	var look := Quaternion(Vector3.UP, deg_to_rad(turn.x)) * Quaternion(Vector3.RIGHT, -deg_to_rad(turn.y))
	for eye: int in _eyes: # tourné dans le repère de la tête droite, quel que soit l'axe de l'os
		_skeleton.set_bone_pose_rotation(eye, rest.inverse() * look * rest * _skeleton.get_bone_rest(eye).basis.get_rotation_quaternion())
	_move_lids(delta)


## Droit au début, puis de plus en plus dur : l'œil ne bute jamais d'un coup.
static func _soft(angle: float, top: float) -> float:
	return top * tanh(angle / top)


func _wander(delta: float) -> void:
	_dart_left -= delta
	if _dart_left > 0.0 and (calm or absf(_dart.x) <= DART[0]):
		return
	var wide := calm and absf(_dart.x) <= DART[0] and randf() < GLANCE_ODDS # jamais deux coups d'œil de suite
	var kind := GLANCE if wide else DART
	_dart_left = randf_range(kind[1], kind[2])
	if wide:
		_dart = Vector2(kind[0] * randf_range(0.7, 1.0) * (1.0 if randf() < 0.5 else -1.0), randf_range(-2.0, 2.0))
	else:
		_dart = Vector2(randf_range(-1.0, 1.0), randf_range(-0.4, 0.4)) * kind[0]


func _start_blink() -> void:
	_blink = 0.0
	_next_blink = blink_every * randf_range(0.5, 1.5)
	if randf() < TWICE_ODDS:
		_next_blink = CLOSING + SHUT + OPENING + 0.05


func _move_lids(delta: float) -> void:
	_blink += delta
	_next_blink -= delta
	if blink_every > 0.0 and _next_blink <= 0.0:
		_start_blink()
	_drowsy = move_toward(_drowsy, 1.0 if asleep else 0.0, delta * 4.0)
	var shut := smoothstep(0.0, CLOSING, _blink) * (1.0 - smoothstep(0.0, OPENING, _blink - CLOSING - SHUT))
	closed = lerpf(clampf(-turn.y * LID_FOLLOW, -0.15, 0.25), FULL, maxf(shut, _drowsy))
	if _mesh != null:
		_mesh.set_blend_shape_value(_lid, closed)
