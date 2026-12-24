extends "res://tools/idle_check.gd"
## Test automatique des yeux : ils partent avant la tête, restent dans leurs limites, clignent, et se ferment quand il est assommé.
## godot --headless --fixed-fps 60 --path . -- --part=yeux --check=DOSSIER [--photos avec une fenêtre, sans --headless]

var _eyes: Eyes


func _run() -> void:
	_s.solo.start(Solo.Kind.SANDBOX, 1)
	while not _s.running:
		await get_tree().physics_frame
	await _wait(0.3)
	_m = _s.me.moves
	_s.players[2].place(Vector3(-15, 0.1, -15))
	_eyes = _s.me.anim.motion.eyes
	_s.me.anim.motion._skeleton.add_child(PoseStep.make("MesureYeux", _probe_idle))
	for side: float in [60.0, -60.0]:
		await _turn(side)
	await _blinks()
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	_s.me.knock(Vector3.BACK, 4.0)
	await _wait(1.6)
	_expect("Assommé (%s) : paupières à %.2f" % [_s.me.anim.state, _eyes.closed], _s.me.anim.state == &"Down" and _eyes.closed > 1.0)
	await _wait(4.0)
	_expect("Relevé (%s) : paupières à %.2f" % [_s.me.anim.state, _eyes.closed], _s.me.anim.state != &"Down" and _eyes.closed < 0.5 or _eyes._blink < 0.3)
	var wolf: Player = _s.players[2]
	_expect("Loup (corps %d) : %d os des yeux, tournés de %s" % [wolf.body, wolf.anim.motion.eyes._eyes.size(), wolf.anim.motion.eyes.turn],
		wolf.body == Player.WOLF_BODY and wolf.anim.motion.eyes._eyes.is_empty() and wolf.anim.motion.eyes.turn == Vector2.ZERO)
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


## Caméra de côté, à l'arrêt : l'œil arrive d'abord, puis la tête le rejoint et il se recentre un peu.
func _turn(side: float) -> void:
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	_hold([KEY_W])
	await _wait(0.3)
	_release()
	await _wait(0.8)
	_s.me.intent.yaw += deg_to_rad(side)
	var from := _look_of("Head")
	var first := [-1, -1]
	var most := 0.0
	for frame: int in 60:
		await get_tree().physics_frame
		most = maxf(most, _eyes.turn.x * signf(side))
		if first[0] < 0 and _eyes.turn.x * signf(side) > 12.0:
			first[0] = frame
		if first[1] < 0 and (_look_of("Head") - from) * signf(side) > 12.0:
			first[1] = frame
		if frame == 5 or frame == 45:
			await _close_up("yeux_%d_%02d" % [int(side), frame])
	_expect("Caméra à %.0f° : yeux de côté à l'image %d, tête à l'image %d, %.0f° au plus" % [side, first[0], first[1], most],
		first[0] >= 0 and first[0] < first[1] and most <= Eyes.MAX_YAW + 1.0)


## 24 s sans bouger : il cligne, jette des coups d'œil, et rien ne saute.
func _blinks() -> void:
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	await _wait(1.0)
	var count := 0
	var shut := false
	var most := 0.0
	var jump := 0.0
	var last := _eyes.turn
	var open := 0
	for frame: int in 1440:
		await get_tree().physics_frame
		if _eyes.closed > 1.0 and not shut:
			shut = true
			count += 1
			if count == 1:
				await _close_up("yeux_clos")
		shut = shut and _eyes.closed > 0.5
		open += int(_eyes.closed < 0.5)
		most = maxf(most, absf(_eyes.turn.x))
		jump = maxf(jump, last.distance_to(_eyes.turn))
		last = _eyes.turn
	_expect("24 s d'attente : %d clignements, yeux ouverts %d %% du temps, coups d'œil à %.0f°, %.0f° par image au plus" % [count, open * 100 / 1440, most, jump],
		count >= 3 and count <= 16 and open > 1200 and most > 8.0 and most <= Eyes.MAX_YAW + 1.0 and jump < 16.0)


func _close_up(title: String) -> void:
	if Session.arg("photos") == "":
		return
	var near := Camera3D.new()
	add_child(near)
	near.fov = 14.0
	near.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var skeleton := _s.me.anim.motion._skeleton
	var face := skeleton.global_transform * (skeleton.get_bone_global_rest(skeleton.find_bone("Head")).origin + Vector3.UP * 0.12)
	near.look_at_from_position(face + _s.me.facing() * 1.6 + Vector3.UP * 0.05, face)
	near.make_current()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [Session.arg("check"), title])
	near.queue_free()
	_s.me.show_view()
