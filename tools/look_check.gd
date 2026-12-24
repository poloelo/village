extends "res://tools/idle_check.gd"
## Test automatique du regard : tête et buste vers la direction, à-coups en gauche-droite, clic droit les mains vides.
## godot --headless --fixed-fps 60 --path . -- --part=regard --check=DOSSIER [--photos avec une fenêtre, sans --headless]

const JOLT: float = 330.0 ## °/s d'écart entre deux images, au pire ; un sursaut visible dépassait 1500


func _run() -> void:
	_s.solo.start(Solo.Kind.SANDBOX, 1)
	while not _s.running:
		await get_tree().physics_frame
	await _wait(0.3)
	_m = _s.me.moves
	_s.players[2].place(Vector3(-15, 0.1, -15))
	_s.me.anim.motion._skeleton.add_child(PoseStep.make("MesureRegard", _probe_idle))
	await _follow()
	for key: Key in [KEY_D, KEY_A, KEY_S]:
		await _watch(key)
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


## Clic droit en courant : le corps reste vers la visée pendant qu'il court de côté ou à reculons, puis se retourne au relâché.
func _watch(key: Key) -> void:
	_release()
	await _wait(0.4)
	_put(Vector3(1, 0.02, 41), Vector3.FORWARD)
	await _wait(0.3)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	_key(KEY_SHIFT, true)
	_key(key, true)
	var worst := 0.0
	var speed := 0.0
	for frame: int in 50:
		await get_tree().physics_frame
		worst = maxf(worst, _gap_to(_s.me.aim()))
		speed = _speed()
		if frame == 35:
			await _photo("vise_%s" % OS.get_keycode_string(key))
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await _wait(0.6)
	var free := _gap_to(_s.me.velocity)
	_release()
	_expect("Clic droit, touche %s : corps à %.0f° de la visée au pire, %.1f m/s ; relâché, à %.0f° de sa course" % [OS.get_keycode_string(key), worst, speed, free],
		worst < 10.0 and speed > _s.settings.run_speed * 0.9 and free < 10.0)


func _gap_to(where: Vector3) -> float:
	return rad_to_deg(_s.me.facing().angle_to(where * Vector3(1, 0, 1)))


## Caméra de côté : à l'arrêt puis en marchant, la tête suit, le buste en prend une part, le bassin non.
func _follow() -> void:
	for side: float in [45.0, -45.0]:
		_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
		_hold([KEY_W])
		await _wait(0.3)
		_release()
		await _wait(0.8)
		_s.me.intent.yaw += deg_to_rad(side)
		var first := [-1, -1]
		var from := [_look_of("Head"), _look_of("Chest")]
		for frame: int in 90:
			await get_tree().physics_frame
			for k: int in 2:
				if first[k] < 0 and (_look_of(["Head", "Chest"][k]) - from[k]) * signf(side) > 6.0:
					first[k] = frame
			if frame == 40:
				await _photo("suivi_arret_%d" % int(side))
		print("info   corps %.0f°, caméra %.0f°" % [rad_to_deg(_s.me.facing_yaw()), rad_to_deg(atan2(_s.me.aim().x, _s.me.aim().z))])
		_say("Arrêt, caméra à %.0f°" % side, side, first[0] >= 0 and first[0] <= first[1])
	for order: Array in [[KEY_D, false], [KEY_A, false], [KEY_S, false], [KEY_D, true]]:
		await _change(order[0], order[1])
	for run: bool in [false, true]:
		for held: int in [8, 18]:
			await _spam(run, held)


## Gauche, droite, gauche... : compare l'à-coup le plus fort avec et sans le suivi du regard.
func _spam(run: bool, held: int) -> void:
	var settings := _s.settings
	var kept := Vector2(settings.head_follow, settings.torso_follow)
	var jolts: Array[Dictionary] = []
	for follow: Vector2 in [Vector2.ZERO, kept]:
		settings.head_follow = follow.x
		settings.torso_follow = follow.y
		_s.me.anim.motion.tune(settings)
		_release()
		await _wait(0.4)
		_put(Vector3(1, 0.02, 41), Vector3.FORWARD)
		await _wait(0.3)
		_key(KEY_SHIFT, run)
		var last := {}
		var speed := {}
		var jolt := {"Head": 0.0, "Chest": 0.0, "Hips": 0.0}
		for frame: int in (held + 3) * 12:
			var beat := frame % (held + 3)
			var key: Key = KEY_A if (frame / (held + 3)) % 2 == 0 else KEY_D
			if beat == 0:
				_key(key, true)
			elif beat == held: # trois images sans aucune touche, comme avec de vrais doigts
				_key(key, false)
			await get_tree().physics_frame
			for part: String in jolt:
				var yaw := rad_to_deg(_s.me.facing_yaw()) + _look_of(part)
				var now := wrapf(yaw - float(last.get(part, yaw)), -180.0, 180.0) * 60.0
				if frame > 3:
					jolt[part] = maxf(jolt[part], absf(now - float(speed[part])))
				last[part] = yaw
				speed[part] = now
		_release()
		jolts.append(jolt)
	var title := "%s, gauche-droite toutes les %d images" % ["Course" if run else "Marche", held + 3]
	_expect("%s : à-coup tête %.0f, buste %.0f, bassin %.0f °/s d'une image à l'autre ; sans suivi %.0f, %.0f, %.0f" % [title,
		jolts[1]["Head"], jolts[1]["Chest"], jolts[1]["Hips"], jolts[0]["Head"], jolts[0]["Chest"], jolts[0]["Hips"]],
		jolts[1]["Head"] < JOLT and jolts[1]["Chest"] < JOLT)


## Il avance puis change de direction : la tête y va d'abord, puis le buste, puis le bassin.
func _change(key: Key, run: bool) -> void:
	_release()
	await _wait(0.4)
	_put(Vector3(1, 0.02, 41), Vector3.FORWARD)
	await _wait(0.3)
	_key(KEY_SHIFT, run)
	_key(KEY_W, true)
	await _wait(0.8)
	var parts: Array[String] = ["Head", "Chest", "Hips"]
	var from: Array[float] = []
	for part: String in parts:
		from.append(_s.me.facing_yaw() + deg_to_rad(_look_of(part)))
	_key(KEY_W, false)
	_key(key, true)
	var title := "%s vers %s" % ["Course" if run else "Marche", OS.get_keycode_string(key)]
	var when: Array[int] = [-1, -1, -1]
	var ahead := 0.0
	var film := ""
	for frame: int in 60:
		await get_tree().physics_frame
		for k: int in 3:
			if when[k] < 0 and absf(rad_to_deg(angle_difference(from[k], _s.me.facing_yaw() + deg_to_rad(_look_of(parts[k]))))) > 25.0:
				when[k] = frame
		ahead = maxf(ahead, absf(_look_of("Head")))
		if frame < 12 and frame % 2 == 1:
			film += " | %.0f %.0f %.0f" % range(3).map(func(k: int) -> float: return absf(rad_to_deg(angle_difference(from[k], _s.me.facing_yaw() + deg_to_rad(_look_of(parts[k]))))))
		if frame == 7:
			await _photo("suivi_%s" % title.replace(" ", "_"))
	var after := absf(_look_of("Head"))
	print("info   %s, degrés tournés par la tête, le buste et le bassin toutes les 2 images%s" % [title, film])
	_release()
	# Buste et bassin : pas d'ordre imposé, la marche les fait déjà tourner à l'opposé l'un de l'autre.
	# Demi-tour : la tête attend de savoir de quel côté le corps tourne, le buste peut la devancer d'une image.
	# En courant, le buste balance déjà avec les bras : on accepte qu'il parte à la même image que la tête.
	_expect("%s : la tête tourne après %d images, le buste %d, le bassin %d ; avance de la tête %.0f°, %.0f° une fois tourné" % [title, when[0], when[1], when[2], ahead, after],
		when[0] >= 0 and when[0] < when[1] + (2 if key == KEY_S else int(run)) and when[0] < when[2] and ahead > 15.0 and after < 12.0)


func _say(title: String, side: float, in_order: bool) -> void:
	var head := _look_of("Head") * signf(side)
	var chest := _look_of("Chest") * signf(side)
	var hips := _look_of("Hips") * signf(side)
	_expect("%s : tête %.0f°, buste %.0f°, bassin %.0f° vers le regard%s" % [title, head, chest, hips, "" if in_order else ", mais le buste part avant la tête"],
		head > 20.0 and chest - hips > 6.0 and head > chest and in_order)
