extends "res://tools/feel_check.gd"
## Test automatique de la marche (jambes tendues, pieds à plat) et du demi-tour en courant.
## godot --headless --fixed-fps 60 --path . -- --part=marche --check=DOSSIER [--corps=0]
## --photos : avec une fenêtre, sans --headless.

## La marche de Paul s'enfonce exprès sur la jambe d'appui, de 35 à 45° dans Cascadeur.
const BEHIND: float = 48.0 ## degrés, plus grande flexion admise du genou arrière quand le pied part
const MIDDLE: float = 47.0 ## degrés, genou d'appui sous le bassin
const FLAT: float = 6.0 ## degrés, inclinaison moyenne du pied posé à plat

var _rows: Array[Array] = []


func _run() -> void:
	var body := int(Session.arg("corps", "0"))
	_s.game.bodies[1] = body
	_s.solo.start(Solo.Kind.SANDBOX, 1)
	while not _s.running:
		await get_tree().physics_frame
	await _wait(0.3)
	_m = _s.me.moves
	print("--- corps %d" % body)
	_s.me.anim.motion._skeleton.add_child(PoseStep.make("Mesure", _probe))
	await _walk_straight(body)
	for keys: Array in [[KEY_W, KEY_S, "demi-tour"], [KEY_W, KEY_D, "quart de tour"]]:
		await _turn_back(keys[0], keys[1], keys[2], body)
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


func _walk_straight(body: int) -> void:
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	await _wait(0.2)
	_hold([KEY_W])
	await _wait(1.0)
	_rows.clear()
	for shot: int in 6:
		await _photo("marche_%d_%d" % [body, shot])
		await _wait(0.16)
	await _wait(1.6)
	_release()
	var knees: Array[float] = []
	var behind: Array[float] = []
	var reach := 0.0
	var flat: Array[float] = []
	for row: Array in _rows: # [posé, avance de la cheville / jambe, genou, inclinaison du pied]
		if not row[0]:
			continue
		reach = minf(reach, row[1])
		if absf(row[1]) < 0.1:
			knees.append(row[2])
			flat.append(row[3])
		elif row[1] < -0.3:
			behind.append(row[2])
	var mean := func(list: Array[float]) -> float: return list.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / maxi(list.size(), 1)
	_expect("Marche : genou d'appui %.0f°, genou arrière %.0f°, cheville jusqu'à %.0f %% de jambe derrière, pied posé à %.0f°" % [
		mean.call(knees), mean.call(behind), -reach * 100.0, mean.call(flat)],
		mean.call(knees) < MIDDLE and mean.call(behind) < BEHIND and not behind.is_empty() and absf(mean.call(flat)) < FLAT)
	await _wait(0.5)


## Temps pour repartir dans l'autre sens, et temps passé à regarder à l'opposé du déplacement.
func _turn_back(first: Key, second: Key, title: String, body: int) -> void:
	_put(Vector3(-8, 0.02, 43), Vector3.FORWARD)
	await _wait(0.3)
	_hold([KEY_SHIFT, first])
	await _wait(0.9)
	_key(first, false)
	_key(second, true)
	var toward := Vector3.BACK if second == KEY_S else Vector3.RIGHT
	var wrong := 0
	var frames := 0
	while _s.me.velocity.dot(toward) < _s.settings.run_speed * 0.9 and frames < 120:
		await get_tree().physics_frame
		frames += 1
		var flat := _s.me.velocity * Vector3(1, 0, 1)
		wrong += int(flat.length() > 0.8 and absf(_s.me.facing().signed_angle_to(flat, Vector3.UP)) > 1.75)
		if frames % 6 == 1 and frames < 48:
			await _photo("%s_%d_%d" % [title.replace(" ", "_").replace("-", "_"), body, frames / 6])
	_release()
	_expect("%s en courant : reparti en %.2f s, dont %.2f s à regarder à l'opposé du déplacement" % [title.capitalize(), frames / 60.0, wrong / 60.0],
		frames / 60.0 < 0.75 and wrong / 60.0 < 0.1)
	await _wait(0.6)


func _probe(_delta: float) -> void:
	var motion := _s.me.anim.motion
	var skeleton := motion._skeleton
	for k: int in 2:
		var thigh := skeleton.get_bone_global_pose(motion._legs[k][0]).origin
		var shin := skeleton.get_bone_global_pose(motion._legs[k][1]).origin
		var foot := skeleton.get_bone_global_pose(motion._legs[k][2])
		var size := thigh.distance_to(shin) + shin.distance_to(foot.origin)
		var sole := (foot.basis * ((motion._soles[k][1] as Vector3) - (motion._soles[k][0] as Vector3))).normalized()
		_rows.append([[motion.left, motion.right][k] > 0.5, (foot.origin.z - thigh.z) / size,
			rad_to_deg((shin - thigh).angle_to(foot.origin - shin)), rad_to_deg(asin(clampf(sole.y, -1.0, 1.0)))])
