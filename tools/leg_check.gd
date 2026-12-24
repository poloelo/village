extends "res://tools/feel_check.gd"
## Test automatique des jambes : ce que BodyMotion change à l'animation (genoux, chevilles, bassin), tout droit à chaque allure
## et en tournant sur place. godot --headless --fixed-fps 60 --path . -- --part=jambes --check=DOSSIER

var _rows: Array[PackedFloat32Array] = []
var _raw: Array[Vector3] = [] ## cheville animée depuis la hanche
var _bent := PackedFloat32Array([0.0, 0.0])
var _hips_y: float = 0.0


func _run() -> void:
	_s.solo.start(Solo.Kind.SANDBOX, 1)
	while not _s.running:
		await get_tree().physics_frame
	await _wait(0.3)
	_m = _s.me.moves
	_s.players[2].place(Vector3(-15, 0.1, -15))
	var skeleton := _s.me.anim.motion._skeleton
	var before := PoseStep.make("MesureAvant", _before_feet)
	skeleton.add_child(before)
	skeleton.move_child(before, skeleton.get_node("Pieds").get_index())
	skeleton.add_child(PoseStep.make("MesureApres", _after_feet))
	await _straight("Marche", [KEY_W])
	await _straight("Trot", [KEY_SHIFT, KEY_W])
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


func _knee(k: int) -> float:
	var motion := _s.me.anim.motion
	var points: Array[Vector3] = []
	for bone: int in motion._legs[k]:
		points.append(motion._skeleton.get_bone_global_pose(bone).origin)
	return rad_to_deg((points[1] - points[0]).angle_to(points[2] - points[1]))


func _from_hip(k: int) -> Vector3:
	var motion := _s.me.anim.motion
	return motion._skeleton.get_bone_global_pose(motion._legs[k][2]).origin - motion._skeleton.get_bone_global_pose(motion._legs[k][0]).origin


func _before_feet(_delta: float) -> void:
	var motion := _s.me.anim.motion
	_raw = [_from_hip(0), _from_hip(1)]
	_bent = PackedFloat32Array([_knee(0), _knee(1)])
	_hips_y = motion._skeleton.get_bone_global_pose(motion._hips).origin.y


## [posé, genou animé, genou affiché, écart de la cheville x, y, z en cm, bassin descendu, décalage du cycle y, z, glisse retenue, écart de hanche]
func _after_feet(_delta: float) -> void:
	var motion := _s.me.anim.motion
	if _raw.is_empty():
		return
	for k: int in 2:
		var gap := (_from_hip(k) - _raw[k]) * 100.0
		var shift: Vector3 = [motion.left_shift, motion.right_shift][k] * 100.0
		_rows.append(PackedFloat32Array([[motion.left, motion.right][k], _bent[k], _knee(k), gap.x, gap.y, gap.z,
			(_hips_y - motion._skeleton.get_bone_global_pose(motion._hips).origin.y) * 100.0, shift.y, shift.z, motion._slip[k].length() * 100.0]))


func _straight(title: String, keys: Array[Key]) -> void:
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	await _wait(0.2)
	_hold(keys)
	await _wait(1.0)
	_rows.clear()
	var from := _s.me.global_position
	await _wait(1.5)
	var speed := from.distance_to(_s.me.global_position) / 1.5
	var cycles := _s.me.anim.cycles
	var clip: StringName = &"Walk" if title == "Marche" else &"JogForward"
	print("info   %s : clip fait pour %.2f m/s, joué %.2f fois plus vite" % [title, cycles.speed(clip), speed / cycles.speed(clip)])
	_release()
	for down: bool in [true, false]:
		var mean := PackedFloat32Array()
		mean.resize(10)
		var worst := 0.0
		var straight := [INF, INF]
		var count := 0
		for row: PackedFloat32Array in _rows:
			if (row[0] > 0.5) != down:
				continue
			count += 1
			for k: int in 10:
				mean[k] += absf(row[k])
			worst = maxf(worst, absf(row[2] - row[1]))
			straight = [minf(straight[0], row[1]), minf(straight[1], row[2])]
		for k: int in 10:
			mean[k] /= maxi(count, 1)
		print("info   %s %.1f m/s, pied %s : genou animé %.0f° (mini %.0f), affiché %.0f° (mini %.0f), au pire %.0f° d'écart ; cheville déplacée de %.1f %.1f %.1f cm ; bassin -%.1f ; décalage du cycle haut %.1f, avant %.1f ; retenu %.1f" % [title, speed,
			"posé" if down else "en l'air", mean[1], straight[0], mean[2], straight[1], worst, mean[3], mean[4], mean[5], mean[6], mean[7], mean[8], mean[9]])
		_expect("%s, pied %s : genou à %.0f° de l'animation en moyenne, %.0f° au pire" % [title, "posé" if down else "en l'air", absf(mean[2] - mean[1]), worst],
			count > 20 and absf(mean[2] - mean[1]) < 5.0 and worst < 20.0)
	await _wait(0.4)
