extends Node
## Test automatique des mouvements, dans le bac à sable, avec les vraies touches.
## godot --headless --fixed-fps 60 --path . -- --part=mouvements --check=DOSSIER [--scenes=sol,murs,toits,hasard] [--graine=1]
## --photos : avec une fenêtre, sans --headless.

const KEYS: Array[Key] = [KEY_W, KEY_A, KEY_S, KEY_D]

var _s: Session
var _m: Moves
var _bad: int = 0
var _top: float = 0.0


func _ready() -> void:
	_s = get_parent()
	_run()


func _run() -> void:
	_s.solo.start(Solo.Kind.SANDBOX, 1)
	while not _s.running:
		await get_tree().physics_frame
	await _wait(0.3)
	_m = _s.me.moves
	var scenes := Session.arg("scenes", "sol,murs,toits,hasard")
	if scenes.contains("sol"):
		await _ground()
		await _crouch()
		await _sprint()
		await _reactive()
	if scenes.contains("murs"):
		await _walls()
		await _heavy()
		await _wolf()
	if scenes.contains("toits"):
		await _roofs()
		await _hands()
	if scenes.contains("hasard"):
		await _random()
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


func _expect(title: String, good: bool) -> void:
	_bad += int(not good)
	print("%s %s" % ["ok   " if good else "ÉCHEC", title])


# --- Au sol --------------------------------------------------------------

func _ground() -> void:
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	await _wait(0.3)
	_hold([KEY_SHIFT, KEY_W])
	var frames := 0
	while _speed() < 3.95 and frames < 120:
		await get_tree().physics_frame
		frames += 1
	var up := frames / 60.0
	await _wait(0.4)
	_expect("Course : clip Move (%s) à %.2f m/s" % [_s.me.anim.state, _s.me.anim.pace], _s.me.anim.state == &"Move" and absf(_s.me.anim.pace - _s.settings.run_speed) < 0.05)
	var from := _s.me.global_position
	_release()
	frames = 0
	await get_tree().physics_frame
	var stop_clip := false
	while _speed() > 0.05 and frames < 120:
		await get_tree().physics_frame
		frames += 1
		stop_clip = stop_clip or _s.me.anim.state == &"RunStop"
	_expect("Arrêt en %.2f s et %.2f m (départ %.2f s), avec RunStop" % [frames / 60.0, from.distance_to(_s.me.global_position), up], frames / 60.0 < up and stop_clip)
	await _photo("arret")
	_hold([KEY_SHIFT, KEY_W])
	await _wait(0.5)
	_release()
	await _wait(0.1)
	_hold([KEY_SHIFT, KEY_W])
	await _wait(0.05)
	_expect("RunStop interrompu dès que je rebouge (%s)" % _s.me.anim.state, _s.me.anim.state == &"Move")
	_release()
	# Glissade
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	_hold([KEY_SHIFT, KEY_W])
	await _wait(0.7)
	_tap(KEY_CTRL)
	await get_tree().physics_frame
	await get_tree().physics_frame
	frames = 0
	var slowest := INF
	while _m.kind == Moves.Kind.SLIDE and frames < 120:
		slowest = minf(slowest, _speed())
		if frames == 20:
			await _photo("glissade")
		await get_tree().physics_frame
		frames += 1
	_expect("Glissade : %.2f s, vitesse minimale %.2f m/s" % [frames / 60.0, slowest], absf(frames / 60.0 - 0.7) < 0.06 and slowest > 3.8)
	_release()
	# Trois clôtures à la suite, sans autre touche que courir
	_put(Vector3(-10, 0.02, 22.5), Vector3.BACK)
	await _wait(0.2)
	var before: int = _m.done.get(&"VAULT", 0)
	_hold([KEY_SHIFT, KEY_W])
	slowest = INF
	frames = 0
	while _s.me.global_position.z < 35.0 and frames < 300:
		await get_tree().physics_frame
		frames += 1
		if frames > 40:
			slowest = minf(slowest, _speed())
		if _m.kind == Moves.Kind.VAULT and absf(_s.me.global_position.z - 29.0) < 0.05:
			await _photo("cloture")
	_release()
	_expect("Trois clôtures franchies en courant (%d Vault), vitesse minimale %.1f m/s" % [_m.done.get(&"VAULT", 0) - before, slowest], _m.done.get(&"VAULT", 0) - before == 3 and slowest > _s.settings.run_speed * 0.87)


func _reactive() -> void:
	# Saut demandé juste avant de toucher le sol.
	for test: Array in [[0.10, true], [0.2, false]]:
		_put(Vector3(0, 0.02, 10), Vector3.FORWARD)
		await _wait(0.3)
		var jumps: int = _m.done.get(&"JUMP", 0)
		_tap(KEY_SPACE)
		await _wait(0.1)
		while _s.me.velocity.y > 0.0:
			await get_tree().physics_frame
		while _time_to_floor() > test[0]:
			await get_tree().physics_frame
		_tap(KEY_SPACE)
		await _wait(0.4)
		_expect("Saut demandé %.2f s avant le sol : %s" % [test[0], "part" if test[1] else "oublié"], (_m.done[&"JUMP"] - jumps == 2) == test[1])
	# Saut juste après un bord.
	for test: Array in [[4, true], [9, false]]:
		await _on_roof(2)
		var jumps: int = _m.done.get(&"JUMP", 0)
		_hold([KEY_SHIFT, KEY_W])
		while _s.me.is_on_floor():
			await get_tree().physics_frame
		for frame: int in test[0]:
			await get_tree().physics_frame
		_tap(KEY_SPACE)
		await _wait(0.05)
		_release()
		_expect("Saut %.2f s après le bord : %s" % [(test[0] + 1) / 60.0, "part" if test[1] else "refusé"], (_m.done.get(&"JUMP", 0) - jumps == 1) == test[1])
		await _wait(1.0)
	# Grosse chute
	for moving: bool in [true, false]:
		await _on_roof(2)
		var title := &"ROLL" if moving else &"LAND"
		var count: int = _m.done.get(title, 0)
		_hold([KEY_SHIFT, KEY_W])
		while _s.me.is_on_floor():
			await get_tree().physics_frame
		if not moving:
			_release()
		while not _s.me.is_on_floor():
			await get_tree().physics_frame
		await _wait(0.2)
		await _photo("roulade" if moving else "reception")
		_expect("Grosse chute %s : %s (%s)" % ["en avançant" if moving else "sans avancer", title, _s.me.anim.state], _m.done.get(title, 0) == count + 1)
		_release()
		await _wait(0.8)


## Accroupi tant que Ctrl est tenu ; en courant, Ctrl glisse toujours, puis il reste accroupi.
func _sprint() -> void:
	var set_up := _s.settings
	_put(Vector3(1, 0.02, 41), Vector3.FORWARD)
	await _wait(0.4)
	_hold([KEY_W])
	await _wait(0.1)
	_release()
	await _wait(0.05)
	_hold([KEY_W])
	await _wait(1.0)
	_expect("Avancer deux fois : %.2f m/s, endurance %.2f" % [_speed(), _s.me.stamina], absf(_speed() - set_up.sprint_speed) < 0.1 and _s.me.stamina < 0.85 and _s.me.stamina > 0.65)
	_release()
	await _wait(0.5)
	_put(Vector3(1, 0.02, 41), Vector3.FORWARD)
	await _wait(0.3)
	_hold([KEY_W])
	await _wait(0.1)
	_release()
	await _wait(0.05)
	_hold([KEY_W])
	await _wait(0.2)
	_s.me.stamina = 0.05
	await _wait(1.0)
	_expect("Endurance vidée : %.2f m/s" % _speed(), absf(_speed() - set_up.run_speed) < 0.1 and _s.me.is_winded())
	_release()
	await _wait(Player.BREATH + set_up.sprint_rest * (Player.SECOND_WIND + 0.05))
	_expect("Après une pause : endurance %.2f" % _s.me.stamina, _s.me.stamina > Player.SECOND_WIND and not _s.me.is_winded())
	_put(Vector3(1, 0.02, 41), Vector3.FORWARD)
	await _wait(0.3)
	_hold([KEY_W])
	await _wait(0.8)
	_expect("Avancer une fois : marche à %.2f m/s" % _speed(), absf(_speed() - set_up.walk_speed) < 0.1)
	_release()
	await _wait(0.4)


func _crouch() -> void:
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	await _wait(0.3)
	_key(KEY_CTRL, true)
	await _wait(0.4)
	var still := _s.me.anim.state
	_hold([KEY_W])
	await _wait(0.6)
	_expect("Ctrl : %s, puis %s à %.2f m/s" % [still, _s.me.anim.state, _speed()], still == &"CrouchIdle" and _s.me.anim.state == &"CrouchMove" and absf(_speed() - Player.CROUCH_SPEED) < 0.05)
	_key(KEY_CTRL, false)
	await _wait(0.4)
	_expect("Ctrl relâché : debout (%s)" % _s.me.anim.state, _s.me.anim.state == &"Move")
	_release()
	await _wait(0.4)
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	await _wait(0.2)
	_hold([KEY_SHIFT, KEY_W])
	await _wait(0.6)
	var slides: int = _m.done.get(&"SLIDE", 0)
	_key(KEY_CTRL, true)
	await _wait(_s.settings.slide_time + 0.4)
	_expect("Ctrl en courant : %d glissade, puis %s" % [_m.done.get(&"SLIDE", 0) - slides, _s.me.anim.state], _m.done.get(&"SLIDE", 0) == slides + 1 and _s.me.anim.state == &"CrouchMove")
	_key(KEY_CTRL, false)
	_release()
	await _wait(0.5)


## Plus grand déplacement d'une main ou d'un pied pendant qu'il tient le mur, en m.
var _grip_from: Array[Vector3] = [Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF]
var _grip_slip: float = 0.0
var _grip_count: int = 0

func _probe_grips(_delta: float) -> void:
	var grip := _s.me.anim.motion.grip
	var skeleton := _s.me.anim.motion._skeleton
	for k: int in 4:
		if not grip._holding[k] or grip.weight < 1.0:
			_grip_from[k] = Vector3.INF
			continue
		var at := skeleton.get_global_transform_interpolated() * skeleton.get_bone_global_pose(grip._bones[k][2]).origin
		if _grip_from[k] == Vector3.INF:
			_grip_from[k] = at
			_grip_count += 1
		_grip_slip = maxf(_grip_slip, at.distance_to(_grip_from[k]))


func _time_to_floor() -> float:
	var v := _s.me.velocity.y
	var h := maxf(_s.me.global_position.y, 0.0)
	return (v + sqrt(v * v + 19.6 * h)) / 9.8


# --- Murs ----------------------------------------------------------------

func _walls() -> void:
	# Escalade seule sur la tour de 6,5 m : pas assez pour atteindre le haut.
	_s.me.anim.motion._skeleton.add_child(PoseStep.make("MesurePrises", _probe_grips))
	_put(Vector3(5.2, 0.02, 30), Vector3.LEFT)
	await _wait(0.2)
	_hold([KEY_SHIFT, KEY_W])
	await _wait(0.2)
	_tap(KEY_SPACE)
	_top = 0.0
	var frames := 0
	for frame: int in 150:
		await get_tree().physics_frame
		_top = maxf(_top, _s.me.global_position.y)
		frames += int(_m.kind == Moves.Kind.CLIMB)
		if frames == 20:
			await _photo("escalade")
	_release()
	_expect("Escalade : %.2f s, pieds au plus haut %.2f m, retombé à %.2f m" % [frames / 60.0, _top, _s.me.global_position.y], absf(frames / 60.0 - 1.2) < 0.05 and _s.me.global_position.y < 0.1)
	_expect("  %d prises, la pire glisse de %.1f cm" % [_grip_count, _grip_slip * 100.0], _grip_count >= 4 and _grip_slip < 0.04)
	# Les deux murs face à face, en sautant de l'un à l'autre.
	_put(Vector3(-0.5, 0.02, 30), Vector3.LEFT) # le mur mince d'abord, la tour ensuite
	await _wait(0.5)
	_hold([KEY_SHIFT, KEY_W])
	_tap(KEY_SPACE)
	_top = 0.0
	var climbing := 0
	var side := -1.0
	var walls: int = _m.done.get(&"WALL_JUMP", 0)
	for frame: int in 400:
		await get_tree().physics_frame
		_top = maxf(_top, _s.me.global_position.y)
		climbing = climbing + 1 if _m.kind == Moves.Kind.CLIMB else 0
		if climbing == 34 or (_m.kind == Moves.Kind.FREE and climbing == 0 and not _s.me.is_on_floor() and _s.me.velocity.y < 0.3 and _touches_wall()):
			_tap(KEY_SPACE)
			side = -side
			_s.me.intent.look_along(Vector3(side, 0, 0))
			if _m.done.get(&"WALL_JUMP", 0) == walls:
				await _wait(0.08)
				await _photo("saut_mural")
		if _s.me.is_on_floor() and _s.me.global_position.y > 6.0:
			break
	_release()
	_expect("Deux murs face à face : %d sauts muraux, arrivé à %.2f m (plus haut %.2f)" % [_m.done.get(&"WALL_JUMP", 0) - walls, _s.me.global_position.y, _top], _s.me.global_position.y > 6.0)
	# Un même mur ne sert qu'une fois.
	_put(Vector3(5.2, 0.02, 30), Vector3.LEFT)
	await _wait(0.2)
	walls = _m.done.get(&"WALL_JUMP", 0)
	_hold([KEY_W])
	await _wait(0.6)
	_tap(KEY_SPACE)
	for frame: int in 80:
		await get_tree().physics_frame
		if frame % 8 == 7 and not _s.me.is_on_floor():
			_tap(KEY_SPACE)
	_release()
	_expect("Même mur en l'air : %d saut mural" % (_m.done.get(&"WALL_JUMP", 0) - walls), _m.done.get(&"WALL_JUMP", 0) - walls == 1)
	# Le mur d'enceinte ne se grimpe pas.
	_put(Vector3(-18, 0.02, 10), Vector3.LEFT)
	await _wait(0.2)
	var climbs := _climbs()
	_hold([KEY_SHIFT, KEY_W])
	await _wait(0.5)
	_tap(KEY_SPACE)
	await _wait(1.0)
	_release()
	_expect("Mur d'enceinte : pas d'escalade", _climbs() == climbs)


func _touches_wall() -> bool:
	return _s.me.is_on_wall()


func _climbs() -> int:
	return _m.done.get(&"CLIMB", 0) + _m.done.get(&"REACH", 0)


func _heavy() -> void:
	_put(Vector3(5.6, 0.02, 30), Vector3.LEFT)
	var log_prop: Prop = _s.get_node("Props/Buche")
	log_prop.put(_s.me.hold_point())
	log_prop.set_holder(_s.me)
	await _wait(0.5)
	var before := [_climbs(), _m.done.get(&"WALL_JUMP", 0), _m.done.get(&"SLIDE", 0), _m.done.get(&"VAULT", 0)]
	_hold([KEY_SHIFT, KEY_W])
	for frame: int in 120:
		await get_tree().physics_frame
		if frame % 10 == 0:
			_tap(KEY_SPACE)
			_tap(KEY_CTRL)
	_release()
	_put(Vector3(-10, 0.02, 23), Vector3.BACK)
	log_prop.put(_s.me.hold_point())
	log_prop.set_holder(_s.me)
	_hold([KEY_SHIFT, KEY_W])
	await _wait(1.2)
	_tap(KEY_CTRL)
	await _wait(0.4)
	_release()
	var after := [_climbs(), _m.done.get(&"WALL_JUMP", 0), _m.done.get(&"SLIDE", 0), _m.done.get(&"VAULT", 0)]
	_expect("Objet lourd en main (%s) : ni escalade, ni saut mural, ni glissade, ni Vault" % _s.me.loaded, before == after and _s.me.loaded)
	log_prop.put(Vector3(-3, 0.35, 4.6))
	await _wait(0.2)


func _wolf() -> void:
	var speeds := []
	for wolf: bool in [false, true]:
		_put(Vector3(5.2, 0.02, 30), Vector3.LEFT)
		await _wait(0.2)
		_s.me.is_wolf = wolf # remis d'accord par la manche dix fois par seconde
		var walls: int = _m.done.get(&"WALL_JUMP", 0)
		_hold([KEY_SHIFT, KEY_W])
		_tap(KEY_SPACE)
		var rise := 0.0
		for frame: int in 110:
			_s.me.is_wolf = wolf
			await get_tree().physics_frame
			if _m.kind == Moves.Kind.CLIMB:
				rise = _s.me.velocity.y
			if wolf and frame == 60:
				_tap(KEY_SPACE)
		_release()
		speeds.append(rise)
		if wolf:
			_expect("Loup : pas de saut mural", _m.done.get(&"WALL_JUMP", 0) == walls)
	_expect("Vitesse d'escalade : villageois %.2f, loup %.2f m/s" % speeds, absf(speeds[1] / maxf(speeds[0], 0.01) - 0.5) < 0.03)
	_s.me.is_wolf = false
	await _wait(0.3)


# --- Toits ---------------------------------------------------------------

func _roofs() -> void:
	# Chaque côté de chaque cabane : monter, puis vérifier qu'il tient debout en haut.
	for cabin: String in ["Cabane1", "Cabane2", "Cabane3"]:
		var place: Transform3D = _s.get_node(cabin).global_transform
		var up := 0
		var tries := 0
		for side: Vector3 in [Vector3(4.6, 0, 0), Vector3(-4.6, 0, 0), Vector3(0, 0, 4.0), Vector3(0, 0, -4.0)]:
			for shift: float in [-1.1, 0.0, 1.1]:
				var local := side + side.cross(Vector3.UP).normalized() * shift
				var at := place * (local + Vector3.UP * 0.02)
				if not _m.is_free(at, 3):
					continue
				tries += 1
				_put(at, place.basis * -side.normalized())
				await _wait(0.1)
				_hold([KEY_SHIFT, KEY_W])
				var photo := cabin == "Cabane1" and tries == 1
				for frame: int in 220:
					if _s.me.is_on_floor() and frame in [18, 70, 120]:
						_tap(KEY_SPACE)
					await get_tree().physics_frame
					if photo and _m.kind == Moves.Kind.HANG:
						photo = false
						await _photo("rebord")
					if _s.me.global_position.y > 2.8 and _s.me.is_on_floor():
						break
				_release()
				await _wait(0.4)
				if _s.me.global_position.y > 2.85 and _m.is_free(_s.me.global_position + Vector3.UP * 0.05, 1, 0.05):
					up += 1
				else:
					print("info  %s côté %s décalage %.1f : resté à %s, %s" % [cabin, side, shift, _s.me.global_position, _m.kind])
		_expect("%s : %d montées sur %d" % [cabin, up, tries], up == tries and tries >= 6)
	# Relier les trois toits du parcours.
	await _on_roof(0)
	_hold([KEY_SHIFT, KEY_W])
	var lowest := INF
	for frame: int in 420:
		await get_tree().physics_frame
		lowest = minf(lowest, _s.me.global_position.y)
		var next := _s.me.global_position.z
		for roof: Vector3 in Course.ROOFS.slice(0, 2):
			if _s.me.is_on_floor() and next > roof.z + 1.75 and next < roof.z + 2.2:
				_tap(KEY_SPACE)
		if next > Course.ROOFS[2].z:
			break
	_release()
	await _wait(0.3)
	_expect("Trois toits reliés, point le plus bas %.2f m, arrivé à %s" % [lowest, _s.me.global_position], _s.me.global_position.y > 2.85 and _s.me.global_position.z > 38.0)
	# Un choc au milieu d'un ClimbUp ne laisse pas dans le mur.
	var worst := 0
	for moment: float in [0.1, 0.3, 0.5, 0.7]:
		_put(Vector3(-11, 0.02, -4.9), Vector3.FORWARD)
		await _wait(0.1)
		_hold([KEY_SHIFT, KEY_W])
		_tap(KEY_SPACE)
		for frame: int in 200:
			await get_tree().physics_frame
			if _m.kind == Moves.Kind.CLIMB_UP and _m._t >= moment:
				break
		_s.me.knock(Vector3.BACK)
		_release()
		await get_tree().physics_frame
		worst += int(not _m.is_free(_s.me.global_position + Vector3.UP * 0.05, 1, 0.08))
		await _wait(2.2)
	_expect("Renversé pendant ClimbUp : jamais dans le mur", worst == 0)


## L'objet porté reste entre les mains.
func _hands() -> void:
	for title: String in ["Poule", "Buche", "Marmite"]:
		var prop: Prop = _s.get_node("Props/" + title)
		_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
		prop.put(_s.me.hold_point())
		prop.set_holder(_s.me)
		await _wait(1.6) # le temps de se relever
		var still := prop.global_position.distance_to(_s.me.anim.hands())
		await _photo("porter_" + title)
		_hold([KEY_SHIFT, KEY_W])
		await _wait(0.8)
		var running := prop.global_position.distance_to(_s.me.anim.hands())
		await _photo("courir_" + title)
		_release()
		_expect("%s : à %.0f cm du milieu des mains à l'arrêt, %.0f cm en courant" % [title, still * 100, running * 100], still < 0.1 and running < 0.2)
		_mouse(MOUSE_BUTTON_RIGHT, true)
		await _wait(0.8)
		await _photo("viser_" + title)
		_mouse(MOUSE_BUTTON_RIGHT, false)
		await _wait(0.08)
		await _photo("lancer_" + title)
		await _wait(0.5)
		_expect("  lancé", _s.held_by(_s.me) == null)
		prop.put(Vector3(8, 0.4, 6))
	_s.knock(_s.me, false, Vector3.FORWARD)
	await _wait(0.7)
	await _photo("au_sol")
	_expect("Au sol : %s" % _s.me.anim.state, _s.me.anim.state in [&"Down", &"GetUp"] and _s.me.is_down())
	await _wait(1.2)
	_expect("Relevé : %s" % _s.me.anim.state, _s.me.anim.state == &"Idle")


# --- Au hasard -----------------------------------------------------------

## Touches au hasard partout, avec des chocs : personne ne doit finir dans le décor.
func _random() -> void:
	seed(int(Session.arg("graine", "1")))
	var inside := 0
	var outside := 0
	var longest := 0
	var minutes := 5
	for frame: int in minutes * 3600:
		if frame % 900 == 0:
			_release()
			_put([Vector3(-11, 0.1, -4.5), Vector3(12, 0.1, -2), Vector3(-5, 0.1, 7), Vector3(0, 0.1, 30), Vector3(11, 3.0, 26), Vector3(-10, 0.1, 27)][randi() % 6], Vector3.FORWARD)
		if frame % 20 == 0:
			for key: Key in KEYS:
				_key(key, key == KEY_W or randf() < 0.2)
			_key(KEY_SHIFT, randf() < 0.8)
			if randf() < 0.12:
				_s.me.intent.yaw = randf_range(-PI, PI)
		if randf() < 0.08:
			_tap(KEY_SPACE)
		if randf() < 0.01:
			_tap(KEY_CTRL)
		if randf() < 0.0015:
			_s.me.knock(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), 0.5)
		if randf() < 0.002:
			_s.me.hurt(Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * 4.0)
		await get_tree().physics_frame
		var at := _s.me.global_position
		if not _m.is_guided() and not _m.is_free(at + Vector3.UP * 0.05, 1, 0.08):
			inside += 1
			longest = maxi(longest, inside)
		else:
			inside = 0
		outside += int(absf(at.x) > 20.0 or at.z < -20.0 or at.z > 45.0 or at.y < -0.2)
	_release()
	_expect("%d min au hasard : dans le décor %.2f s au pire, secours %d, sorti de la cour %d" % [minutes, longest / 60.0, _m.rescues, outside], longest <= 2 and _m.rescues == 0 and outside == 0)
	print("info  mouvements faits : %s" % _m.done)


# --- Petits outils -------------------------------------------------------

func _on_roof(number: int) -> void:
	_release()
	_put(Course.ROOFS[number] + Vector3.UP * 2.92, Vector3.BACK)
	await _wait(0.3)


func _put(at: Vector3, look: Vector3) -> void:
	_s.me.place(at)
	_s.me.face(look)


func _speed() -> float:
	return _s.me.ground_speed


func _hold(keys: Array[Key]) -> void:
	for key: Key in keys:
		_key(key, true)


func _release() -> void:
	for key: Key in [KEY_SHIFT, KEY_W, KEY_A, KEY_S, KEY_D]:
		_key(key, false)


func _wait(seconds: float) -> void:
	for frame: int in int(seconds * 60):
		await get_tree().physics_frame


func _key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(key: Key) -> void:
	_key(key, true)
	if key == KEY_SPACE: # tenu : un appui bref ferait un petit saut
		await get_tree().create_timer(0.3, true, true).timeout
	_key(key, false)


func _mouse(button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = Vector2(900, 600)
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _photo(title: String) -> void:
	if Session.arg("photos") == "":
		return
	# De profil : on y voit les mains, les pieds et le mur.
	var side := Camera3D.new()
	add_child(side)
	side.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var middle := _s.me.global_position + Vector3.UP * 1.1
	for angle: float in [1.2, -1.2, 1.7, -1.7, 2.2, -2.2, 2.8]:
		side.look_at_from_position(middle + _s.me.facing().rotated(Vector3.UP, angle) * 3.0 + Vector3.UP * 0.3, middle)
		if _m._ray(middle, side.global_position + (side.global_position - middle) * 0.1).is_empty():
			break
	side.make_current()
	await RenderingServer.frame_post_draw
	side.queue_free()
	_s.me.show_view()
	get_viewport().get_texture().get_image().save_png("%s/mouv_%s.png" % [Session.arg("check"), title])
