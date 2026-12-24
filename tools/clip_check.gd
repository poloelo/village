extends "res://tools/feel_check.gd"
## Test automatique de fidélité : le trot affiché, comparé os par os au clip fait dans Cascadeur, tout droit.
## « pas » : après la mise en cycle et le mélange, avant BodyMotion ; « affiché » : tout compris (pieds, dos, regard, ressorts).
## godot --headless --fixed-fps 60 --path . -- --part=fidele --check=DOSSIER [--vitesse=3.5]

const SOURCE: String = "res://assets/perso/cascadeur_meshy.res"
const CLIP: StringName = &"JogForward"
const BONES: Array[String] = ["Hips", "Spine", "Chest", "Head", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
	"LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand"]
const STEPS: int = 96 ## poses du clip essayées
const MAX_LEG: float = 6.0 ## degrés d'écart moyen, cuisses et tibias

var _source: Array[Array] = [] ## [rotation de chaque os dans le squelette] par pose du clip
var _made: Array[Array] = []
var _shown: Array[Array] = []


func _run() -> void:
	_s.solo.start(Solo.Kind.SANDBOX, 1)
	while not _s.running:
		await get_tree().physics_frame
	await _wait(0.3)
	_m = _s.me.moves
	_s.players[2].place(Vector3(-15, 0.1, -15))
	if Session.arg("vitesse") != "":
		_s.settings.run_speed = float(Session.arg("vitesse"))
	var skeleton := _s.me.anim.motion._skeleton
	_read(skeleton)
	var before := PoseStep.make("MesureAvant", func(_delta: float) -> void: _made.append(_pose(skeleton)))
	skeleton.add_child(before)
	skeleton.move_child(before, skeleton.get_node("Fondu").get_index())
	skeleton.add_child(PoseStep.make("MesureApres", func(_delta: float) -> void: _shown.append(_pose(skeleton))))
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	await _wait(0.2)
	_hold([KEY_SHIFT, KEY_W])
	await _wait(1.0)
	_made.clear()
	_shown.clear()
	await _wait(1.5)
	var speed := _speed()
	_release()
	var made := _compare(_made)
	var shown := _compare(_shown)
	print("--- trot à %.1f m/s : écart avec le clip, en degrés (moyenne / pire)" % speed)
	for k: int in BONES.size():
		print("info   %-14s pas %4.1f / %4.1f   affiché %4.1f / %4.1f" % [BONES[k], made[k].x, made[k].y, shown[k].x, shown[k].y])
	var worst := 0.0
	for k: int in BONES.size():
		if BONES[k].contains("Leg"):
			worst = maxf(worst, shown[k].x)
	_expect("Jambes du trot : %.1f° d'écart moyen avec le clip au pire" % worst, worst < MAX_LEG)
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


func _pose(skeleton: Skeleton3D) -> Array:
	return BONES.map(func(bone: String) -> Quaternion: return skeleton.get_bone_global_pose(skeleton.find_bone(bone)).basis.get_rotation_quaternion())


## Rejoue le clip sur les os, sans rien d'autre.
func _read(skeleton: Skeleton3D) -> void:
	var clip := (load(SOURCE) as AnimationLibrary).get_animation(CLIP)
	var tracks := {}
	for k: int in clip.get_track_count():
		if clip.track_get_type(k) == Animation.TYPE_ROTATION_3D:
			tracks[String(clip.track_get_path(k).get_concatenated_subnames())] = k
	for step: int in STEPS:
		var at := clip.length * step / STEPS
		_source.append(BONES.map(func(bone: String) -> Quaternion:
			var turn := Quaternion.IDENTITY
			var id := skeleton.find_bone(bone)
			while id >= 0:
				var title := skeleton.get_bone_name(id)
				var own: Quaternion = clip.rotation_track_interpolate(tracks[title], at) if tracks.has(title) else skeleton.get_bone_rest(id).basis.get_rotation_quaternion()
				turn = own * turn
				id = skeleton.get_bone_parent(id)
			return turn.normalized()))


## Chaque image va avec la pose du clip dont les jambes sont les plus proches.
func _compare(poses: Array[Array]) -> Array[Vector2]:
	var result: Array[Vector2] = []
	result.resize(BONES.size())
	result.fill(Vector2.ZERO)
	for pose: Array in poses:
		var best := INF
		var match_at := 0
		for step: int in STEPS:
			var sum := 0.0
			for k: int in range(4, 10):
				sum += (pose[k] as Quaternion).angle_to(_source[step][k])
			if sum < best:
				best = sum
				match_at = step
		for k: int in BONES.size():
			var gap := rad_to_deg((pose[k] as Quaternion).angle_to(_source[match_at][k]))
			result[k] = Vector2(result[k].x + gap / poses.size(), maxf(result[k].y, gap))
	return result
