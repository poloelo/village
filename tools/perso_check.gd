extends Node
## Test automatique du personnage seul : pentes, escalier, départ, virage, sauts, réceptions, avec les vraies touches.
## godot --headless --fixed-fps 60 --path . res://player/essai.tscn -- --check [--photos=DOSSIER, avec une fenêtre, sans --headless]

var _p: Player
var _bad: int = 0
var _gaps: Array[float] = [] ## m, semelle posée au-dessus (+) ou dans (-) le sol
var _measuring: bool = false
var _photos: String = ""


func _ready() -> void:
	_p = (get_parent().get(&"player") as Player)
	for text: String in OS.get_cmdline_user_args():
		if text.begins_with("--photos="):
			_photos = text.trim_prefix("--photos=")
	_run()


func _run() -> void:
	await _wait(0.5)
	_p.anim.motion._skeleton.add_child(PoseStep.make("Mesure", _measure))
	await _slopes()
	await _start_and_turn()
	await _jumps()
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


func _expect(title: String, good: bool) -> void:
	_bad += int(not good)
	print("%s %s" % ["ok   " if good else "ÉCHEC", title])


func _measure(_delta: float) -> void:
	if not _measuring:
		return
	var motion := _p.anim.motion
	var world := motion._skeleton.get_global_transform_interpolated()
	for k: int in 2:
		if not (motion._down[k] and motion._weight[k] > 0.9):
			continue
		var foot := world * motion._skeleton.get_bone_global_pose(motion._legs[k][2])
		var gap := INF
		for sole: Vector3 in motion._soles[k]:
			var at := foot * sole
			at = at.move_toward(Vector3(foot.origin.x, at.y, foot.origin.z), 0.02) # frôler la face d'une marche n'est pas y entrer
			var hit := get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 0.6, 1))
			if not hit.is_empty():
				gap = minf(gap, at.y - hit.position.y)
		if gap < INF:
			_gaps.append(gap)


func _gap_over(title: String, limit: float) -> void:
	_gaps.sort()
	if _gaps.is_empty():
		_expect("%s : aucun appui mesuré" % title, false)
		return
	var low := _gaps[int(_gaps.size() * 0.05)] * 100.0
	var high := _gaps[int(_gaps.size() * 0.95)] * 100.0
	_expect("%s : semelle entre %.1f et %.1f cm du sol, %d images" % [title, low, high, _gaps.size()], low > -limit and high < limit)


func _slopes() -> void:
	for walk: Array in [["À plat", Vector3(0, 0.05, 2), 3.0, 0.0], ["Pente de 15°", Vector3(4, 0.05, -5), 3.0, 0.5], ["Pente de 25°", Vector3(8, 0.05, -5), 3.5, 0.9],
			["Pente de 35°", Vector3(12, 0.05, -5), 4.5, 1.2], ["Escalier", Vector3(-3, 0.05, -5.0), 4.0, 0.8], ["Pierres", Vector3(-8.2, 0.05, -5), 5.0, 0.03]]:
		_put(walk[1], Vector3.FORWARD)
		await _wait(0.4)
		_key(KEY_W, true)
		await _wait(1.4)
		_gaps.clear()
		_measuring = true
		await _wait(1.2)
		await _photo(walk[0] + " marche")
		_key(KEY_W, false)
		await _wait(0.9)
		_measuring = false
		await _photo(walk[0] + " arrêt")
		_expect("%s : monté de %.2f m" % [walk[0], _p.global_position.y], _p.global_position.y >= walk[3])
		_gap_over(walk[0], walk[2])


func _start_and_turn() -> void:
	_put(Vector3(0, 0.05, 14), Vector3.FORWARD)
	await _wait(0.4)
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	var start := 0
	while _p.ground_speed < _p.settings.run_speed * 0.9 and start < 120:
		await get_tree().physics_frame
		start += 1
	_expect("Départ : 90 %% de la course en %.2f s" % (start / 60.0), start <= 15)
	await _wait(0.6)
	_key(KEY_W, false)
	_key(KEY_D, true)
	var slowest := INF
	var turned := 0
	for k: int in 40:
		await get_tree().physics_frame
		slowest = minf(slowest, _p.ground_speed)
		if turned == 0 and _p.velocity.normalized().x > 0.95:
			turned = k + 1
	_expect("Quart de tour en courant : tourné en %.2f s, jamais sous %.1f m/s" % [turned / 60.0, slowest], turned > 0 and turned <= 12 and slowest > _p.settings.run_speed * 0.75)
	_key(KEY_D, false)
	_key(KEY_SHIFT, false)
	await _wait(0.6)


func _jumps() -> void:
	var tops: Array[float] = []
	var times: Array[float] = []
	var dips: Array[float] = []
	for hold: float in [0.03, 0.5]:
		_put(Vector3(0, 0.05, 8), Vector3.FORWARD)
		await _wait(0.4)
		var floor_y := _p.global_position.y
		_key(KEY_SPACE, true)
		get_tree().create_timer(hold, true, true).timeout.connect(_key.bind(KEY_SPACE, false))
		var top := 0.0
		var time := 0
		await _wait(0.05)
		while not _p.is_on_floor() and time < 120:
			await get_tree().physics_frame
			top = maxf(top, _p.global_position.y - floor_y)
			time += 1
		var dip := 0.0
		for k: int in 20:
			await get_tree().process_frame
			dip = maxf(dip, _p.anim.motion._dip.x)
			if k == 4:
				await _photo("réception %.2f" % hold)
		tops.append(top)
		times.append(time / 60.0 + 0.05)
		dips.append(dip)
	_expect("Saut bref %.2f m en %.2f s, tenu %.2f m en %.2f s" % [tops[0], times[0], tops[1], times[1]], tops[0] < tops[1] * 0.7 and absf(tops[1] - _p.settings.jump_height) < 0.12)
	_expect("Genoux pliés à la réception : %.0f cm puis %.0f cm" % [dips[0] * 100.0, dips[1] * 100.0], dips[1] > 0.05 and dips[1] <= BodyMotion.LAND_DIP + 0.001 and dips[0] < dips[1])


# --- Outils --------------------------------------------------------------

func _put(at: Vector3, toward: Vector3) -> void:
	_p.place(at)
	_p.face(toward)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, true).timeout


func _key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)


func _photo(title: String) -> void:
	if _photos == "":
		return
	var spare := Camera3D.new()
	add_child(spare)
	var target := _p.global_position + Vector3.UP * 0.75
	spare.look_at_from_position(target + Vector3(2.3, 0.35, 0.5), target)
	spare.fov = 50.0
	spare.make_current()
	get_tree().paused = true
	for k: int in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_photos, title.validate_filename().replace(" ", "_")])
	get_tree().paused = false
	_p.show_view()
	spare.queue_free()
