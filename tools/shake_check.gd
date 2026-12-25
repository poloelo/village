extends "res://tools/feel_check.gd"
## Test automatique des tremblements : à-coups du bassin, du buste, de la tête, des genoux et des pieds d'une image à l'autre.
## À lancer à une cadence d'écran différente de la physique : --fixed-fps 144
## godot --headless --fixed-fps 144 --path . -- --part=tremble --check=DOSSIER

const CALM_SHAKE: float = 30.0 ## m/s², accélération habituelle du bassin : au-delà il tremble
const JUMP: float = 1.0 ## m/s, plus grand à-coup du bassin : au-delà tout le corps saute
const BRAKING: float = 90.0 ## m/s², à moins de 90 images/s un vrai freinage dépasse déjà JUMP d'une image à l'autre
const PARTS: Array[String] = ["Hips", "Chest", "Head", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot"]

var _speeds: Array[Vector3] = []
var _spins: Array[Vector3] = []
var _was: Array[Transform3D] = []
var _shake: Array[PackedFloat32Array] = [] ## m/s de changement de vitesse en une image
var _twist: Array[PackedFloat32Array] = [] ## degrés/s, idem
var _title: String = ""


func _run() -> void:
	_s.solo.start(Solo.Kind.SANDBOX, 1)
	while not _s.running:
		await get_tree().physics_frame
	await _wait(0.3)
	_m = _s.me.moves
	_s.players[2].place(Vector3(-15, 0.1, -15))
	_s.me.anim.motion._skeleton.add_child(PoseStep.make("Mesure", _probe_shake))
	await _case("Immobile", [], 0.0, 0.0)
	await _case("Tout droit", [KEY_W], 0.0, 0.0)
	await _case("Marche 90°/s", [KEY_W], 90.0, 0.0)
	await _case("Marche zigzag", [KEY_W], 150.0, 0.7)
	await _case("Course droite", [KEY_SHIFT, KEY_W], 0.0, 0.0)
	await _case("Course 120°/s", [KEY_SHIFT, KEY_W], 120.0, 0.0)
	await _case("Sur place", [], 120.0, 0.0)
	await _case("Départs", [KEY_W], 0.0, 0.0, [[KEY_W], []])
	await _case("Départs course", [KEY_SHIFT, KEY_W], 0.0, 0.0, [[KEY_SHIFT, KEY_W], []])
	await _case("Angles droits", [KEY_W], 0.001, 0.0, [[KEY_W], [KEY_D], [KEY_S], [KEY_A]])
	await _case("Angles course", [KEY_SHIFT, KEY_W], 0.001, 0.0, [[KEY_SHIFT, KEY_W], [KEY_SHIFT, KEY_D], [KEY_SHIFT, KEY_S], [KEY_SHIFT, KEY_A]])
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


## `order` : touches tenues tour à tour, 0,5 s chacune.
func _case(title: String, keys: Array[Key], speed: float, swap: float, order: Array = []) -> void:
	_release()
	_put(Vector3(1, 0.02, 41) if speed > 0.0 else Vector3(0, 0.02, 17), Vector3.FORWARD)
	await _wait(0.5)
	_hold(keys)
	await _wait(0.6)
	_title = title
	_was.clear()
	_shake.clear()
	_twist.clear()
	for part: String in PARTS:
		_shake.append(PackedFloat32Array())
		_twist.append(PackedFloat32Array())
	_speeds.clear()
	_spins.clear()
	var sign := 1.0
	for frame: int in 180:
		if swap > 0.0 and frame % int(swap * 60.0) == 0:
			sign = -sign
		if not order.is_empty() and frame % 30 == 0:
			_release()
			for key: Key in order[(frame / 30 + 1) % order.size()]:
				_key(key, true)
		_s.me.intent.yaw += deg_to_rad(speed) * sign / 60.0
		await get_tree().physics_frame
	_release()
	var line := ""
	for k: int in PARTS.size():
		var a := _shake[k].duplicate()
		var b := _twist[k].duplicate()
		a.sort()
		b.sort()
		line += " | %s %.2f/%.2f %.0f/%.0f" % [PARTS[k].replace("Lower", ""), a[a.size() / 2], a[-3], b[b.size() / 2], b[-3]]
	var usual := _shake[0].duplicate()
	usual.sort()
	var calm: float = usual[usual.size() / 2]
	_expect("%-14s : médiane/pire, m/s puis °/s%s" % [title, line], calm < CALM_SHAKE * get_process_delta_time() and usual[-3] < maxf(JUMP, BRAKING * get_process_delta_time()))
	_was.clear()
	_title = ""


func _probe_shake(delta: float) -> void:
	if _title == "" or delta <= 0.0:
		return
	var skeleton := _s.me.anim.motion._skeleton
	var world := skeleton.get_global_transform_interpolated()
	var now: Array[Transform3D] = []
	for part: String in PARTS:
		now.append(world * skeleton.get_bone_global_pose(skeleton.find_bone(part)))
	var first := _speeds.is_empty()
	if not _was.is_empty():
		for k: int in PARTS.size():
			var speed := (now[k].origin - _was[k].origin) / delta
			var turn := (now[k].basis * _was[k].basis.inverse()).orthonormalized().get_rotation_quaternion()
			var spin := turn.get_axis() * rad_to_deg(wrapf(turn.get_angle(), -PI, PI)) / delta if turn.get_angle() > 0.0001 else Vector3.ZERO
			if first:
				_speeds.append(speed)
				_spins.append(spin)
				continue
			_shake[k].append(speed.distance_to(_speeds[k]))
			_twist[k].append(spin.distance_to(_spins[k]))
			_speeds[k] = speed
			_spins[k] = spin
	_was = now
