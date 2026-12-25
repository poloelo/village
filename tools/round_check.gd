extends "res://tools/net_check.gd"
## Test automatique d'une manche à trois instances, piloté par l'hôte.
## Hôte : --host --part=manche --check=DOSSIER [--lag=100] [--wolf=2] [--scenes=coups]   Invités : --join=127.0.0.1 --part=manche --check=DOSSIER
## --wolf=1 : l'hôte est le loup ; --wolf=2 : le premier invité.

var _g: Round
var _lag: float
var _bad: int = 0
var _wolf: int
var _a: int ## villageois
var _b: int


func _run() -> void:
	_g = _s.game
	while _s.players.size() < 3 or _s.players.values().any(func(p: Player) -> bool: return not p.simulated and p.buffer.is_empty()):
		await get_tree().process_frame
	await _wait(1.5)
	_lag = 0.35 + _s.lag_ms * 0.004
	_wolf = _g.order[int(Session.arg("wolf", "2")) - 1]
	var others := _g.order.filter(func(id: int) -> bool: return id != _wolf)
	_a = others[0]
	_b = others[1]
	print("=== %d ms par trajet, loup : %s" % [_s.lag_ms, "l'hôte" if _wolf == 1 else "un invité"])
	await _start_round()
	# --scenes=coups,capture,fins : pour lancer les parties en parallèle sur des ports différents.
	var scenes := Session.arg("scenes", "mains,cour1,cour2,cour3,agile,coups,capture,fins")
	if scenes.contains("mains"):
		await _hands()
	for k: int in 3:
		if scenes.contains("cour%d" % (k + 1)):
			await _yard(_g.order[k])
	if scenes.contains("agile"):
		for id: int in _g.order:
			await _agile(id)
	if scenes.contains("coups"):
		await _hits()
		await _chase()
	if scenes.contains("capture"):
		await _stun_and_capture()
	if scenes.contains("fins"):
		await _eliminate()
		await _survive()
		await _leavers()
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	for id: int in multiplayer.get_peers():
		_order.rpc_id(id, -1, "quit", [])
	await _wait(0.5)
	get_tree().quit()


func _expect(title: String, got: Variant, wanted: Variant) -> void:
	var same: bool = (got is Array) == (wanted is Array) and got == wanted # un tableau : les écrans ne sont pas d'accord
	if not same:
		_bad += 1
	print("%s %s : %s%s" % ["ok   " if same else "ÉCHEC", title, got, "" if same else " (attendu %s)" % wanted])


## Exécute une fonction chez un joueur, hôte compris.
func _on(peer: int, method: String, args: Array = []) -> Variant:
	if peer == 1:
		return await callv(method, args)
	return await _ask_to(peer, method, args)


## Valeur vue par chacun des trois écrans, si elle est la même ; sinon la liste.
func _everywhere(method: String) -> Variant:
	var seen: Array = []
	for id: int in _g.order:
		seen.append(await _on(id, method))
	return seen[0] if seen.all(func(v: Variant) -> bool: return v == seen[0]) else seen


func _start_round() -> void:
	_g.start(_wolf)
	await _wait(_lag + 0.2)


func _again() -> void:
	_g._hud._replay.pressed.emit()
	await _wait(_lag)
	_expect("Rejouer ramène au salon partout", await _everywhere("phase_seen"), Round.Phase.LOBBY)
	await _start_round()


# --- Scénarios -----------------------------------------------------------

func _hands() -> void:
	var hen := _prop("Poule")
	var guest := _a if _a != 1 else _b
	var other := _b if guest == _a else _a
	var middle := Vector3(-1, 0.3, 3)
	await _on(_wolf, "stand", [Vector3(3, 0.05, 6), Vector3.LEFT])
	_put(hen, middle)
	await _on(guest, "stand", [Vector3(-1.9, 0.05, 3), Vector3.RIGHT])
	await _wait(_lag + 0.6)
	var delay: float = await _on(guest, "grab_delay")
	_expect("Prise d'un invité : en main en %.0f ms (aller-retour %d ms), sous 50 ms" % [delay, _s.players[guest].get_meta(&"ping", 0) if guest == 1 else int(await _on(guest, "ping_seen"))], delay < 50.0, true)
	await _wait(_lag)
	_expect("  confirmée sur les 3 écrans", await _everywhere("hen_holder"), guest)
	# Les deux villageois attrapent au même instant.
	var wins := {guest: 0, other: 0}
	var disagreements := 0
	var undone := 0
	for trial: int in 8:
		_put(hen, middle)
		await _on(guest, "stand", [Vector3(-1.9, 0.05, 3), Vector3.RIGHT])
		await _on(other, "stand", [Vector3(-0.1, 0.05, 3), Vector3.LEFT])
		await _wait(_lag + 0.5)
		var when := Time.get_unix_time_from_system() + 0.25
		_on(guest, "grab_at", [when])
		_on(other, "grab_at", [when + (0.0 if trial % 2 == 0 else _s.lag_ms * 0.0015)])
		await _wait(0.45 + _lag)
		var seen: Variant = await _everywhere("hen_holder")
		if seen is Array or seen == 0:
			disagreements += 1
			print("info  essai %d : %s" % [trial, seen])
			continue
		wins[seen] += 1
		undone += int(not await _on(other if seen == guest else guest, "holds_something"))
	_expect("Prises simultanées %s : désaccords" % wins, disagreements, 0)
	_expect("  geste du perdant annulé", undone, 8 - disagreements)
	_put(hen, middle)


## Un joueur parcourt la cour : vitesse, poule, clôture, cabanes.
func _yard(id: int) -> void:
	var hen := _prop("Poule")
	var who := "loup" if id == _wolf else "villageois"
	who += " hôte" if id == 1 else " invité"
	# Les autres à l'écart
	for k: int in _g.order.size():
		if _g.order[k] != id:
			await _on(_g.order[k], "stand", [Vector3(-14 + k * 2.0, 0.05, 18), Vector3.FORWARD])
	var speed: float = await _on(id, "speed_at", [Vector3(0, 0.05, 16)])
	_expect("Course du %s (%.2f m/s)" % [who, speed], absf(speed - (4.6 if id == _wolf else 4.0)) < 0.25, true)
	for jump: bool in [false, true]:
		_put(hen, Vector3(0, 0.3, 3))
		await _on(id, "stand", [Vector3(0, 0.05, 5), Vector3.FORWARD])
		await _wait(_lag + 0.6)
		var from := hen.global_position
		var top: float = await _on(id, "run_into", [1.1, jump])
		await _wait(_lag)
		var moved := (hen.global_position - from).length()
		_expect("Poule, %s%s : poussée de %.1f m, pieds au plus haut %.2f m" % [who, " en sautant" if jump else "", moved, top],
			(jump or moved > 0.4) and top < (1.35 if jump else 0.12), true)
	for jump: bool in [false, true]:
		await _on(id, "stand", [Vector3(9, 0.05, 3.6), Vector3.FORWARD])
		await _wait(0.2)
		await _on(id, "cross_fence", [jump])
		var at: Vector3 = await _on(id, "where")
		_expect("Clôture, %s %s : franchie" % [who, "en sautant" if jump else "en courant dessus"], at.z < 1.2, true)
	var crossed := 0
	for cabin: String in ["Cabane1", "Cabane2", "Cabane3"]:
		crossed += int(await _on(id, "cross_cabin", [cabin]))
	_expect("Cabanes traversées par le %s" % who, crossed, 3)


## Un joueur franchit une clôture, monte sur un toit et en saute ; les autres doivent voir les mêmes gestes.
func _agile(id: int) -> void:
	var who := ("loup" if id == _wolf else "villageois") + (" hôte" if id == 1 else " invité")
	for k: int in _g.order.size():
		if _g.order[k] != id:
			await _on(_g.order[k], "stand", [Vector3(-14 + k * 2.0, 0.05, 18), Vector3.FORWARD])
	for test: Array in [["clôture", "vault_now", ["Vault"], 0.0], ["glissade", "slide_now", ["Slide"], 0.0],
			["toit", "climb_now", ["Hang", "ClimbUp"], 2.9], ["saut du toit", "leap_now", ["Roll"], 0.0]]:
		for other: int in _g.order:
			await _on(other, "watch_player", [id])
		await _on(id, test[1])
		await _wait(_lag + 0.3)
		var good := true
		var story: Array = []
		for other: int in _g.order:
			var seen: Array = await _on(other, "player_watched")
			story.append(seen)
			good = good and test[2].all(func(clip: String) -> bool: return seen[0].has(clip)) and absf(seen[1] - test[3]) < 0.1 and seen[2] < 0.35
		_expect("%s, %s : mêmes gestes et même place sur les 3 écrans%s" % [test[0], who, "" if good else " " + str(story)], good, true)


func _hits() -> void:
	_expect("Même loup sur les 3 écrans", await _everywhere("wolf_seen"), _wolf)
	_expect("Loup au départ prévu", (await _on(_wolf, "where")).distance_to(_g.wolf_start) < 0.3, true)
	await _on(_a, "picture", ["depart"])
	# [distance devant le loup, direction du coup, PV attendus, titre]
	await _on(_b, "stand", [Vector3(-3, 0.05, 5.5), Vector3.RIGHT])
	for test: Array in [[1.4, Vector3.RIGHT, 2, "Coup de face"], [3.2, Vector3.RIGHT, 2, "Trop loin"], [1.4, Vector3.LEFT, 2, "Dos tourné"]]:
		await _on(_wolf, "stand", [Vector3(-2, 0.05, 1.5), test[1]])
		await _on(_a, "stand", [Vector3(-2 + test[0], 0.05, 1.5), Vector3.LEFT])
		await _wait(_lag + 0.8)
		_g.respite.clear() # chaque coup est jugé seul
		await _on(_wolf, "strike", [test[1]])
		await _wait(_lag)
		_expect("%s : PV" % test[3], await _everywhere("hp_seen"), {_a: test[2], _b: 3})
	# Mur de cabane entre les deux
	await _on(_wolf, "stand", [Vector3(-14.7, 0.05, -9), Vector3.RIGHT])
	await _on(_a, "stand", [Vector3(-13.4, 0.05, -9), Vector3.LEFT])
	await _wait(_lag + 0.8)
	_g.respite.clear()
	await _on(_wolf, "strike", [Vector3.RIGHT])
	await _wait(_lag)
	_expect("À travers un mur : PV", _g.hp[_a], 2)
	# Deux clics trop rapprochés
	await _on(_wolf, "stand", [Vector3(-2, 0.05, 1.5), Vector3.RIGHT])
	await _on(_a, "stand", [Vector3(-0.8, 0.05, 1.5), Vector3.LEFT])
	await _wait(_lag + 0.8)
	_g.respite.clear()
	_on(_wolf, "strike", [Vector3.RIGHT])
	await _wait(0.25)
	_g.respite.clear()
	_on(_wolf, "strike", [Vector3.RIGHT])
	await _wait(_lag + 0.2)
	_expect("Deux clics rapides, un seul coup : PV", _g.hp[_a], 1)
	await _respite()
	await _on(_wolf, "stand", [_meters_near("Lanterne"), Vector3.RIGHT])
	await _wait(_lag)
	await _on(_wolf, "force_grab", [_prop("Lanterne").id])
	await _wait(_lag)
	_expect("Le loup ne peut rien porter", _s.held_by(_s.players[_wolf]) == null, true)


## Touché, il ne peut pas être refrappé pendant 3 s et court plus vite, sur son écran aussi.
func _respite() -> void:
	for id: int in [_a, _b]:
		_g.hp[id] = 3
		_g.respite.clear()
		var hits: Array[int] = []
		for pause: float in [0.8, 1.2, _g.respite_time]:
			await _on(_wolf, "stand", [Vector3(-2, 0.05, 1.5), Vector3.RIGHT])
			await _on(id, "stand", [Vector3(-0.8, 0.05, 1.5), Vector3.LEFT])
			await _wait(_lag + pause)
			await _on(_wolf, "strike", [Vector3.RIGHT])
			await _wait(_lag)
			hits.append(_g.hp[id])
		_expect("Coup, coup pendant le répit, coup après : PV", hits, [2, 2, 1])
		_expect("Il court plus vite pendant le répit", await _on(id, "quickness"), _g.respite_speed)
		await _wait(_g.respite_time + 0.2)
		_expect("Puis à sa vitesse normale", await _on(id, "quickness"), 1.0)
		await _on(id, "stand", [Vector3(-3, 0.05, 5.5), Vector3.RIGHT])
	_g.hp[_a] = 1
	_g.hp[_b] = 3


func quickness() -> float:
	return _s.me.speed_factor


## Le villageois passe en courant ; ce que le loup voit à portée doit toucher.
func _chase() -> void:
	var seen := 0
	var agreed := 0
	for trial: int in 8:
		_g.hp[_a] = 3
		_g.respite.clear()
		await _on(_wolf, "stand", [Vector3(1, 0.05, 3), Vector3.FORWARD])
		await _on(_a, "stand", [Vector3(-3.5, 0.05, 1.9), Vector3.RIGHT])
		await _wait(_lag + 0.7)
		_on(_a, "dash", [1.6])
		var in_reach: bool = await _on(_wolf, "strike_after", [0.75 + trial * 0.08, _a])
		await _wait(_lag + 0.5)
		var hit := _g.hp[_a] < 3
		seen += int(in_reach)
		agreed += int(in_reach == hit)
	print("info  Cible en course : à portée à l'écran du loup %d/8, décision de l'hôte identique %d/8" % [seen, agreed])
	if agreed < 7:
		_bad += 1
	_g.hp[_a] = 3
	_g.hp[_b] = 3


func _stun_and_capture() -> void:
	var rope := _prop("Corde")
	# Une bûche sur un villageois : simple chute, pas d'assommage.
	await _throw_log(_b, _a)
	_expect("Bûche sur un villageois : loup non assommé", _g.stun_left, 0.0)
	await _wait(2.2)
	await _throw_log(_b, _wolf)
	_expect("Bûche sur le loup : assommé", _g.stun_left > 0.0, true)
	_expect("Loup couché sur les 3 écrans", await _everywhere("wolf_down"), true)
	await _on(_b, "picture", ["assomme"])
	await _on(_a, "stand", [_near_wolf(Vector3(0, 0, 1.2)), Vector3.FORWARD])
	await _on(_wolf, "strike", [Vector3.BACK])
	await _wait(_lag)
	_expect("Loup assommé : son coup ne part pas", _g.hp[_a], 3)
	var from := Time.get_ticks_msec()
	while _g.stun_left > 0.0:
		await get_tree().physics_frame
	_expect("Réveil à l'heure", Time.get_ticks_msec() - from < 6000, true)
	_expect("Protégé juste après : pas d'enchaînement", _g.try_stun(), false)
	_g._protected = 0.0
	# Capture sans corde, puis seul, puis interrompue, puis complète.
	for test: Array in [["sans corde", false, true, 2.6, false], ["seul", true, false, 2.6, false],
			["relâchée à mi-chemin", true, true, 1.2, false], ["à deux avec la corde", true, true, 2.6, true]]:
		await _on(_wolf, "stand", [Vector3(0, 0.05, 3), Vector3.RIGHT])
		await _wait(0.2)
		if test[1]:
			_put(rope, Vector3(0.6, 0.3, 4.2))
			await _on(_a, "stand", [Vector3(0, 0.05, 4.2), Vector3.RIGHT])
			await _wait(_lag + 0.2)
			await _on(_a, "force_grab", [rope.id])
		else:
			_put(rope, Vector3(-11, 0.3, -9))
			await _on(_a, "stand", [Vector3(0, 0.05, 4.2), Vector3.RIGHT])
		await _on(_b, "stand", [Vector3(0, 0.05, 1.8), Vector3.RIGHT])
		await _wait(_lag + 0.2)
		_stun_now()
		await _wait(_lag * 0.7)
		_on(_a, "hold_f", [test[3]])
		if test[2]:
			_on(_b, "hold_f", [test[3]])
		await _wait(1.0)
		if test[4]:
			await _on(_a, "picture", ["capture"])
		var middle := _g.capture
		await _wait(test[3] - 1.0 + _lag + 0.3)
		_expect("Capture %s (jauge %.0f %% à 1 s) : réussie" % [test[0], middle * 100], _g.phase == Round.Phase.OVER, test[4])
		if not test[4]:
			_expect("  jauge remise à zéro", _g.capture, 0.0)
			while _g.stun_left > 0.0:
				await get_tree().physics_frame
			_g._protected = 0.0
	_expect("Même résultat sur les 3 écrans", await _everywhere("result_seen"), "Les villageois ont capturé le loup !")
	await _on(_a, "picture", ["fin"])
	await _again()


func _eliminate() -> void:
	_expect("Nouvelle manche : PV", await _everywhere("hp_seen"), {_a: 3, _b: 3})
	_put(_prop("Poule"), Vector3(-0.2, 0.3, 1.5))
	for id: int in [_a, _b]:
		for blow: int in 3:
			await _on(_wolf, "stand", [Vector3(-2, 0.05, 1.5), Vector3.RIGHT])
			await _on(id, "stand", [Vector3(-0.8, 0.05, 1.5), Vector3.LEFT])
			await _wait(_lag + 0.75)
			_g.respite.clear()
			if id == _a and blow == 2:
				await _on(_a, "force_grab", [_prop("Poule").id])
				await _wait(_lag)
			await _on(_wolf, "strike", [Vector3.RIGHT])
			await _wait(_lag)
		if id == _a:
			_expect("Premier éliminé, la manche continue", _g.phase == Round.Phase.PLAY, true)
			_expect("Il a lâché son objet", _s.held_by(_s.players[_a]) == null, true)
			await _wait(1.5) # fin de la glissade due au coup
			var before: Vector3 = await _on(_a, "where")
			await _on(_a, "dash", [0.6])
			_expect("Éliminé : ne bouge plus", (await _on(_a, "where")).distance_to(before) < 0.3, true)
			_expect("Éliminé : observe l'autre villageois", await _on(_a, "watching"), _b)
			await _on(_a, "picture", ["elimine"])
	_expect("Résultat partout", await _everywhere("result_seen"), "Le loup a éliminé les villageois !")
	await _again()
	_expect("Éliminés de nouveau debout", await _on(_a, "standing"), true)


func _survive() -> void:
	_g.time_left = 1.5
	await _wait(1.6 + _lag)
	_expect("Fin du temps partout", await _everywhere("result_seen"), "Temps écoulé : les villageois ont survécu !")
	await _again()


func _leavers() -> void:
	var guests := _g.order.filter(func(id: int) -> bool: return id != 1)
	if _wolf != 1: # le villageois invité part d'abord, puis le loup
		guests.erase(_wolf)
		guests.append(_wolf)
	for id: int in guests:
		_order.rpc_id(id, -1, "quit", [])
		while _s.players.has(id):
			await get_tree().process_frame
		await _wait(0.3)
		var last: bool = id == guests[-1]
		_expect("Départ d'un invité : manche terminée", _g.phase == Round.Phase.OVER, last)
	print("info  Résultat affiché : %s" % _g.result)


# --- Gestes exécutables des deux côtés -----------------------------------

func phase_seen() -> int: return _s.game.phase
func wolf_seen() -> int: return _s.game.wolf
func result_seen() -> String: return _s.game.result
func where() -> Vector3: return _s.me.global_position
func watching() -> int: return _s.me.watched.peer if _s.me.watched != null else 0
func standing() -> bool: return not _s.me.is_down()


func ping_seen() -> int: return int(_s.ping_ms)
func holds_something() -> bool: return _s.held_by(_s.me) != null


func hen_holder() -> int:
	var holder := _prop("Poule").holder
	return holder.peer if holder != null else 0


func grab_delay() -> float:
	var from := Time.get_ticks_usec()
	_tap(KEY_E)
	while _s.held_by(_s.me) == null and Time.get_ticks_usec() - from < 2000000:
		await get_tree().process_frame
	return (Time.get_ticks_usec() - from) / 1000.0


func speed_at(at: Vector3) -> float:
	_stand(at, Vector3.FORWARD)
	await _wait(0.3)
	return await run_speed(false)


## Court tout droit ; renvoie la hauteur maximale atteinte.
func run_into(seconds: float, jump: bool) -> float:
	var top := 0.0
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	for frame: int in int(seconds * 60):
		if jump and frame % 20 == 15:
			_tap(KEY_SPACE)
		await get_tree().physics_frame
		top = maxf(top, _s.me.global_position.y)
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	return top


func cross_fence(jump: bool) -> bool:
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	while jump and _s.me.global_position.z > 2.45:
		await get_tree().physics_frame
	if jump:
		_tap(KEY_SPACE)
	await _wait(0.8 if jump else 1.2)
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	await _wait(0.3)
	return true


## Entre par une porte et sort par l'autre.
func cross_cabin(cabin: String) -> bool:
	var place: Transform3D = _s.get_node(cabin).global_transform
	_stand(place * Vector3(-1.1, 0.05, -3.4), Vector3.FORWARD)
	for step: Vector3 in [Vector3(-1.1, 0, 1.2), Vector3(1.1, 0, 1.2), Vector3(1.1, 0, 3.4)]:
		var goal := place * step
		var frames := 0
		_key(KEY_W, true)
		while (goal - _s.me.global_position).slide(Vector3.UP).length() > 0.25 and frames < 240:
			_aim((goal - _s.me.global_position).slide(Vector3.UP).normalized())
			await get_tree().physics_frame
			frames += 1
		_key(KEY_W, false)
		if frames >= 240:
			return false
	return true


var _seen_states: Array = []
var _seen_player: Player
var _seen_step: float = 0.0 ## plus grand déplacement en un pas : une saccade à l'écran
var _seen_at: Vector3


func watch_player(id: int) -> bool:
	_seen_player = _s.players[id]
	_seen_states = []
	_seen_step = -1.0
	return true


func player_watched() -> Array:
	var y := _seen_player.global_position.y
	_seen_player = null
	return [_seen_states, y, _seen_step]


func _physics_process(_delta: float) -> void:
	if _seen_player == null:
		return
	var state := String(_seen_player.anim.state)
	if not _seen_states.has(state):
		_seen_states.append(state)
	var at := _seen_player.global_position
	# Mesuré dès qu'il bouge : avant, le test vient de le téléporter.
	if _seen_step >= 0.0:
		_seen_step = maxf(_seen_step, at.distance_to(_seen_at))
	elif not state.ends_with("Idle") and _seen_states.has("Idle" if not _seen_player.is_wolf else "WolfIdle"):
		_seen_step = 0.0
	_seen_at = at


func _go(from: Vector3, look: Vector3, seconds: float, key: Key = KEY_NONE, after: float = 0.0) -> bool:
	if from != Vector3.ZERO:
		_stand(from, look)
		await _wait(0.4)
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	await _wait(after)
	if key != KEY_NONE:
		_tap(key)
	await _wait(seconds - after)
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	await _wait(0.5)
	return true


func vault_now() -> bool: return await _go(Vector3(9, 0.05, 3.6), Vector3.FORWARD, 0.9)
func slide_now() -> bool: return await _go(Vector3(0, 0.05, 17), Vector3.FORWARD, 1.5, KEY_CTRL, 0.7)
func climb_now() -> bool: return await _go(Vector3(-11, 0.05, -4.8), Vector3.FORWARD, 2.7 if _s.me.is_wolf else 1.9, KEY_SPACE, 0.2)
func leap_now() -> bool: return await _go(Vector3(-11, 2.95, -9), Vector3.BACK, 2.0)


func hp_seen() -> Dictionary:
	var points := {}
	for id: int in _s.game.order:
		if id != _s.game.wolf:
			points[id] = _s.game.hp[id]
	return points


func wolf_down() -> bool:
	return _s.players[_s.game.wolf].is_down()


func strike(look: Vector3) -> bool:
	_aim(look)
	_s.me.intent.strike = true
	return true


## Frappe vers la cible après un délai ; dit si elle était à portée à l'écran.
func strike_after(delay: float, peer: int) -> bool:
	await _wait(delay)
	var to := (_s.players[peer].global_position - _s.me.global_position) * Vector3(1, 0, 1)
	strike(to.normalized())
	return to.length() < _s.game.attack_reach


func dash(seconds: float) -> bool:
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	await _wait(seconds)
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	return true


func hold_f(seconds: float) -> bool:
	_key(KEY_F, true)
	await _wait(seconds)
	_key(KEY_F, false)
	return true


func force_grab(id: int) -> bool:
	_s._request(_s.me, "grab", id)
	return true


# --- Outils de l'hôte ----------------------------------------------------

func _throw_log(thrower: int, victim: int) -> void:
	_put(_prop("Buche"), Vector3(-4, 0.3, 3))
	await _on(thrower, "stand", [Vector3(-5, 0.05, 3), Vector3.RIGHT])
	await _on(victim, "stand", [Vector3(-1.7, 0.05, 3), Vector3.RIGHT])
	for id: int in _g.order:
		if id != thrower and id != victim:
			await _on(id, "stand", [Vector3(3, 0.05, 5.2), Vector3.LEFT])
	await _wait(_lag + 0.4)
	await _on(thrower, "_throw_now")
	await _wait(0.8 + _lag * 0.6)


## Assomme comme le ferait une bûche, sans dépendre d'un lancer réussi.
func _stun_now() -> void:
	_s._last_knock.clear()
	_s.knock(_s.players[_wolf], true, Vector3.RIGHT)


func _near_wolf(offset: Vector3) -> Vector3:
	return _s.players[_wolf].latest_position() + offset


func _meters_near(title: String) -> Vector3:
	return _prop(title).global_position * Vector3(1, 0, 1) + Vector3(-0.8, 0.05, 0)
