class_name WallGrips
extends RefCounted
## Prises de l'escalade. Au chargement, `prepare` recentre le clip, l'approche du mur et note quand chaque main et
## chaque pied tient. En jeu, un membre qui tient ne bouge plus dans le monde ; à chaque nouvelle prise, il vise un
## endroit un peu différent, tiré au hasard. Purement visuel : chaque écran a ses propres prises.

const CLIP: StringName = &"mixamo/ClimbWall"
const LIMBS: Array[Array] = [["LeftUpperArm", "LeftLowerArm", "LeftHand"], ["RightUpperArm", "RightLowerArm", "RightHand"],
	["LeftUpperLeg", "LeftLowerLeg", "LeftFoot"], ["RightUpperLeg", "RightLowerLeg", "RightFoot"]]
const WALL: float = 0.27 ## m entre l'axe du corps et le poignet qui tient ; le mur est à 0,30
const SWAY: float = 0.6 ## part gardée du balancement de côté du bassin : le clip est joué bien plus vite que l'original
const SAMPLES: int = 60
## Écart au hasard : [de côté, vers le bas, vers le haut], en m.
const HANDS: Array[float] = [0.07, 0.12, 0.01] ## plus haut, le bras serait trop court
const FEET: Array[float] = [0.05, 0.01, 0.06] ## plus bas, la jambe serait trop courte à la fin
const MAX_GAP: float = 0.22 ## m entre la prise et l'animation ; au-delà il lâche en glissant
const AIM_RATE: float = 16.0 ## par s, le membre en l'air part vers sa nouvelle prise
const FADE: float = 8.0 ## par s, entrée et sortie de l'escalade
const REACH: float = 0.985
const ANKLE_WALL: float = 0.15 ## m, avance permise à la cheville : la pointe du pied touche le mur, pas le tibia
const JOINT_WALL: float = 0.19 ## m, avance permise au genou et au coude : au-delà ils s'ouvrent vers l'extérieur au lieu d'entrer dans le mur
const MAX_OPEN: float = 80.0 ## degrés

var climbing: bool = false
var weight: float = 0.0

var _bones: Array[PackedInt32Array] = []
var _holding: Array[bool] = [false, false, false, false]
var _gap: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO] ## prise moins animation, dans le monde
var _next: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO] ## prochaine prise, dans l'axe du corps
var _last: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]


func _init(skeleton: Skeleton3D) -> void:
	for limb: Array in LIMBS:
		_bones.append(PackedInt32Array(limb.map(func(bone: String) -> int: return skeleton.find_bone(bone))))
	for k: int in 4:
		_next[k] = _draw(k)


static func _draw(k: int) -> Vector3:
	var room := HANDS if k < 2 else FEET
	return Vector3(randf_range(-room[0], room[0]), randf_range(-room[1], room[2]), 0.0)


## `held` : gauche, droite (mains), gauche, droite (pieds), 1 quand le clip dit que ça tient.
func apply(skeleton: Skeleton3D, held: Vector4, delta: float) -> void:
	weight = move_toward(weight, 1.0 if climbing else 0.0, delta * FADE)
	if weight <= 0.0:
		_holding.fill(false)
		_gap.fill(Vector3.ZERO)
		return
	var world := skeleton.get_global_transform_interpolated()
	for k: int in 4:
		var at := world * skeleton.get_bone_global_pose(_bones[k][2]).origin
		var holds := climbing and held[k] > 0.5
		if holds and _holding[k]:
			_gap[k] = (_gap[k] - (at - _last[k])).limit_length(MAX_GAP) # la prise reste où elle est
		elif not holds:
			if _holding[k]:
				_next[k] = _draw(k)
			_gap[k] = _gap[k].lerp(world.basis * _next[k], 1.0 - exp(-AIM_RATE * delta))
		_holding[k] = holds
		_last[k] = at
		var part := smoothstep(0.0, 1.0, weight)
		var by := world.basis.inverse() * _gap[k] * part
		if k >= 2:
			by.z -= maxf(skeleton.get_bone_global_pose(_bones[k][2]).origin.z + by.z - ANKLE_WALL, 0.0) * part
		_reach(skeleton, _bones[k], by, 1.0 if k % 2 == 0 else -1.0, lerpf(0.6, JOINT_WALL, part))


## Déplace le bout du membre sans changer son orientation ni le côté où plie le coude ou le genou.
static func _reach(skeleton: Skeleton3D, bones: PackedInt32Array, by: Vector3, side: float, wall: float) -> void:
	var top := skeleton.get_bone_global_pose(bones[0])
	var middle := skeleton.get_bone_global_pose(bones[1])
	var tip := skeleton.get_bone_global_pose(bones[2])
	var upper := top.origin.distance_to(middle.origin)
	var lower := middle.origin.distance_to(tip.origin)
	var to := tip.origin + by - top.origin
	var far := clampf(to.length(), absf(upper - lower) + 0.02, maxf((upper + lower) * REACH, top.origin.distance_to(tip.origin)))
	var way := to.normalized()
	var line := (tip.origin - top.origin).normalized()
	var bend := (Quaternion(line, way) * (middle.origin - top.origin).slide(line)).slide(way).normalized()
	var along := (upper * upper + far * far - lower * lower) / (2.0 * far)
	var out := sqrt(maxf(upper * upper - along * along, 0.0))
	var center := top.origin + way * along
	if center.z + bend.z * out > wall: # tourne l'articulation autour du membre, juste assez
		var turn := signf(way.cross(bend).x * side)
		var low := 0.0
		var high := deg_to_rad(MAX_OPEN)
		for step: int in 10:
			var middle_turn := (low + high) * 0.5
			if center.z + bend.rotated(way, middle_turn * turn).z * out > wall:
				low = middle_turn
			else:
				high = middle_turn
		bend = bend.rotated(way, high * turn)
	var joint := center + bend * out
	var end := top.origin + way * far
	top.basis = Basis(Quaternion((middle.origin - top.origin).normalized(), (joint - top.origin).normalized())) * top.basis
	middle.basis = Basis(Quaternion((tip.origin - middle.origin).normalized(), (end - joint).normalized())) * middle.basis
	var above := skeleton.get_bone_global_pose(skeleton.get_bone_parent(bones[0])).basis
	skeleton.set_bone_pose_rotation(bones[0], (above.inverse() * top.basis).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(bones[1], (top.basis.inverse() * middle.basis).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(bones[2], (middle.basis.inverse() * tip.basis).get_rotation_quaternion())


# --- Au chargement -------------------------------------------------------

## Une fois par corps : la bibliothèque est partagée par tous les personnages qui ont ce corps.
static func prepare(clip: Animation, base: String, skeleton: Skeleton3D) -> void:
	if clip.find_track("Appuis:grips", Animation.TYPE_VALUE) >= 0:
		return
	var paths: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	for k: int in SAMPLES:
		var world := PoseFixes._world(clip, base, skeleton, clip.length * k / SAMPLES)
		for limb: int in 4:
			paths[limb].append(world[skeleton.find_bone(LIMBS[limb][2])].origin)
	# Tenir, c'est descendre à la vitesse habituelle : dans le clip, le corps reste sur place et le mur défile.
	var speeds: Array[float] = []
	for limb: int in 4:
		for k: int in SAMPLES:
			speeds.append(paths[limb][(k + 1) % SAMPLES].y - paths[limb][k].y)
	var sorted := speeds.duplicate()
	sorted.sort()
	var usual: float = sorted[int(sorted.size() * 0.35)]
	var track := clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(track, "Appuis:grips")
	var depth := 0.0
	var count := 0
	for k: int in SAMPLES + 1:
		var held := Vector4.ZERO
		for limb: int in 4:
			var speed := speeds[limb * SAMPLES + k % SAMPLES]
			held[limb] = 1.0 if speed < usual * 0.35 and speed > usual * 2.0 else 0.0
			if limb < 2 and held[limb] > 0.5:
				depth += paths[limb][k % SAMPLES].z
				count += 1
		clip.track_insert_key(track, clip.length * k / SAMPLES, held)
	var hips := clip.find_track(NodePath(base + ":Hips"), Animation.TYPE_POSITION_3D)
	var above := skeleton.get_bone_global_rest(skeleton.get_bone_parent(skeleton.find_bone("Hips")))
	var middle := 0.0
	var keys := clip.track_get_key_count(hips)
	for key: int in keys:
		middle += (above * (clip.track_get_key_value(hips, key) as Vector3)).x / keys
	for key: int in keys:
		var place := above * (clip.track_get_key_value(hips, key) as Vector3)
		place.x = (place.x - middle) * SWAY
		place.z += WALL - depth / maxi(count, 1)
		clip.track_set_key_value(hips, key, above.affine_inverse() * place)
	if OS.get_cmdline_user_args().has("--cycles"):
		print("  escalade : prises à %.2f m/s, mur rapproché de %.2f m" % [-usual * SAMPLES / clip.length, WALL - depth / maxi(count, 1)])
