class_name PoseFixes
extends RefCounted
## Retouches des clips : quelques degrés ajoutés aux pistes de certains os, sur toutes les clés du clip.
## Fait une fois par corps, au chargement ; les fichiers .glb ne changent pas. Retirer une ligne rend le clip d'origine.

## Clip -> os -> degrés ajoutés, dans les axes du corps : (penché vers l'avant, tourné vers la gauche, incliné vers sa droite).
const CLIPS: Dictionary[StringName, Dictionary] = {
	# Reins cambrés, haut du dos un peu rond, torsion partagée entre les deux os du dos ; le cou et la tête reviennent vers la cible.
	&"ThrowReady": {"Spine": Vector3(-4, -5, 0), "Chest": Vector3(9, 2, 0), "Neck": Vector3(-6, -17, 0), "Head": Vector3(-5, -24, 0)},
}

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
