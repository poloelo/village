extends SceneTree
## Convertit un GLB animé sur le squelette Mixamo vers les 20 os des corps du jeu.
## Écrit une bibliothèque par corps : assets/perso/mixamo_*.res, lue par PlayerAnim.
## godot --headless --path . --script tools/import_mixamo.gd -- --source=CHEMIN/perso_mixamo.glb
## --clip=NOM:CHEMIN.fbx (autant de fois que voulu) ajoute un clip ou remplace celui du GLB.
## --garder : ne touche pas aux clips déjà convertis, ajoute seulement ceux de --clip.
## NOM-loop : il boucle ; NOM@60 : 60 images par seconde au lieu de 30.

const BODIES: Array[String] = ["perso_meshy", "perso"]
const FPS: float = 30.0
const SKIP: Array[String] = ["TPose"]
## Déplacement retiré : ces clips doivent rester sur place.
const IN_PLACE: Array[String] = ["JogForward", "RunForward", "WheelbarrowWalk", "CrouchedWalk"]
## Haut du corps seulement : les jambes et le bassin restent à la marche. [début, fin] gardés, en s, puis part gardée
## de la rotation du bassin, reportée sur le dos.
const UPPER: Dictionary[String, Array] = {"ThrowHeavy": [0.55, 2.1, 1.0], "ThrowLight": [1.55, 3.0, 0.1]}
const LOWER: Array[String] = ["Hips", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]
const MAP: Dictionary[String, String] = {"Hips": "Hips", "Spine": "Spine", "Chest": "Spine2", "Neck": "Neck", "Head": "Head",
	"LeftShoulder": "LeftShoulder", "LeftUpperArm": "LeftArm", "LeftLowerArm": "LeftForeArm", "LeftHand": "LeftHand",
	"RightShoulder": "RightShoulder", "RightUpperArm": "RightArm", "RightLowerArm": "RightForeArm", "RightHand": "RightHand",
	"LeftUpperLeg": "LeftUpLeg", "LeftLowerLeg": "LeftLeg", "LeftFoot": "LeftFoot",
	"RightUpperLeg": "RightUpLeg", "RightLowerLeg": "RightLeg", "RightFoot": "RightFoot"}

var _src: Skeleton3D
var _src_player: AnimationPlayer
var _src_bind: Dictionary[String, Transform3D] = {}
## Pose en T du GLB principal, pour la hauteur du bassin des FBX.
var _main_bind: Dictionary[String, Transform3D] = {}
## Clips à convertir, par nom : [squelette, lecteur, pose en T, nom dans le fichier, boucle, images par seconde].
var _clips: Dictionary[String, Array] = {}


func _process(_delta: float) -> bool:
	var extra: Array[String] = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--source="):
			if not _open(arg.trim_prefix("--source=")):
				return true
			_main_bind = _src_bind
			for clip: StringName in _src_player.get_animation_list():
				var title := String(clip).trim_suffix("-loop")
				if not SKIP.has(title) and not OS.get_cmdline_user_args().has("--garder"):
					_keep(title, clip, String(clip).ends_with("-loop"), FPS)
		elif arg.begins_with("--clip="):
			extra.append(arg.trim_prefix("--clip="))
	if _main_bind.is_empty():
		printerr("Il manque --source=CHEMIN/perso_mixamo.glb")
		quit(1)
		return true
	for text: String in extra:
		var title := text.get_slice(":", 0)
		var fps := FPS
		if title.contains("@"):
			fps = float(title.get_slice("@", 1))
			title = title.get_slice("@", 0)
		if not _open(text.substr(text.find(":") + 1), fps):
			return true
		var longest: StringName = &""
		for clip: StringName in _src_player.get_animation_list():
			if longest == &"" or _src_player.get_animation(clip).length > _src_player.get_animation(longest).length:
				longest = clip
		_keep(title.trim_suffix("-loop"), longest, title.ends_with("-loop"), fps)
	for body: String in BODIES:
		_convert(body)
	quit()
	return true


## Ouvre un GLB ou un FBX et en fait la source courante.
func _open(source: String, fps: float = FPS) -> bool:
	var fbx := source.get_extension().to_lower() == "fbx"
	var state: GLTFState = FBXState.new() if fbx else GLTFState.new()
	var document: GLTFDocument = FBXDocument.new() if fbx else GLTFDocument.new()
	var error := document.append_from_file(source, state)
	if error != OK:
		printerr("Lecture impossible : %s (%s)" % [source, error_string(error)])
		quit(1)
		return false
	var model := document.generate_scene(state, fps)
	root.add_child(model)
	_src = model.find_children("*", "Skeleton3D", true, false)[0]
	_src_player = model.find_children("*", "AnimationPlayer", true, false)[0]
	_src_bind = _rest_binds() if fbx else _binds(model, _src)
	return true


func _keep(title: String, clip: StringName, loop: bool, fps: float) -> void:
	_clips[title] = [_src, _src_player, _src_bind, clip, loop, fps]


## FBX : la pose de repos est la pose en T, mais sans la hauteur du bassin (prise dans le GLB principal).
## Leur peau est absente ou dans une autre unité.
func _rest_binds() -> Dictionary[String, Transform3D]:
	var found: Dictionary[String, Transform3D] = {}
	for title: String in MAP.values():
		var rest := _src.get_bone_global_rest(_source_bone(title))
		found[title] = Transform3D(rest.basis.orthonormalized(), rest.origin)
	var size := (found["LeftUpLeg"].origin.y - found["LeftFoot"].origin.y) / (_main_bind["LeftUpLeg"].origin.y - _main_bind["LeftFoot"].origin.y)
	var up := _main_bind["Hips"].origin * size - found["Hips"].origin
	for title: String in found:
		found[title].origin += up
	return found


## Pose en T de chaque os, lue dans la peau : la pose de repos du fichier peut être autre chose.
func _binds(model: Node, skeleton: Skeleton3D) -> Dictionary[String, Transform3D]:
	var found: Dictionary[String, Transform3D] = {}
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mesh.skin == null:
			continue
		for k: int in mesh.skin.get_bind_count():
			var title := String(mesh.skin.get_bind_name(k))
			if title == "":
				title = skeleton.get_bone_name(mesh.skin.get_bind_bone(k))
			found[title.replace("mixamorig:", "").replace("mixamorig_", "")] = mesh.skin.get_bind_pose(k).affine_inverse()
	return found


func _source_bone(title: String) -> int:
	for prefix: String in ["mixamorig:", "mixamorig_", ""]:
		if _src.find_bone(prefix + title) >= 0:
			return _src.find_bone(prefix + title)
	return -1


func _convert(body: String) -> void:
	var model: Node3D = (load("res://assets/perso/%s.glb" % body) as PackedScene).instantiate()
	root.add_child(model)
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var bind := _binds(model, skeleton)
	var path := "res://assets/perso/%s.res" % body.replace("perso", "mixamo")
	var library: AnimationLibrary = load(path) if OS.get_cmdline_user_args().has("--garder") else AnimationLibrary.new()
	for title: String in _clips:
		var clip: Array = _clips[title]
		_src = clip[0]
		_src_player = clip[1]
		_src_bind = clip[2]
		if library.has_animation(title):
			library.remove_animation(title)
		library.add_animation(title, _retarget(clip[3], title, clip[4], clip[5], model, skeleton, bind))
	print("%s : %d clips, %s" % [path, library.get_animation_list().size(), error_string(ResourceSaver.save(library, path, ResourceSaver.FLAG_COMPRESS))])
	model.free()


func _retarget(clip: StringName, title: String, loop: bool, fps: float, model: Node3D, skeleton: Skeleton3D, bind: Dictionary[String, Transform3D]) -> Animation:
	var source := _src_player.get_animation(clip)
	var made := Animation.new()
	made.length = source.length
	made.loop_mode = Animation.LOOP_LINEAR if loop or source.loop_mode != Animation.LOOP_NONE else Animation.LOOP_NONE
	var base := String(model.get_path_to(skeleton))
	var tracks: Dictionary[String, int] = {}
	for bone: String in MAP:
		tracks[bone] = made.add_track(Animation.TYPE_ROTATION_3D)
		made.track_set_path(tracks[bone], "%s:%s" % [base, bone])
	var moving := made.add_track(Animation.TYPE_POSITION_3D)
	made.track_set_path(moving, "%s:Hips" % base)
	var size := (bind["LeftUpperLeg"].origin.y - bind["LeftFoot"].origin.y) / (_src_bind["LeftUpLeg"].origin.y - _src_bind["LeftFoot"].origin.y)
	var count := maxi(roundi(source.length * fps), 1)
	var first := _pose_at(clip, 0.0)
	var last := _pose_at(clip, source.length)
	var drift := (last["Hips"].origin - first["Hips"].origin) * Vector3(1, 0, 1)
	var gap := 0.0
	for bone: String in MAP:
		gap = maxf(gap, rad_to_deg(first[MAP[bone]].basis.get_rotation_quaternion().angle_to(last[MAP[bone]].basis.get_rotation_quaternion())))
	if skeleton.get_bone_count() > 0 and size > 0.0 and model.scene_file_path.contains("meshy"):
		print("  %-16s %.2f s, boucle %s, déplacement %.2f m, écart début-fin %.1f°" % [title, source.length, made.loop_mode != Animation.LOOP_NONE, drift.length(), gap])
	for k: int in count + 1:
		var at := minf(k / fps, source.length)
		var from := _pose_at(clip, at)
		var shift := drift * (at / source.length) if IN_PLACE.has(title) else Vector3.ZERO
		var pose := _pose_body(from, bind, skeleton, size, shift)
		for bone: String in MAP:
			var above := skeleton.get_bone_name(skeleton.get_bone_parent(skeleton.find_bone(bone)))
			var parent: Transform3D = pose.get(above, bind[above])
			var local := (parent.basis.inverse() * pose[bone].basis).get_rotation_quaternion().normalized()
			made.rotation_track_insert_key(tracks[bone], at, local)
			if bone == "Hips":
				made.position_track_insert_key(moving, at, parent.affine_inverse() * pose[bone].origin)
	if UPPER.has(title):
		return _upper_only(made, base, skeleton, bind, fps, UPPER[title][0], UPPER[title][1], UPPER[title][2])
	return made


## Le dos garde l'orientation qu'il avait dans le clip, mais posé sur un bassin droit.
func _upper_only(full: Animation, base: String, skeleton: Skeleton3D, bind: Dictionary[String, Transform3D], fps: float,
		from: float, to: float, share: float) -> Animation:
	var made := Animation.new()
	made.length = to - from
	var hips_track := full.find_track("%s:Hips" % base, Animation.TYPE_ROTATION_3D)
	var above := bind[skeleton.get_bone_name(skeleton.get_bone_parent(skeleton.find_bone("Hips")))].basis.get_rotation_quaternion()
	var rest := bind["Hips"].basis.get_rotation_quaternion()
	for bone: String in MAP:
		if LOWER.has(bone):
			continue
		var source := full.find_track("%s:%s" % [base, bone], Animation.TYPE_ROTATION_3D)
		var track := made.add_track(Animation.TYPE_ROTATION_3D)
		made.track_set_path(track, "%s:%s" % [base, bone])
		for k: int in roundi((to - from) * fps) + 1:
			var turn := full.rotation_track_interpolate(source, from + k / fps)
			if bone == "Spine":
				var hips := above * full.rotation_track_interpolate(hips_track, from + k / fps)
				var ahead := hips * rest.inverse() * Vector3.BACK
				var yaw := Quaternion(Vector3.UP, -atan2(ahead.x, ahead.z) * (1.0 - share))
				turn = (rest.inverse() * yaw * hips * turn).normalized()
			made.rotation_track_insert_key(track, k / fps, turn)
	return made


## Tous les os de la source, dans l'espace du squelette.
func _pose_at(clip: StringName, at: float) -> Dictionary[String, Transform3D]:
	_src_player.play(clip)
	_src_player.seek(at, true)
	var pose: Dictionary[String, Transform3D] = {}
	for title: String in MAP.values():
		var found := _src.get_bone_global_pose(_source_bone(title))
		pose[title] = Transform3D(found.basis.orthonormalized(), found.origin)
	return pose


## Les deux squelettes partent de la même pose en T : on reporte la rotation faite depuis cette pose.
func _pose_body(from: Dictionary[String, Transform3D], bind: Dictionary[String, Transform3D], skeleton: Skeleton3D,
		size: float, shift: Vector3) -> Dictionary[String, Transform3D]:
	var pose: Dictionary[String, Transform3D] = {}
	for bone: String in MAP:
		var turn := from[MAP[bone]].basis * _src_bind[MAP[bone]].basis.orthonormalized().inverse()
		var basis := turn * bind[bone].basis.orthonormalized()
		var at: Vector3
		if bone == "Hips":
			at = bind[bone].origin + (from["Hips"].origin - shift - _src_bind["Hips"].origin) * size
		else:
			var above := skeleton.get_bone_name(skeleton.get_bone_parent(skeleton.find_bone(bone)))
			at = pose[above] * (bind[above].orthonormalized().affine_inverse() * bind[bone].origin)
		pose[bone] = Transform3D(basis, at)
	for side: String in ["Left", "Right"]:
		var ankle := bind[side + "Foot"].origin + (from[side + "Foot"].origin - shift - _src_bind[side + "Foot"].origin) * size
		_bend_leg(pose, side, ankle)
	return pose


## Pose la cheville à la hauteur voulue, sans changer le côté où plie le genou.
func _bend_leg(pose: Dictionary[String, Transform3D], side: String, ankle: Vector3) -> void:
	var thigh := pose[side + "UpperLeg"]
	var shin := pose[side + "LowerLeg"]
	var foot := pose[side + "Foot"]
	var upper := shin.origin.distance_to(thigh.origin)
	var lower := foot.origin.distance_to(shin.origin)
	var way := (ankle - thigh.origin).normalized()
	var far := clampf(ankle.distance_to(thigh.origin), absf(upper - lower) + 0.01, (upper + lower) * 0.998)
	var line := (foot.origin - thigh.origin).normalized()
	var bend := (shin.origin - thigh.origin).slide(line) + (thigh.basis.z * signf(thigh.basis.z.dot(foot.basis.y))).slide(line) * 0.01
	bend = (Quaternion(line, way) * bend).slide(way).normalized()
	var along := (upper * upper + far * far - lower * lower) / (2.0 * far)
	var knee := thigh.origin + way * along + bend * sqrt(maxf(upper * upper - along * along, 0.0))
	var end := thigh.origin + way * far
	thigh.basis = Basis(Quaternion((shin.origin - thigh.origin).normalized(), (knee - thigh.origin).normalized())) * thigh.basis
	shin.basis = Basis(Quaternion((foot.origin - shin.origin).normalized(), (end - knee).normalized())) * shin.basis
	shin.origin = knee
	foot.origin = end
	pose[side + "UpperLeg"] = thigh
	pose[side + "LowerLeg"] = shin
	pose[side + "Foot"] = foot
