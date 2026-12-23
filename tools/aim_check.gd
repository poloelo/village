extends "res://tools/feel_check.gd"
## Test automatique de la visée (armer un lancer) : le dos doit tourner petit à petit du bassin à la tête.
## godot --headless --fixed-fps 60 --path . -- --part=visee --check=DOSSIER [--corps=0]
## --photos : avec une fenêtre, sans --headless.

const CHAIN: Array[String] = ["Hips", "Spine", "Chest", "Neck", "Head"]
const WAYS: Dictionary[String, Array] = {"immobile": [], "avant": [KEY_W], "gauche": [KEY_A], "droite": [KEY_D], "recul": [KEY_S],
	"avant_gauche": [KEY_W, KEY_A], "avant_droite": [KEY_W, KEY_D], "recul_gauche": [KEY_S, KEY_A], "recul_droite": [KEY_S, KEY_D]}
const JOINT: float = 40.0 ## degrés, plus grand écart moyen entre deux os voisins
const TWIST: float = 60.0 ## degrés, plus grand écart moyen entre le bassin et la poitrine
const LOOK: float = 25.0 ## degrés, plus grand écart moyen entre le regard et la cible

var _sum: Array[Vector3] = []
var _count: int = 0
var _jolt: float = 0.0 ## plus grand mouvement de la tête en une image, en degrés
var _before: Quaternion
var _camera := Camera3D.new()


func _run() -> void:
	var body := int(Session.arg("corps", "0"))
	_s.game.bodies[1] = body
	_s.solo.start(Solo.Kind.SANDBOX, 1)
	while not _s.running:
		await get_tree().physics_frame
	await _wait(0.3)
	_m = _s.me.moves
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	print("--- corps %d : lacet et inclinaison moyens par rapport à la visée, en degrés" % body)
	_s.me.anim.motion._skeleton.add_child(PoseStep.make("Mesure", _probe))
	for title: String in WAYS:
		await _aim(title, WAYS[title], body)
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


func _aim(title: String, keys: Array, body: int) -> void:
	var held: Array[Key] = []
	held.assign(keys)
	_put(_from(held), Vector3.FORWARD)
	var hen: Prop = _s.props.filter(func(p: Prop) -> bool: return not p.lourd and not p.est_corde)[0]
	hen.put(_s.me.global_position + Vector3(0, 1.1, -0.5))
	hen.set_holder(_s.me)
	await _wait(0.3)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await _wait(0.3)
	_hold(held)
	await _wait(0.8)
	_sum = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	_count = 0
	_jolt = 0.0
	if Session.arg("photos") != "":
		for side: int in 2: # de trois quarts face, puis de dos
			await _shot("%s_%d_%d" % [title, body, side], [2.6, 0.7][side] + PI * side)
	var speed := INF
	for frame: int in 96:
		await get_tree().physics_frame
		speed = minf(speed, _speed())
	var yaw := PackedFloat32Array()
	var lean := PackedFloat32Array()
	for part: Vector3 in _sum:
		yaw.append(rad_to_deg(atan2(part.x, part.z)))
		lean.append(part.y / _count)
	var joint := 0.0
	for k: int in 4:
		joint = maxf(joint, absf(wrapf(yaw[k + 1] - yaw[k], -180.0, 180.0)))
	var twist := absf(wrapf(yaw[2] - yaw[0], -180.0, 180.0))
	var text := ""
	for k: int in 5:
		text += " %s %.0f/%.0f" % [CHAIN[k], yaw[k], lean[k]]
	var angle := rad_to_deg(_s.me.anim.heading)
	_expect("%-13s%s | pas à %.0f°, %.1f m/s | bassin-poitrine %.0f, plus grande cassure %.0f, à-coup de tête %.1f" % [title, text, angle, speed, twist, joint, _jolt],
		joint < JOINT and twist < TWIST and absf(yaw[4]) < LOOK and _s.me.charge >= 0.0 and (keys.is_empty() or speed > 0.5))
	_release()
	_s.me.charge = -1.0
	_mouse(MOUSE_BUTTON_RIGHT, false)
	if _s.held_by(_s.me) != null:
		_s.held_by(_s.me).set_holder(null)
	await _wait(0.5)


func _shot(title: String, angle: float) -> void:
	var middle := _s.me.global_position + Vector3.UP * 1.0
	_camera.look_at_from_position(middle + Vector3.BACK.rotated(Vector3.UP, angle) * 2.6 + Vector3.UP * 0.2, middle)
	_camera.make_current()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/mouv_%s.png" % [Session.arg("check"), title])
	_s.me.show_view()


## Pose affichée, en dernier sur le squelette. Lacet : somme des directions ; inclinaison : en degrés, positif vers l'avant.
func _probe(_delta: float) -> void:
	var skeleton := _s.me.anim.motion._skeleton
	var off := angle_difference(_s.me._model.rotation.y, atan2(_s.me.aim().x, _s.me.aim().z))
	if _sum.is_empty():
		return
	for k: int in 5:
		var bone := skeleton.find_bone(CHAIN[k])
		var turn := skeleton.get_bone_global_pose(bone).basis.orthonormalized() * skeleton.get_bone_global_rest(bone).basis.orthonormalized().inverse()
		var ahead := (turn * Vector3.BACK).rotated(Vector3.UP, -off)
		_sum[k] += Vector3(ahead.x, rad_to_deg(asin(clampf(-ahead.y, -1.0, 1.0))), ahead.z)
		if k == 4:
			var now := turn.get_rotation_quaternion()
			if _count > 0:
				_jolt = maxf(_jolt, rad_to_deg(_before.angle_to(now)))
			_before = now
	_count += 1
