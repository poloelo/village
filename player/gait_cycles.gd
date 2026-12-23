class_name GaitCycles
extends RefCounted
## Cycles de marche et de course d'un corps, mesurés au chargement sur ses propres pieds.
## Chaque clip est recopié en un cycle d'une seconde qui pose le pied gauche à 0 et le droit à 0,5 :
## tous se mélangent alors sur le même pied. Deux pistes disent quand chaque pied est posé, deux
## autres de combien le décaler pour qu'il recule à vitesse constante. Une seule mesure par corps.

const LIBRARY: StringName = &"cycles"
const FORWARD: Array[StringName] = [&"Walk", &"Run", &"JogForward", &"CrouchedWalk", &"CarryWalk", &"CarryRun", &"HeavyWalk", &"WolfWalk", &"WolfRun"]
## Cycles lus ailleurs que dans le .glb du corps : [nom du cycle, clip].
const ELSEWHERE: Dictionary[StringName, StringName] = {&"JogForward": &"mixamo/JogForward", &"CrouchedWalk": &"mixamo/CrouchedWalk"}
const AROUND: Dictionary[StringName, Vector3] = {
	&"MocapWalkBack": Vector3.BACK * -1.0, &"MocapWalkLeft": Vector3.RIGHT, &"MocapWalkRight": Vector3.LEFT}
## Biais fabriqués en mélangeant deux cycles : mesurés eux aussi, car leur foulée n'est pas la moyenne des deux.
const DIAGONALS: Dictionary[StringName, Array] = {
	&"AvantGauche": [&"Walk", &"MocapWalkLeft"], &"AvantDroite": [&"Walk", &"MocapWalkRight"]}
## Directions fabriquées en tournant le bassin d'un cycle, en degrés vers la gauche.
const TURNED: Dictionary[StringName, Array] = {
	&"GaucheArriere": [&"MocapWalkLeft", 20.0], &"DroiteArriere": [&"MocapWalkRight", -20.0],
	&"ReculDroite": [&"MocapWalkBack", 45.0], &"ReculGauche": [&"MocapWalkBack", -45.0],
	&"ReculDroiteToute": [&"MocapWalkBack", 75.0], &"ReculGaucheToute": [&"MocapWalkBack", -75.0]}
## Marches capturées, trop accroupies pour nos corps : le bassin remonte jusqu'à ce que la jambe d'appui soit
## presque tendue. Part de la jambe utilisée au plus long ; 0,996 laisse 10° au genou.
const UPRIGHT: Dictionary[StringName, float] = {&"Walk": 0.996, &"MocapWalkBack": 0.98, &"MocapWalkLeft": 0.98, &"MocapWalkRight": 0.98,
	&"Run": 0.95}
## Dans ces mêmes clips, le pied posé pique du nez, orteils sous le sol : degrés à relever.
const TOES: Dictionary[StringName, float] = {&"Walk": 15.0, &"MocapWalkBack": 15.0, &"MocapWalkLeft": 15.0, &"MocapWalkRight": 15.0,
	&"Run": 16.0}
## Jambes droites vues de face : [m entre la cheville et le milieu du corps, degrés d'ouverture du pied], pied posé.
const STRAIGHT: Dictionary[StringName, Array] = {&"Walk": [0.09, 6.0], &"JogForward": [0.055, 5.0]}
const SWING_SIDE: float = 0.35 ## part gardée des écarts de côté du pied en l'air : il passe droit devant, pas en arc de cercle
const SWING_TURN: float = 0.5 ## idem pour son orientation
const KNEE_SHARE: float = 0.5 ## part de cette rotation prise à la hanche : le genou suit le pied
## Le pied prend la vitesse du sol avant de le toucher, au lieu de racler : part du temps en l'air où ça commence et finit.
const LANDING: Dictionary[StringName, Vector2] = {&"JogForward": Vector2(0.68, 0.93)}
## Rebond du bassin gardé. Joué plus vite que l'original, le rebond entier fait trembler tout le corps.
const BOUNCE: Dictionary[StringName, float] = {&"JogForward": 0.5}
const TRUNK: Array[String] = ["Hips", "Spine", "Chest", "Neck", "Head"]
const MAX_LIFT: float = 0.14 ## m
const LEGS: Array[String] = ["Left", "Right"]
const SAMPLES: int = 60 ## images par cycle
const LOW: float = 0.035 ## m au-dessus du point le plus bas : le pied peut être posé
const CLEAR: float = 0.05 ## m, hauteur de semelle voulue au milieu du pas en l'air : le pied ne traîne pas
const NO_STEP: float = 0.12 ## part du cycle sous laquelle un appui n'est qu'un frottement

static var _known: Dictionary[String, GaitCycles] = {}

var stride: Dictionary[StringName, float] = {} ## m parcourus par cycle
var length: Dictionary[StringName, float] = {} ## s, durée d'origine du cycle
var library := AnimationLibrary.new()
## Dessous de chaque pied dans le repère de son os : [talon, pointe]
var soles: Array[Array] = []
var turnout: Array[float] = [0.0, 0.0] ## radians, ouverture de chaque pied dans le maillage au repos
var torso_radius: float = 0.12 ## m, épaisseur du torse

var _ends: Dictionary[StringName, Array] = {} ## fin des deux appuis
var _skeleton: Skeleton3D
var _player: AnimationPlayer
var _path: String
var _bones: PackedInt32Array ## os du bassin aux pieds, parents d'abord


static func of(model: Node3D) -> GaitCycles:
	var key := model.scene_file_path
	if not _known.has(key):
		var made := GaitCycles.new()
		made._measure(model)
		_known[key] = made
	return _known[key]


## Vitesse du sol pour laquelle le clip d'origine ne glisse pas.
func speed(clip: StringName) -> float:
	return stride[clip] / length[clip]


static func way(clip: StringName) -> Vector3:
	return AROUND.get(clip, Vector3.BACK) # l'avant du personnage est +Z


func _measure(model: Node3D) -> void:
	_player = model.find_children("*", "AnimationPlayer")[0]
	_skeleton = model.find_children("*", "Skeleton3D")[0]
	_path = String(model.get_path_to(_skeleton))
	_measure_body(model)
	for side: String in LEGS:
		var bone := _skeleton.find_bone(side + "Foot")
		var chain: Array[int] = []
		while bone >= 0:
			chain.push_front(bone)
			bone = _skeleton.get_bone_parent(bone)
		for link: int in chain:
			if not _bones.has(link):
				_bones.append(link)
	for clip: StringName in FORWARD + AROUND.keys():
		if _player.has_animation(ELSEWHERE.get(clip, clip)):
			_add_cycle(clip, way(clip))
	for clip: StringName in DIAGONALS:
		if DIAGONALS[clip].all(func(part: StringName) -> bool: return stride.has(part)):
			_add_diagonal(clip, DIAGONALS[clip][0], DIAGONALS[clip][1])
	for clip: StringName in TURNED:
		if stride.has(TURNED[clip][0]):
			_add_turned(clip, TURNED[clip][0], deg_to_rad(TURNED[clip][1]))
	_skeleton = null
	_player = null


## Longueur des pieds et épaisseur du torse, lues sur le maillage au repos.
func _measure_body(model: Node3D) -> void:
	var feet: Array[Transform3D] = []
	var ends: Array[Vector2] = [] # z du talon et de la pointe
	for side: String in LEGS:
		var foot := _skeleton.get_bone_global_rest(_skeleton.find_bone(side + "Foot"))
		feet.append(foot)
		ends.append(Vector2(foot.origin.z - 0.03, foot.origin.z + 0.06))
	var low := _skeleton.get_bone_global_rest(_skeleton.find_bone("Spine")).origin.y
	var high := _skeleton.get_bone_global_rest(_skeleton.find_bone("Neck")).origin.y
	var depths := PackedFloat32Array()
	var prints: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]
	var mesh: MeshInstance3D = model.find_children("*", "MeshInstance3D")[0]
	for point: Vector3 in mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if point.y < 0.05:
			var k := 0 if point.x > 0.0 else 1
			prints[k].append(Vector2(point.x, point.z))
			ends[k] = Vector2(minf(ends[k].x, point.z), maxf(ends[k].y, point.z))
		elif point.y > low and point.y < high and absf(point.x) < 0.06:
			depths.append(absf(point.z))
	for k: int in 2:
		var at := feet[k].origin
		# Un peu en retrait : on pose le pied sur le talon et sur la plante, pas sur les bords.
		soles.append([feet[k].affine_inverse() * Vector3(at.x, 0, lerpf(ends[k].x, ends[k].y, 0.12)),
			feet[k].affine_inverse() * Vector3(at.x, 0, lerpf(ends[k].x, ends[k].y, 0.8))])
	for k: int in 2:
		turnout[k] = _long_axis(prints[k])
	if not depths.is_empty():
		depths.sort()
		torso_radius = clampf(depths[depths.size() / 2], 0.08, 0.25)


## Angle de la plus grande longueur d'une empreinte, par rapport à l'avant, positif vers la gauche.
static func _long_axis(points: PackedVector2Array) -> float:
	var middle := Vector2.ZERO
	for point: Vector2 in points:
		middle += point / points.size()
	var xx := 0.0
	var zz := 0.0
	var xz := 0.0
	for point: Vector2 in points:
		var gap := point - middle
		xx += gap.x * gap.x
		zz += gap.y * gap.y
		xz += gap.x * gap.y
	return 0.5 * atan2(2.0 * xz, zz - xx)


# --- Lecture d'un clip ---------------------------------------------------

func _tracks(source: Animation) -> Dictionary[int, Vector2i]:
	var found: Dictionary[int, Vector2i] = {}
	for bone: int in _skeleton.get_bone_count():
		var path := NodePath("%s:%s" % [_path, _skeleton.get_bone_name(bone)])
		found[bone] = Vector2i(source.find_track(path, Animation.TYPE_POSITION_3D), source.find_track(path, Animation.TYPE_ROTATION_3D))
	return found


func _pose(source: Animation, track: Vector2i, bone: int, at: float) -> Transform3D:
	var rest := _skeleton.get_bone_rest(bone)
	var turn := source.rotation_track_interpolate(track.y, at) if track.y >= 0 else rest.basis.get_rotation_quaternion()
	return Transform3D(Basis(turn), source.position_track_interpolate(track.x, at) if track.x >= 0 else rest.origin)


## Talon et pointe des deux pieds à cet instant : [[talon, pointe], [talon, pointe]]
func _feet(source: Animation, tracks: Dictionary[int, Vector2i], at: float) -> Array[PackedVector3Array]:
	var world: Dictionary[int, Transform3D] = {-1: Transform3D.IDENTITY}
	for bone: int in _bones:
		world[bone] = world[_skeleton.get_bone_parent(bone)] * _pose(source, tracks[bone], bone, at)
	var feet: Array[PackedVector3Array] = []
	for k: int in 2:
		var foot := world[_skeleton.find_bone(LEGS[k] + "Foot")]
		feet.append(PackedVector3Array([foot * (soles[k][0] as Vector3), foot * (soles[k][1] as Vector3)]))
	return feet


## Appuis d'un pied sur une suite d'images en boucle : [[première image, nombre d'images], ...]
func _stances(track: Array[PackedVector3Array], toward: Vector3) -> Array[Vector2i]:
	var count := track.size()
	var floor_y := INF
	for points: PackedVector3Array in track:
		floor_y = minf(floor_y, minf(points[0].y, points[1].y))
	var back := PackedFloat32Array() # recul du point d'appui, 0 en l'air
	for k: int in count:
		var next := track[(k + 1) % count]
		var low := 0 if track[k][0].y + next[0].y < track[k][1].y + next[1].y else 1
		var touches := (track[k][low].y + next[low].y) * 0.5 < floor_y + LOW
		back.append(maxf(-(next[low] - track[k][low]).dot(toward), 0.0) if touches else 0.0)
	var sorted := back.duplicate()
	sorted.sort()
	var usual := sorted[int(count * 0.85)]
	var on: Array[bool] = []
	for k: int in count:
		on.append(back[k] > usual * 0.4)
	for k: int in count: # un trou bref ne coupe pas l'appui
		if on[k]:
			for gap: int in range(2, maxi(int(count * 0.07), 2) + 1):
				if on[(k + gap) % count]:
					for fill: int in range(1, gap):
						on[(k + fill) % count] = true
	var found: Array[Vector2i] = []
	for k: int in count:
		if on[k] and not on[(k - 1 + count) % count]:
			var size := 1
			while size < count and on[(k + size) % count]:
				size += 1
			found.append(Vector2i(k, size))
	return found


# --- Fabrication d'un cycle ----------------------------------------------

func _add_cycle(clip: StringName, toward: Vector3) -> void:
	var source := _player.get_animation(ELSEWHERE.get(clip, clip))
	var tracks := _tracks(source)
	var total := source.length
	var count := int(clampf(total * 90.0, 60.0, 200.0))
	var feet: Array[Array] = [[] as Array[PackedVector3Array], [] as Array[PackedVector3Array]]
	for k: int in count:
		var both := _feet(source, tracks, total * k / count)
		feet[0].append(both[0])
		feet[1].append(both[1])
	var steps: Array[Array] = []
	for k: int in 2:
		var track: Array[PackedVector3Array] = feet[k]
		var all := _stances(track, toward)
		var longest := 0
		for step: Vector2i in all:
			longest = maxi(longest, step.y)
		steps.append(all.filter(func(step: Vector2i) -> bool: return step.y >= longest * 0.6 and step.y >= count * NO_STEP * (0.4 if total > 1.6 else 1.0)))
	if steps[0].is_empty() or steps[1].is_empty():
		push_warning("%s : appuis introuvables" % clip)
		return
	# Un clip peut contenir plusieurs foulées : on en garde une, celle qui se referme le mieux.
	var left: Vector2i = steps[0][0]
	var period := count
	if steps[0].size() > 1:
		var best := INF
		for k: int in steps[0].size() - 1:
			var gap := 0.0
			for foot: int in 2:
				gap += (feet[foot][steps[0][k].x][0] as Vector3).distance_to(feet[foot][steps[0][k + 1].x][0])
			if gap < best:
				best = gap
				left = steps[0][k]
				period = steps[0][k + 1].x - left.x
	var right := Vector2i(-1, 0)
	for step: Vector2i in steps[1]:
		var after := posmod(step.x - left.x, count)
		if after < period and (right.x < 0 or absf(after - period * 0.5) < absf(right.x - period * 0.5)):
			right = Vector2i(after, step.y)
	if right.x < 0:
		push_warning("%s : pas de pied droit" % clip)
		return
	var from := total * left.x / count
	var time := total * period / count
	var middle := float(right.x) / period
	# Phase du cycle -> instant du clip, dans l'ordre gauche, droite.
	var when := func(phase: float) -> float:
		return (phase * 2.0 * middle if phase < 0.5 else middle + (phase - 0.5) * 2.0 * (1.0 - middle)) * time
	var phase_of := func(part: float) -> float:
		return part / middle * 0.5 if part < middle else 0.5 + (part - middle) / (1.0 - middle) * 0.5
	var starts: Array[float] = [0.0, 0.5]
	var ends: Array[float] = [phase_of.call(float(left.y) / period), phase_of.call(minf(float(right.x + right.y) / period, middle + 0.95))]
	if right.x + right.y > period:
		ends[1] = 1.0 + phase_of.call(float(right.x + right.y) / period - 1.0)
	var cycle := Animation.new()
	cycle.length = 1.0
	cycle.loop_mode = Animation.LOOP_LINEAR
	var partial := period < count
	for bone: int in _skeleton.get_bone_count():
		for kind: int in 2:
			if tracks[bone][kind] < 0:
				continue
			var track := cycle.add_track(Animation.TYPE_POSITION_3D if kind == 0 else Animation.TYPE_ROTATION_3D)
			cycle.track_set_path(track, source.track_get_path(tracks[bone][kind]))
			for k: int in SAMPLES + 1:
				var phase := float(k) / SAMPLES
				var pose := _cut_pose(source, tracks[bone], bone, from, when.call(phase), time, partial)
				if kind == 0:
					cycle.position_track_insert_key(track, phase, pose.origin)
				else:
					cycle.rotation_track_insert_key(track, phase, pose.basis.get_rotation_quaternion())
	_center_hips(cycle, clip)
	if BOUNCE.has(clip):
		_calm(cycle, BOUNCE[clip])
	if STRAIGHT.has(clip):
		_straighten(cycle, starts, ends, deg_to_rad(STRAIGHT[clip][1]))
	if UPRIGHT.has(clip) and _player.has_animation(&"MocapWalkBack"): # pas le loup
		for side: String in LEGS: # après la recherche des appuis, qui lit le clip d'origine
			_raise_toes(cycle, side + "Foot", TOES[clip])
		_raise_hips(cycle, starts, ends, UPRIGHT[clip])
	_add_contacts(cycle, clip, toward, starts, ends)
	_ends[clip] = ends
	length[clip] = time
	library.add_animation(clip, cycle)


## Chaque clip porte le bassin plus ou moins en avant : sans ce recentrage, le corps entier avance
## ou recule de plusieurs centimètres en changeant d'allure.
func _center_hips(cycle: Animation, clip: StringName) -> void:
	var hips := _skeleton.find_bone("Hips")
	var track := _tracks(cycle)[hips].x
	if track < 0:
		return
	var above := _skeleton.get_bone_global_rest(_skeleton.get_bone_parent(hips))
	var mean := Vector3.ZERO
	for k: int in SAMPLES:
		mean += above * cycle.position_track_interpolate(track, float(k) / SAMPLES) / SAMPLES
	var gap := (mean - _skeleton.get_bone_global_rest(hips).origin) * Vector3(1, 0, 1)
	if OS.get_cmdline_user_args().has("--cycles"):
		print("%s : bassin recentré de %.0f cm de côté, %.0f cm en avant" % [clip, -gap.x * 100.0, -gap.z * 100.0])
	for key: int in cycle.track_get_key_count(track):
		cycle.track_set_key_value(track, key, (cycle.track_get_key_value(track, key) as Vector3) - above.basis.inverse() * gap)


## Bassin : une onde douce au lieu de paliers, et moins haute. Tronc : rotations lissées.
func _calm(cycle: Animation, part: float) -> void:
	var tracks := _tracks(cycle)
	var hips := _skeleton.find_bone("Hips")
	var above := _skeleton.get_bone_global_rest(_skeleton.get_bone_parent(hips)).basis
	var track := tracks[hips].x
	var places: Array[Vector3] = []
	var mean := Vector3.ZERO
	for k: int in SAMPLES:
		places.append(above * (cycle.track_get_key_value(track, k) as Vector3))
		mean += places[k] / SAMPLES
	# Deux ondes par axe suffisent : le reste, ce sont les secousses d'avant en arrière à chaque appui.
	var smooth: Array[Vector3] = []
	smooth.resize(SAMPLES)
	smooth.fill(mean)
	for order: int in [1, 2]:
		var a := Vector3.ZERO
		var b := Vector3.ZERO
		for k: int in SAMPLES:
			a += places[k] * cos(TAU * order * k / SAMPLES) * 2.0 / SAMPLES
			b += places[k] * sin(TAU * order * k / SAMPLES) * 2.0 / SAMPLES
		for k: int in SAMPLES:
			smooth[k] += (a * cos(TAU * order * k / SAMPLES) + b * sin(TAU * order * k / SAMPLES)) * Vector3(1, part, 1)
	for key: int in SAMPLES + 1:
		cycle.track_set_key_value(track, key, above.inverse() * smooth[key % SAMPLES])
	for title: String in TRUNK:
		var turns := tracks[_skeleton.find_bone(title)].y
		if turns < 0:
			continue
		var before: Array[Quaternion] = []
		for k: int in SAMPLES:
			before.append(cycle.track_get_key_value(turns, k))
		for key: int in SAMPLES + 1:
			var here := before[key % SAMPLES]
			var sum := Vector4.ZERO
			for near: int in range(-5, 6):
				var other := before[posmod(key + near, SAMPLES)]
				var share := (1.0 + cos(PI * near / 6.0)) * (1.0 if other.dot(here) >= 0.0 else -1.0)
				sum += Vector4(other.x, other.y, other.z, other.w) * share
			sum = sum.normalized()
			cycle.track_set_key_value(turns, key, Quaternion(sum.x, sum.y, sum.z, sum.w))


## Ramène les pieds vers l'avant ; la hanche prend sa part de la rotation, donc le genou suit.
func _straighten(cycle: Animation, starts: Array[float], ends: Array[float], open: float) -> void:
	var tracks := _tracks(cycle)
	for foot: int in 2:
		var side := 1.0 if foot == 0 else -1.0
		var thigh := _skeleton.find_bone(LEGS[foot] + "UpperLeg")
		var shin := _skeleton.find_bone(LEGS[foot] + "LowerLeg")
		var ankle := _skeleton.find_bone(LEGS[foot] + "Foot")
		var across := _skeleton.get_bone_global_rest(ankle).basis.inverse() * Vector3.RIGHT
		var worlds: Array[Dictionary] = []
		var angles := PackedFloat32Array()
		var mean := 0.0
		var count := 0
		for k: int in SAMPLES + 1:
			var world: Dictionary[int, Transform3D] = {-1: Transform3D.IDENTITY}
			for bone: int in _bones:
				world[bone] = world[_skeleton.get_bone_parent(bone)] * _pose(cycle, tracks[bone], bone, float(k) / SAMPLES)
			worlds.append(world)
			var ahead := (world[ankle].basis * across).cross(Vector3.UP)
			angles.append(atan2(ahead.x, ahead.z) + turnout[foot])
			if k < SAMPLES and posmod(k - roundi(starts[foot] * SAMPLES), SAMPLES) <= roundi((ends[foot] - starts[foot]) * SAMPLES):
				mean += angles[k]
				count += 1
		mean /= maxi(count, 1)
		for k: int in SAMPLES + 1:
			var world: Dictionary = worlds[k]
			var turn := side * open + (angles[k] - mean) * SWING_TURN - angles[k]
			var hip: Transform3D = world[thigh]
			var end: Transform3D = world[ankle]
			var line := (hip.origin - end.origin).normalized() # vers le haut : la cheville ne bouge pas
			var thigh_turn := Quaternion(line, turn * KNEE_SHARE)
			var above: Basis = world[_skeleton.get_bone_parent(thigh)].basis
			cycle.track_set_key_value(tracks[thigh].y, k, (above.inverse() * Basis(thigh_turn) * hip.basis).get_rotation_quaternion())
			cycle.track_set_key_value(tracks[ankle].y, k, ((Basis(thigh_turn) * (world[shin] as Transform3D).basis).inverse()
				* Basis(Vector3.UP, turn) * end.basis).get_rotation_quaternion())


## Foulée prélevée dans un clip plus long : sa fin rejoint en douceur ce qui précède son début.
func _cut_pose(source: Animation, track: Vector2i, bone: int, from: float, at: float, time: float, partial: bool) -> Transform3D:
	var pose := _pose(source, track, bone, fposmod(from + at, source.length))
	if partial and at > time * 0.7:
		var before := _pose(source, track, bone, fposmod(from + at - time, source.length))
		pose = pose.interpolate_with(before, smoothstep(0.7, 1.0, at / time))
	return pose


## Tourne le pied autour de sa propre cheville, toujours du même angle.
func _raise_toes(cycle: Animation, title: String, degrees: float) -> void:
	var bone := _skeleton.find_bone(title)
	var track := _tracks(cycle)[bone].y
	var rest := _skeleton.get_bone_global_rest(bone).basis.get_rotation_quaternion()
	var turn := rest.inverse() * Quaternion(Vector3.RIGHT, -deg_to_rad(degrees)) * rest
	for key: int in cycle.track_get_key_count(track):
		cycle.track_set_key_value(track, key, ((cycle.track_get_key_value(track, key) as Quaternion) * turn).normalized())


## À chaque instant, la hauteur du bassin que permet la jambe posée la plus courte, une fois la semelle au sol.
func _raise_hips(cycle: Animation, starts: Array[float], ends: Array[float], part: float) -> void:
	var tracks := _tracks(cycle)
	var lifts := PackedFloat32Array()
	for k: int in SAMPLES:
		var world: Dictionary[int, Transform3D] = {-1: Transform3D.IDENTITY}
		for bone: int in _bones:
			world[bone] = world[_skeleton.get_bone_parent(bone)] * _pose(cycle, tracks[bone], bone, float(k) / SAMPLES)
		var lift := MAX_LIFT
		for foot: int in 2:
			if posmod(k - roundi(starts[foot] * SAMPLES), SAMPLES) > roundi((ends[foot] - starts[foot]) * SAMPLES):
				continue
			var thigh := world[_skeleton.find_bone(LEGS[foot] + "UpperLeg")].origin
			var knee := world[_skeleton.find_bone(LEGS[foot] + "LowerLeg")].origin
			var ankle := world[_skeleton.find_bone(LEGS[foot] + "Foot")]
			var size := (thigh.distance_to(knee) + knee.distance_to(ankle.origin)) * part
			var low := minf((ankle * (soles[foot][0] as Vector3)).y, (ankle * (soles[foot][1] as Vector3)).y)
			var far := Vector2(ankle.origin.x - thigh.x, ankle.origin.z - thigh.z).length()
			lift = minf(lift, ankle.origin.y - low + sqrt(maxf(size * size - far * far, 0.0)) - thigh.y)
		lifts.append(lift)
	var hips := _skeleton.find_bone("Hips")
	var above := _skeleton.get_bone_global_rest(_skeleton.get_bone_parent(hips)).basis.inverse()
	var track := tracks[hips].x
	for key: int in cycle.track_get_key_count(track):
		var sum := 0.0
		var weight := 0.0
		for near: int in range(-9, 10): # lissé sur un tiers du cycle : le bassin ondule, il ne saute pas
			var share := 1.0 + cos(PI * near / 10.0)
			sum += lifts[posmod(key + near, SAMPLES)] * share
			weight += share
		cycle.track_set_key_value(track, key, (cycle.track_get_key_value(track, key) as Vector3) + above * (Vector3.UP * sum / weight))


func _add_diagonal(clip: StringName, ahead: StringName, aside: StringName) -> void:
	var one := library.get_animation(ahead)
	var two := library.get_animation(aside)
	var from := _tracks(one)
	var to := _tracks(two)
	var cycle := Animation.new()
	cycle.length = 1.0
	cycle.loop_mode = Animation.LOOP_LINEAR
	for bone: int in _skeleton.get_bone_count():
		for kind: int in 2:
			if from[bone][kind] < 0 and to[bone][kind] < 0:
				continue
			var track := cycle.add_track(Animation.TYPE_POSITION_3D if kind == 0 else Animation.TYPE_ROTATION_3D)
			cycle.track_set_path(track, NodePath("%s:%s" % [_path, _skeleton.get_bone_name(bone)]))
			for k: int in SAMPLES + 1:
				var phase := float(k) / SAMPLES
				var pose := _pose(one, from[bone], bone, phase).interpolate_with(_pose(two, to[bone], bone, phase), 0.5)
				if kind == 0:
					cycle.position_track_insert_key(track, phase, pose.origin)
				else:
					cycle.rotation_track_insert_key(track, phase, pose.basis.get_rotation_quaternion())
	var ends: Array[float] = [(_ends[ahead][0] + _ends[aside][0]) * 0.5, (_ends[ahead][1] + _ends[aside][1]) * 0.5]
	_add_contacts(cycle, clip, (way(ahead) + way(aside)).normalized(), [0.0, 0.5], ends)
	length[clip] = (length[ahead] + length[aside]) * 0.5
	library.add_animation(clip, cycle)


func _add_turned(clip: StringName, from: StringName, angle: float) -> void:
	var cycle: Animation = library.get_animation(from).duplicate(true)
	for path: String in ["left", "right", "left_shift", "right_shift", "twist"]:
		cycle.remove_track(cycle.find_track("Appuis:" + path, Animation.TYPE_VALUE))
	var hips := _skeleton.find_bone("Hips")
	var above := _skeleton.get_bone_global_rest(_skeleton.get_bone_parent(hips)).basis.get_rotation_quaternion()
	var turn := above.inverse() * Quaternion(Vector3.UP, angle) * above
	var track := _tracks(cycle)[hips]
	for key: int in cycle.track_get_key_count(track.y):
		cycle.track_set_key_value(track.y, key, turn * (cycle.track_get_key_value(track.y, key) as Quaternion))
	_add_contacts(cycle, clip, way(from).rotated(Vector3.UP, angle), [0.0, 0.5], _ends[from])
	length[clip] = length[from]
	library.add_animation(clip, cycle)


## Angle moyen du bassin pendant le cycle : le buste le compense quand les bras visent.
func _add_twist(cycle: Animation) -> void:
	var hips := _skeleton.find_bone("Hips")
	var above := _skeleton.get_bone_global_rest(_skeleton.get_bone_parent(hips)).basis
	var rest := _skeleton.get_bone_global_rest(hips).basis
	var tracks := _tracks(cycle)
	var ahead := Vector3.ZERO
	for k: int in SAMPLES:
		ahead += above * _pose(cycle, tracks[hips], hips, float(k) / SAMPLES).basis * rest.inverse() * Vector3.BACK
	var track := cycle.add_track(Animation.TYPE_VALUE)
	cycle.track_set_path(track, "Appuis:twist")
	cycle.track_insert_key(track, 0.0, atan2(ahead.x, ahead.z))


func _ankle_side(cycle: Animation, tracks: Dictionary[int, Vector2i], foot: int, at: float) -> float:
	var world: Dictionary[int, Transform3D] = {-1: Transform3D.IDENTITY}
	for bone: int in _bones:
		world[bone] = world[_skeleton.get_bone_parent(bone)] * _pose(cycle, tracks[bone], bone, at)
	return world[_skeleton.find_bone(LEGS[foot] + "Foot")].origin.x


func _add_contacts(cycle: Animation, clip: StringName, toward: Vector3, starts: Array[float], ends: Array[float]) -> void:
	var tracks := _tracks(cycle)
	var feet: Array[Array] = []
	for k: int in SAMPLES:
		feet.append(_feet(cycle, tracks, float(k) / SAMPLES))
	var paths: Array[PackedVector3Array] = [] # chemin du point d'appui pendant l'appui
	var sum := 0.0
	var weight := 0.0
	for foot: int in 2:
		var first := roundi(starts[foot] * SAMPLES)
		var size := roundi((ends[foot] - starts[foot]) * SAMPLES)
		var path := PackedVector3Array([Vector3.ZERO])
		for k: int in size:
			var a: PackedVector3Array = feet[(first + k) % SAMPLES][foot]
			var b: PackedVector3Array = feet[(first + k + 1) % SAMPLES][foot]
			var low := 0 if a[0].y + b[0].y < a[1].y + b[1].y else 1
			path.append(path[-1] + (b[low] - a[low]) * Vector3(1, 0, 1))
		paths.append(path)
		sum -= path[-1].dot(toward)
		weight += float(size) / SAMPLES
	stride[clip] = sum / weight
	_add_twist(cycle)
	var tall := 0.0
	for foot: int in 2:
		var path := paths[foot]
		var size := path.size() - 1
		var first := roundi(starts[foot] * SAMPLES)
		var fixes := PackedVector3Array()
		var middle := Vector3.ZERO
		for k: int in size + 1:
			fixes.append(-path[k] - toward * stride[clip] * k / SAMPLES)
			middle += fixes[-1] / (size + 1)
		var side: String = ["left", "right"][foot]
		var aside := 0.0 # écart de côté de la cheville pendant l'appui
		var ankles := PackedFloat32Array()
		if STRAIGHT.has(clip):
			for k: int in SAMPLES:
				ankles.append(_ankle_side(cycle, tracks, foot, float(k) / SAMPLES))
			for k: int in size + 1:
				aside += (ankles[(first + k) % SAMPLES] + fixes[k].x - middle.x) / (size + 1)
		var contact := cycle.add_track(Animation.TYPE_VALUE)
		cycle.track_set_path(contact, "Appuis:" + side)
		var shift := cycle.add_track(Animation.TYPE_VALUE)
		cycle.track_set_path(shift, "Appuis:%s_shift" % side)
		for k: int in SAMPLES + 1:
			var step := posmod(k - first, SAMPLES)
			cycle.track_insert_key(contact, float(k) / SAMPLES, 1.0 if step <= size else 0.0)
			var height := func(at: int) -> float:
				var points: PackedVector3Array = feet[at % SAMPLES][foot]
				return minf(points[0].y, points[1].y)
			var fix := fixes[mini(step, size)] - middle
			if step <= size: # posé, la semelle touche le sol, ni dessus ni dessous
				fix.y = -height.call(k)
			else: # en l'air, il rejoint le décalage du prochain appui
				var part := float(step - size) / (SAMPLES - size)
				fix.y = -height.call(first + size)
				var next := fixes[0] - middle
				next.y = -height.call(first)
				fix = fix.lerp(next, smoothstep(0.0, 1.0, part))
				if LANDING.has(clip):
					var ahead := func(at: int) -> float:
						var points: PackedVector3Array = feet[at % SAMPLES][foot]
						return (points[0].z + points[1].z) * 0.5
					var goal_z: float = ahead.call(first) + next.z + stride[clip] * (SAMPLES - step) / SAMPLES
					fix.z = lerpf(fix.z, goal_z - ahead.call(k), smoothstep(LANDING[clip].x, LANDING[clip].y, part))
				fix.y = maxf(fix.y, CLEAR * pow(sin(PI * part), 0.35) - height.call(k))
			tall = maxf(tall, absf(fix.y))
			if STRAIGHT.has(clip):
				var goal: float = STRAIGHT[clip][0] * (1.0 if foot == 0 else -1.0)
				fix.x += goal - aside if step <= size else goal + (ankles[k % SAMPLES] + fix.x - aside) * SWING_SIDE - ankles[k % SAMPLES] - fix.x
			cycle.track_insert_key(shift, float(k) / SAMPLES, fix)
	if Session.arg("cycles") != "":
		var worst: Array[float] = []
		for path: PackedVector3Array in paths:
			var far := 0.0
			for k: int in path.size():
				far = maxf(far, (path[k] + toward * stride[clip] * k / SAMPLES).length())
			worst.append(snappedf(far * 100.0, 0.1))
		print("  %-16s foulée %.2f m, appuis %.2f et %.2f du cycle, écart corrigé %s cm, en hauteur %.1f" % [clip, stride[clip], ends[0], ends[1] - 0.5, worst, tall * 100.0])
