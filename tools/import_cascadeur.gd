extends SceneTree
## Convertit une animation faite dans Cascadeur sur le rig de perso_meshy (mêmes os, même taille).
## Écrit assets/perso/cascadeur_meshy.res ; PlayerAnim y prend les clips à la place de ceux du .glb.
## godot --headless --path . --script tools/import_cascadeur.gd -- --repos=CHEMIN/perso_cascadeur.fbx
## --clip=Idle:CHEMIN/Idle.fbx --debut=180
## --repos : le perso en pose de repos, celui qui a servi à faire le rig. --debut : image qui devient la première de la boucle.
## --images=28 --debut=28 : garde la foulée du milieu d'un export de trois foulées de suite (la boucle y est exacte).
## Le clip note aussi quand chaque pied fait un pas (`Appuis:left_step`), pour que BodyMotion ne le retienne pas au sol.

const BODY: String = "res://assets/perso/perso_meshy.glb"
const OUT: String = "res://assets/perso/cascadeur_meshy.res"
const FPS: float = 30.0
const MOVES: float = 0.0008 ## m par image : au-delà, la cheville est en train de faire un pas
const SIDES: Array[String] = ["Left", "Right"]

var _bones: Array[String] = []


func _process(_delta: float) -> bool:
	var rest := ""
	var clip := ""
	var start := 0
	var kept := 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--repos="):
			rest = arg.trim_prefix("--repos=")
		elif arg.begins_with("--clip="):
			clip = arg.trim_prefix("--clip=")
		elif arg.begins_with("--debut="):
			start = int(arg.trim_prefix("--debut="))
		elif arg.begins_with("--images="):
			kept = int(arg.trim_prefix("--images="))
	quit(0 if rest != "" and clip != "" and _convert(rest, clip.get_slice(":", 0), clip.substr(clip.find(":") + 1), start, kept) else 1)
	return true


func _open(path: String) -> Node3D:
	var state := FBXState.new()
	var document := FBXDocument.new()
	var error := document.append_from_file(path, state)
	if error != OK:
		printerr("Lecture impossible : %s (%s)" % [path, error_string(error)])
		return null
	var model: Node3D = document.generate_scene(state, FPS)
	root.add_child(model)
	return model


func _skeleton(model: Node) -> Skeleton3D:
	return model.find_children("*", "Skeleton3D", true, false)[0]


func _convert(rest_path: String, title: String, path: String, start: int, kept: int) -> bool:
	var rest_model := _open(rest_path)
	var source_model := _open(path)
	if rest_model == null or source_model == null:
		return false
	var body: Node3D = (load(BODY) as PackedScene).instantiate()
	root.add_child(body)
	var target := _skeleton(body)
	var bind := _skeleton(rest_model)
	var source := _skeleton(source_model)
	var player: AnimationPlayer = source_model.find_children("*", "AnimationPlayer", true, false)[0]
	var from: StringName = &""
	for name_found: StringName in player.get_animation_list():
		if from == &"" or player.get_animation(name_found).length > player.get_animation(from).length:
			from = name_found
	for bone: int in target.get_bone_count(): # parents d'abord
		var bone_name := target.get_bone_name(bone)
		if bone_name != "Root" and bone_name != "Jaw" and source.find_bone(bone_name) >= 0:
			_bones.append(bone_name)
	var total := roundi(player.get_animation(from).length * FPS)
	var count := kept if kept > 0 else total
	var made := Animation.new()
	made.length = count / FPS
	made.loop_mode = Animation.LOOP_LINEAR
	var base := String(body.get_path_to(target))
	for bone_name: String in _bones:
		made.track_set_path(made.add_track(Animation.TYPE_ROTATION_3D), "%s:%s" % [base, bone_name])
	var moving := made.add_track(Animation.TYPE_POSITION_3D)
	made.track_set_path(moving, "%s:Hips" % base)
	var to_target := target.get_bone_global_rest(target.find_bone("Hips")).origin.y / _world(rest_model, bind, "Hips", true).origin.y
	print("%d os, %d images, échelle %.4f" % [_bones.size(), count, to_target])
	var ankles: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	player.play(from)
	for k: int in count + 1:
		player.seek(((k % count + start) % total) / FPS, true)
		var pose: Dictionary[String, Transform3D] = {}
		for track: int in _bones.size():
			var bone_name := _bones[track]
			var id := target.find_bone(bone_name)
			var above_id := target.get_bone_parent(id)
			var above: Transform3D = pose.get(target.get_bone_name(above_id), target.get_bone_global_rest(above_id))
			var turn := _world(source_model, source, bone_name).basis * _world(rest_model, bind, bone_name, true).basis.inverse()
			var at := above * target.get_bone_rest(id).origin
			if bone_name == "Hips":
				at = _world(source_model, source, bone_name).origin * to_target
				made.position_track_insert_key(moving, k / FPS, above.affine_inverse() * at)
			pose[bone_name] = Transform3D(turn * target.get_bone_global_rest(id).basis.orthonormalized(), at)
			made.rotation_track_insert_key(track, k / FPS, (above.basis.orthonormalized().inverse() * pose[bone_name].basis).get_rotation_quaternion().normalized())
		for foot: int in 2:
			ankles[foot].append(pose[SIDES[foot] + "Foot"].origin)
	for foot: int in 2:
		_add_steps(made, ankles[foot], "Appuis:%s_step" % SIDES[foot].to_lower())
	var library: AnimationLibrary = load(OUT) if ResourceLoader.exists(OUT) else AnimationLibrary.new()
	if library.has_animation(title):
		library.remove_animation(title)
	library.add_animation(title, made)
	print("%s : %s" % [OUT, error_string(ResourceSaver.save(library, OUT, ResourceSaver.FLAG_COMPRESS))])
	return true


## Os dans l'espace du modèle, sans l'échelle du fichier.
func _world(model: Node3D, skeleton: Skeleton3D, bone_name: String, at_rest: bool = false) -> Transform3D:
	var id := skeleton.find_bone(bone_name)
	var found := model.global_transform.affine_inverse() * skeleton.global_transform * (skeleton.get_bone_global_rest(id) if at_rest else skeleton.get_bone_global_pose(id))
	return Transform3D(found.basis.orthonormalized(), found.origin)


## 1 pendant que le clip déplace lui-même le pied, 0 quand il est posé.
func _add_steps(clip: Animation, ankle: PackedVector3Array, path: String) -> void:
	var track := clip.add_track(Animation.TYPE_VALUE)
	clip.track_set_path(track, path)
	clip.value_track_set_update_mode(track, Animation.UPDATE_CONTINUOUS)
	var was := false
	var text := ""
	for k: int in ankle.size():
		var on := false
		for near: int in range(maxi(k - 1, 0), mini(k + 1, ankle.size() - 1)):
			on = on or ankle[near].distance_to(ankle[near + 1]) > MOVES
		clip.track_insert_key(track, k / FPS, 1.0 if on else 0.0)
		if on != was:
			text += " %d" % k
		was = on
	print("  %s : pas aux images%s" % [path, text])
