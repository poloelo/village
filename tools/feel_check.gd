extends "res://tools/move_check.gd"
## Test automatique des pieds et des ressorts, sur les trois corps, dans le bac à sable.
## godot --headless --fixed-fps 60 --path . -- --part=ressenti --check=DOSSIER [--scenes=pas,ressorts,hasard] [--corps=0]
## [--graine=1] [--minutes=15] : durée des touches au hasard ; [--photos] avec une fenêtre, sans --headless.

const STEP_LIMIT: float = 0.02 ## m
const NAMES: Array[String] = ["meshy", "jeune", "rond"]

var _slides: Array[float] = [] ## glisse de chaque pas terminé
var _last: Array[PackedVector3Array] = [[], []]
var _down: Array[bool] = [false, false]
var _path: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _low: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _high: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _record: Array[Array] = [[], []] ## [talon, pointe] à chaque image, pour la mesure sans signal d'appui
var _strain: float = 0.0 ## plus grand décalage imposé à un pied par rapport à l'animation, en m
var _head: float = 0.0 ## degrés ajoutés à la tête par les ressorts, maintenant
var _hand: float = 0.0
var _pierce: float = 0.0 ## m de plus dans le torse que l'animation seule, au pire
var _body: int = 0


func _run() -> void:
	var scenes := Session.arg("scenes", "pas,ressorts,hasard")
	_body = int(Session.arg("corps", "0"))
	_s.game.bodies[1] = _body
	_s.solo.start(Solo.Kind.SANDBOX, 1)
	while not _s.running:
		await get_tree().physics_frame
	await _wait(0.3)
	_m = _s.me.moves
	print("--- corps %s" % NAMES[_body])
	_expect("Corps demandé", _s.me.body == _body and _s.players[2].body == Player.WOLF_BODY)
	_s.me.anim.motion._skeleton.add_child(PoseStep.make("Mesure", _probe))
	if scenes.contains("pas"):
		await _steps()
	if scenes.contains("ressorts"):
		await _springs()
	if scenes.contains("hasard"):
		await _long_random()
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


## Appelé en dernier sur le squelette : on mesure la pose vraiment affichée.
func _probe(_delta: float) -> void:
	var motion := _s.me.anim.motion
	var skeleton := motion._skeleton
	var world := skeleton.get_global_transform_interpolated()
	for k: int in 2:
		var foot := world * skeleton.get_bone_global_pose(motion._legs[k][2])
		var points := PackedVector3Array([foot * (motion._soles[k][0] as Vector3), foot * (motion._soles[k][1] as Vector3)])
		var down: bool = [motion.left, motion.right][k] > 0.5
		if down and _down[k]:
			var low := 0 if points[0].y + _last[k][0].y < points[1].y + _last[k][1].y else 1
			_path[k] += (points[low] - _last[k][low]) * Vector3(1, 0, 1)
			_low[k] = _low[k].min(_path[k])
			_high[k] = _high[k].max(_path[k])
		elif _low[k] != _high[k]:
			_slides.append(_low[k].distance_to(_high[k]))
			_path[k] = Vector3.ZERO
			_low[k] = Vector3.ZERO
			_high[k] = Vector3.ZERO
		_last[k] = points
		_record[k].append(points)
		_strain = maxf(_strain, (motion._slip[k] + world.basis * [motion.left_shift, motion.right_shift][k]).length())
		_down[k] = down
	_head = _added(["Neck", "Head"])
	_hand = maxf(_added(["LeftLowerArm", "LeftHand"]), _added(["RightLowerArm", "RightHand"]))

	var chest := skeleton.get_bone_global_pose(skeleton.find_bone("Chest"))
	var torso: SpringBoneCollisionCapsule3D = motion.hands.get_node("Torse")
	var middle := chest * torso.position_offset
	var half := (chest.basis * Basis(torso.rotation_offset)).y * (torso.height * 0.5 - torso.radius)
	for k: int in 2:
		var arm := skeleton.find_bone(GaitCycles.LEGS[k] + "LowerArm")
		var hand := skeleton.find_bone(GaitCycles.LEGS[k] + "Hand")
		var now := skeleton.get_bone_global_pose(hand).origin
		var elbow := skeleton.get_bone_global_pose(skeleton.get_bone_parent(arm)) * Transform3D(Basis(motion._before[arm]), skeleton.get_bone_pose_position(arm))
		var alone := elbow * skeleton.get_bone_pose_position(hand)
		var depth := torso.radius - now.distance_to(Geometry3D.get_closest_point_to_segment(now, middle - half, middle + half))
		var usual := torso.radius - alone.distance_to(Geometry3D.get_closest_point_to_segment(alone, middle - half, middle + half))
		_pierce = maxf(_pierce, depth - maxf(usual, 0.0))


func _added(chain: Array[String]) -> float:
	var motion := _s.me.anim.motion
	var before := Quaternion.IDENTITY
	var after := Quaternion.IDENTITY
	for bone: String in chain:
		var id := motion._skeleton.find_bone(bone)
		before *= motion._before[id]
		after *= motion._skeleton.get_bone_pose_rotation(id)
	return rad_to_deg(before.angle_to(after))


# --- Pas -----------------------------------------------------------------

func _steps() -> void:
	for run: bool in [false, true]:
		await _measure_steps("Course" if run else "Marche", [KEY_W], run, false)
	for run: bool in [false, true]:
		var how := " en courant" if run else ""
		await _measure_steps("Pas à gauche" + how, [KEY_A], run, true)
		await _measure_steps("Pas à droite" + how, [KEY_D], run, true)
		await _measure_steps("À reculons" + how, [KEY_S], run, true)
		await _measure_steps("En biais" + how, [KEY_W, KEY_D], run, true)
		await _measure_steps("En biais arrière" + how, [KEY_S, KEY_A], run, true)


## Départ d'où l'on peut avancer longtemps dans cette direction.
func _from(keys: Array[Key]) -> Vector3:
	if KEY_S in keys:
		return Vector3(8, 0.02, 36) if KEY_A in keys else Vector3(0, 0.02, 36)
	if KEY_A in keys:
		return Vector3(8, 0.02, 43)
	return Vector3(-8, 0.02, 43) if KEY_D in keys else Vector3(0, 0.02, 17)


func _measure_steps(title: String, keys: Array[Key], run: bool, aiming: bool) -> void:
	_put(_from(keys), Vector3.FORWARD)
	if aiming:
		var hen: Prop = _s.props.filter(func(p: Prop) -> bool: return not p.lourd and not p.est_corde)[0]
		hen.put(_s.me.global_position + Vector3(0, 1.1, -0.5))
		hen.set_holder(_s.me)
		await _wait(0.3)
		_mouse(MOUSE_BUTTON_RIGHT, true)
	await _wait(0.2)
	if run:
		_key(KEY_SHIFT, true)
	_hold(keys)
	await _wait(0.7)
	_slides.clear()
	_record = [[], []]
	_strain = 0.0
	if Session.arg("photos") != "" and title in ["Marche", "Course", "Pas à gauche", "En biais", "À reculons"]:
		await _photo("%s_%s" % [NAMES[_body], title.to_lower().replace(" ", "_")])
	var speed := 0.0
	var frames := 100 if run else 260
	var from := _s.me.global_position
	for frame: int in frames:
		await get_tree().physics_frame
		speed += _speed() / frames
	var worst: float = _slides.max() if not _slides.is_empty() else INF
	var mean: float = _slides.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / maxi(_slides.size(), 1)
	_expect("%s à %.2f m/s : glisse %.1f cm au pire, %.1f en moyenne, sur %d pas (cadence x%.1f, angle %.0f°, z %.0f)" % [title, speed, worst * 100.0, mean * 100.0,
		_slides.size(), _s.me.anim.get("parameters/allure/scale"), rad_to_deg(_s.me.anim.heading), from.distance_to(_s.me.global_position)], worst < STEP_LIMIT)
	var seen := _slides_by_height()
	var top: float = seen.max() if not seen.is_empty() else 0.0
	_expect("   contre-épreuve, semelle à moins de 1 cm du sol : %.1f cm au pire sur %d passages | pied décalé de %.0f cm au plus" % [top, seen.size(), _strain * 100.0], top < STEP_LIMIT * 100.0)
	_release()
	if aiming:
		_s.me.charge = -1.0
		_mouse(MOUSE_BUTTON_RIGHT, false)
		_s.held_by(_s.me).set_holder(null) if _s.held_by(_s.me) != null else null
	await _wait(0.6)


## Contre-épreuve sans le signal d'appui : chaque passage où la semelle est à moins de 1 cm de son point bas.
func _slides_by_height() -> Array:
	var found: Array = []
	for k: int in 2:
		var ground := INF
		for points: PackedVector3Array in _record[k]:
			ground = minf(ground, minf(points[0].y, points[1].y))
		var at := Vector3.ZERO
		var low := Vector3.ZERO
		var high := Vector3.ZERO
		var size := 0
		for i: int in range(1, _record[k].size()):
			var a: PackedVector3Array = _record[k][i - 1]
			var b: PackedVector3Array = _record[k][i]
			var end := 0 if a[0].y + b[0].y < a[1].y + b[1].y else 1
			if maxf(a[end].y, b[end].y) < ground + 0.01:
				at += (b[end] - a[end]) * Vector3(1, 0, 1)
				low = low.min(at)
				high = high.max(at)
				size += 1
			elif size > 0:
				if size > 2:
					found.append(snappedf(low.distance_to(high) * 100.0, 0.1))
				at = Vector3.ZERO
				low = at
				high = at
				size = 0
	return found


# --- Ressorts ------------------------------------------------------------

func _peak(seconds: float) -> Vector2:
	var top := Vector2.ZERO
	for frame: int in int(seconds * 60):
		await get_tree().physics_frame
		top = top.max(Vector2(_head, _hand))
	return top


func _springs() -> void:
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	await _wait(1.5)
	var still := await _peak(1.0)
	_hold([KEY_SHIFT, KEY_W])
	var start := await _peak(0.5)
	await _wait(0.3)
	var cruise := await _peak(0.6)
	_release()
	var stop := await _peak(0.5)
	await _wait(0.8)
	var rest := await _peak(0.4)
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	_hold([KEY_SHIFT, KEY_W])
	await _wait(0.6)
	_key(KEY_W, false)
	_key(KEY_D, true)
	var turn := await _peak(0.5)
	_release()
	await _wait(0.8)
	_tap(KEY_SPACE)
	await _wait(0.6)
	var land := await _peak(0.6)
	print("info  degrés ajoutés (tête, mains) : immobile %.1f %.1f | démarrage %.1f %.1f | course établie %.1f %.1f | freinage %.1f %.1f | virage %.1f %.1f | réception %.1f %.1f | revenu %.1f %.1f" % [
		still.x, still.y, start.x, start.y, cruise.x, cruise.y, stop.x, stop.y, turn.x, turn.y, land.x, land.y, rest.x, rest.y])
	_expect("La tête réagit au démarrage, au freinage, au virage et à la réception", minf(minf(start.x, stop.x), minf(turn.x, land.x)) > maxf(still.x + 1.0, 2.0))
	_expect("Les mains aussi", minf(minf(start.y, stop.y), minf(turn.y, land.y)) > maxf(still.y + 1.0, 2.0))
	_expect("Retour à la pose", rest.x < 3.0 and rest.y < 6.0)
	_s.settings.secondary_motion = false
	await _wait(0.1)
	_hold([KEY_SHIFT, KEY_W])
	var off := await _peak(0.5)
	_release()
	_expect("Case décochée : aucun ajout", off.x < 0.1 and off.y < 0.1)
	_s.settings.secondary_motion = true


# --- Au hasard -----------------------------------------------------------

func _long_random() -> void:
	seed(int(Session.arg("graine", "1")))
	var top := Vector2.ZERO
	var high := 0
	var shocks := 0
	var broken := 0
	var minutes := int(Session.arg("minutes", "15"))
	for frame: int in minutes * 3600:
		if frame % 900 == 0:
			_release()
			_put([Vector3(-11, 0.1, -4.5), Vector3(12, 0.1, -2), Vector3(-5, 0.1, 7), Vector3(0, 0.1, 30), Vector3(11, 3.0, 26), Vector3(-10, 0.1, 27)][randi() % 6], Vector3.FORWARD)
		if frame % 20 == 0:
			for key: Key in KEYS:
				_key(key, randf() < (0.7 if key == KEY_W else 0.25))
			_key(KEY_SHIFT, randf() < 0.7)
			if randf() < 0.2:
				_s.me.intent.yaw = randf_range(-PI, PI)
		if randf() < 0.05:
			_tap(KEY_SPACE)
		if randf() < 0.01:
			_tap(KEY_CTRL)
		if randf() < 0.01:
			_tap(KEY_E)
		if randf() < 0.01:
			_mouse(MOUSE_BUTTON_RIGHT, randf() < 0.6)
		if randf() < 0.003:
			shocks += 1
			_s.me.knock(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), 0.5)
		if randf() < 0.004:
			shocks += 1
			_s.me.hurt(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(2.0, 12.0))
		await get_tree().physics_frame
		top = top.max(Vector2(_head, _hand))
		high += int(_head > 15.0)
		broken += int(not is_finite(_head) or not is_finite(_hand) or not _s.me.anim.motion._slip[0].is_finite())
	_release()
	_mouse(MOUSE_BUTTON_RIGHT, false)
	_expect("%d min au hasard, %d chocs : tête %.1f° au plus (au-delà de 15° : %.1f %% du temps), mains %.1f°, calculs cassés %d" % [
		minutes, shocks, top.x, high / 36.0 / minutes, top.y, broken], top.x <= 30.0 and broken == 0)
	_expect("Mains dans le torse : %.1f cm de plus que l'animation, au pire" % (maxf(_pierce, 0.0) * 100.0), _pierce < 0.02)
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	await _wait(3.0)
	var rest := await _peak(0.5)
	_expect("Puis au calme : tête %.1f°, mains %.1f°" % [rest.x, rest.y], rest.x < 3.0)
