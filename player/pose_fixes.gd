class_name PoseFixes
extends RefCounted
## Retouches des clips : quelques degrés ajoutés aux pistes de certains os, sur toutes les clés du clip.
## Fait une fois par corps, au chargement ; les fichiers .glb ne changent pas. Retirer une ligne rend le clip d'origine.

## Clip -> os -> degrés ajoutés, dans les axes du corps : (penché vers l'avant, tourné vers la gauche, incliné vers sa droite).
const CLIPS: Dictionary[StringName, Dictionary] = {
	# Reins cambrés, haut du dos un peu rond, torsion partagée entre les deux os du dos ; le cou et la tête reviennent vers la cible.
	&"ThrowReady": {"Spine": Vector3(-4, -5, 0), "Chest": Vector3(9, 2, 0), "Neck": Vector3(-6, -17, 0), "Head": Vector3(-5, -24, 0)},
}

## Mains accrochées à un rebord : doigts vers le haut, donc un quart de tour vu de dos (gauche horaire, droite antihoraire).
## Clip -> [début, fin] du retour à la pose d'origine, en s.
const GRIPS: Dictionary[StringName, Vector2] = {&"Hang": Vector2(INF, INF), &"ClimbUp": Vector2(0.14, 0.3)}
const GRIP_TURN: Dictionary[String, float] = {"LeftHand": 90.0, "RightHand": -90.0}
const GRIP_FPS: float = 30.0

## Passage du rebord : le bassin monte et le dos se redresse, les chevilles restent où elles sont.
const LEDGE_TIMES: Array[float] = [0.2, 0.34, 0.5, 0.68] ## s : début, plein effet, fin du plein effet, retour
const LEDGE_LIFT := Vector3(0, 0.2, -0.04) ## m
const LEDGE_BACK: Dictionary[String, float] = {"Spine": -14.0, "Chest": -8.0, "Neck": 8.0, "Head": 6.0} ## degrés, vers l'avant
const LEGS_FPS: float = 60.0

static var _done: Dictionary[String, bool] = {}


static func apply(model: Node3D) -> void:
	if _done.has(model.scene_file_path):
		return
	_done[model.scene_file_path] = true
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer")[0]
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D")[0]
	for clip: StringName in CLIPS:
		if player.has_animation(clip):
			for bone: String in CLIPS[clip]:
				_turn(player.get_animation(clip), String(model.get_path_to(skeleton)), skeleton, bone, CLIPS[clip][bone])
	if player.has_animation(&"ClimbUp"):
		_open_hips(player.get_animation(&"ClimbUp"), String(model.get_path_to(skeleton)), skeleton)
	for clip: StringName in GRIPS:
		if player.has_animation(clip):
			for bone: String in GRIP_TURN:
				_grip(player.get_animation(clip), String(model.get_path_to(skeleton)), skeleton, bone, GRIPS[clip])


## Tourne la main autour de l'axe avant du corps, où que soit le bras.
static func _grip(clip: Animation, base: String, skeleton: Skeleton3D, bone: String, back: Vector2) -> void:
	var id := skeleton.find_bone(bone)
	var path := NodePath("%s:%s" % [base, bone])
	var turns: Array[Quaternion] = []
	var count := ceili(clip.length * GRIP_FPS)
	for k: int in count + 1:
		var at := clip.length * k / count
		var share := 1.0 if back.x == INF else 1.0 - smoothstep(back.x, back.y, at)
		var above := Quaternion.IDENTITY
		var up := skeleton.get_bone_parent(id)
		while up >= 0:
			above = _local(clip, base, skeleton, up, at) * above
			up = skeleton.get_bone_parent(up)
		turns.append((above.inverse() * Quaternion(Vector3.BACK, deg_to_rad(GRIP_TURN[bone]) * share) * above * _local(clip, base, skeleton, id, at)).normalized())
	var old := clip.find_track(path, Animation.TYPE_ROTATION_3D)
	if old >= 0:
		clip.remove_track(old)
	var track := clip.add_track(Animation.TYPE_ROTATION_3D)
	clip.track_set_path(track, path)
	for k: int in count + 1:
		clip.rotation_track_insert_key(track, clip.length * k / count, turns[k])


static func _local(clip: Animation, base: String, skeleton: Skeleton3D, bone: int, at: float) -> Quaternion:
	var track := clip.find_track(NodePath("%s:%s" % [base, skeleton.get_bone_name(bone)]), Animation.TYPE_ROTATION_3D)
	return clip.rotation_track_interpolate(track, at) if track >= 0 else skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()


static func _turn(clip: Animation, base: String, skeleton: Skeleton3D, bone: String, degrees: Vector3) -> void:
	var id := skeleton.find_bone(bone)
	var path := NodePath("%s:%s" % [base, bone])
	var track := clip.find_track(path, Animation.TYPE_ROTATION_3D)
	if track < 0: # l'import retire les pistes immobiles
		track = clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, path)
		clip.rotation_track_insert_key(track, 0.0, skeleton.get_bone_rest(id).basis.get_rotation_quaternion())
	var above := skeleton.get_bone_global_rest(skeleton.get_bone_parent(id)).basis.get_rotation_quaternion()
	var turn := above.inverse() * Quaternion.from_euler(degrees * PI / 180.0) * above
	for key: int in clip.track_get_key_count(track):
		clip.track_set_key_value(track, key, (turn * (clip.track_get_key_value(track, key) as Quaternion)).normalized())


# --- Passage du rebord ---------------------------------------------------

static func _open_hips(clip: Animation, base: String, skeleton: Skeleton3D) -> void:
	_rebuild(clip, base, skeleton, func(at: float, world: Array[Transform3D]) -> void:
		var part := smoothstep(LEDGE_TIMES[0], LEDGE_TIMES[1], at) * (1.0 - smoothstep(LEDGE_TIMES[2], LEDGE_TIMES[3], at))
		_move_branch(skeleton, world, skeleton.find_bone("Hips"), Transform3D(Basis.IDENTITY, LEDGE_LIFT * part))
		for bone: String in LEDGE_BACK:
			var id := skeleton.find_bone(bone)
			var pivot := world[id].origin
			var turn := Basis(Vector3.RIGHT, deg_to_rad(LEDGE_BACK[bone]) * part)
			_move_branch(skeleton, world, id, Transform3D(turn, pivot - turn * pivot)),
		func(ankle: Vector3) -> Vector3: return ankle)


## Pose complète à un instant, dans le repère du squelette ; les parents viennent toujours avant leurs enfants.
static func _world(clip: Animation, base: String, skeleton: Skeleton3D, at: float) -> Array[Transform3D]:
	var world: Array[Transform3D] = []
	for bone: int in skeleton.get_bone_count():
		var track := clip.find_track(NodePath("%s:%s" % [base, skeleton.get_bone_name(bone)]), Animation.TYPE_POSITION_3D)
		var place := clip.position_track_interpolate(track, at) if track >= 0 else skeleton.get_bone_rest(bone).origin
		var pose := Transform3D(Basis(_local(clip, base, skeleton, bone, at)), place)
		var up := skeleton.get_bone_parent(bone)
		world.append(world[up] * pose if up >= 0 else pose)
	return world


static func _move_branch(skeleton: Skeleton3D, world: Array[Transform3D], root: int, by: Transform3D) -> void:
	for bone: int in world.size():
		var up := bone
		while up >= 0 and up != root:
			up = skeleton.get_bone_parent(up)
		if up == root:
			world[bone] = by * world[bone]


## Change le corps, puis replie les jambes pour que les chevilles arrivent où `place` le dit, pieds dans la même orientation.
static func _rebuild(clip: Animation, base: String, skeleton: Skeleton3D, change: Callable, place: Callable) -> void:
	var count := ceili(clip.length * LEGS_FPS)
	var poses: Array[Array] = []
	for k: int in count + 1:
		var at := clip.length * k / count
		var before: Array[Transform3D] = _world(clip, base, skeleton, at)
		var world: Array[Transform3D] = before.duplicate()
		change.call(at, world)
		for side: String in ["Left", "Right"]:
			var thigh := skeleton.find_bone(side + "UpperLeg")
			var shin := skeleton.find_bone(side + "LowerLeg")
			var foot := skeleton.find_bone(side + "Foot")
			var hip := world[thigh].origin
			var knee := world[shin].origin
			var ankle := world[foot].origin
			var upper := hip.distance_to(knee)
			var lower := knee.distance_to(ankle)
			var to: Vector3 = place.call(before[foot].origin) - hip
			var far := clampf(to.length(), absf(upper - lower) + 0.01, (upper + lower) * 0.995)
			var way := to.normalized()
			var line := (ankle - hip).normalized()
			var bend := (Quaternion(line, way) * (knee - hip).slide(line)).slide(way).normalized()
			var along := (upper * upper + far * far - lower * lower) / (2.0 * far)
			var new_knee := hip + way * along + bend * sqrt(maxf(upper * upper - along * along, 0.0))
			var end := hip + way * far
			world[thigh].basis = Basis(Quaternion((knee - hip).normalized(), (new_knee - hip).normalized())) * world[thigh].basis
			world[shin] = Transform3D(Basis(Quaternion((ankle - knee).normalized(), (end - new_knee).normalized())) * world[shin].basis, new_knee)
			world[foot] = Transform3D(before[foot].basis, end)
		var locals: Array[Transform3D] = []
		for bone: int in world.size():
			var up := skeleton.get_bone_parent(bone)
			locals.append(world[up].affine_inverse() * world[bone] if up >= 0 else world[bone])
		poses.append(locals)
	for bone: int in skeleton.get_bone_count():
		var path := NodePath("%s:%s" % [base, skeleton.get_bone_name(bone)])
		for kind: Animation.TrackType in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D]:
			var old := clip.find_track(path, kind)
			if old >= 0:
				clip.remove_track(old)
			elif kind == Animation.TYPE_POSITION_3D:
				continue
			var track := clip.add_track(kind)
			clip.track_set_path(track, path)
			for k: int in count + 1:
				var pose: Transform3D = poses[k][bone]
				if kind == Animation.TYPE_POSITION_3D:
					clip.position_track_insert_key(track, clip.length * k / count, pose.origin)
				else:
					clip.rotation_track_insert_key(track, clip.length * k / count, pose.basis.get_rotation_quaternion())
