extends Node
## Outil de dev : test automatique à deux instances, piloté par l'hôte.
## Hôte :   godot --path . -- --host --check=DOSSIER [--lag=100] [--jitter=20]
## --part=1 : prises et lancers ; --part=2 : chocs, poids, corde, poussée.
## Invité : godot --path . -- --join=127.0.0.1 --check=DOSSIER
## Les ordres du test ne subissent pas la latence simulée ; le jeu, si.

var _s: Session
var _replies: Dictionary[int, Variant] = {}
var _next: int = 0
var _trace: PackedVector3Array = []
var _trace_times: PackedFloat64Array = []
var _watched: Prop
var _folder: String


func _ready() -> void:
	_s = get_parent()
	_folder = Session.arg("check")
	if Session.arg("host") != "":
		_run()


func _physics_process(_delta: float) -> void:
	if _watched != null:
		_trace.append(_watched.global_position)
		_trace_times.append(Time.get_unix_time_from_system())


func _run() -> void:
	while _s.players.size() < 2:
		await get_tree().process_frame
	await _wait(2.5)
	print("=== latence simulée %d ms (+%d de tremblement) par trajet" % [_s.lag_ms, _s.jitter_ms])
	await _compare("Au départ")
	if Session.arg("part", "1") == "1":
		await _race()
		await _throws()
	elif Session.arg("part") == "3":
		for turn: int in 3:
			await _push_test()
			await _check_avatar()
	else:
		await _knocks()
		await _weights()
		await _rope()
		await _push_test()
	await _compare("À la fin")
	await _quit_while_holding()
	get_tree().quit()


# --- Scénarios -----------------------------------------------------------

func _compare(title: String) -> void:
	var waited := 0.0
	while waited < 12.0 and _s.props.any(func(p: Prop) -> bool: return p.linear_velocity.length() > 0.01):
		await _wait(0.25) # laisser tout s'immobiliser
		waited += 0.25
	await _wait(1.0 + _s.lag_ms * 0.003)
	var theirs: Array = await _ask("positions")
	var worst := 0.0
	for k: int in _s.props.size():
		worst = maxf(worst, _s.props[k].global_position.distance_to(theirs[k]))
	print("%s : écart max entre les deux écrans %.1f cm sur %d objets (immobiles après %.1f s)" % [title, worst * 100.0, theirs.size(), waited])


## Les deux joueurs attrapent la poule au même instant réel, puis avec une avance à l'invité.
func _race() -> void:
	var hen := _prop("Poule")
	var wins := {1: 0, 2: 0}
	var broken := 0
	var refused := 0
	for trial: int in 16:
		_put(hen, Vector3(-1, 0.3, 3))
		_stand(Vector3(-2, 0.05, 3), Vector3.RIGHT)
		await _ask("stand", [Vector3(0, 0.05, 3), Vector3.LEFT])
		await _wait(0.45 + _s.lag_ms * 0.003)
		var at := Time.get_unix_time_from_system() + 0.25 + _s.lag_ms * 0.002
		_grab_at(at)
		_ask("grab_at", [at - _s.lag_ms * 0.001 * [0.0, 0.8, 1.2, 2.0][trial % 4] - [0.0, 0.0, 0.05, 0.05][trial % 4]])
		await _wait(0.7 + _s.lag_ms * 0.005)
		var mine := hen.holder.peer if hen.holder != null else 0
		var theirs: Array = await _ask("holders")
		var holding := 0
		for player: Player in _s.players.values():
			holding += int(_s.held_by(player) != null)
		if mine == 0 or theirs[hen.id] != mine or holding != 1 or theirs.count(0) != _s.props.size() - 1:
			broken += 1
		wins[1 if mine == 1 else 2] += 1
		refused += int(await _ask("was_refused"))
		if mine == 1:
			_s._on_grab(_s.me)
		else:
			await _ask("press_grab")
		await _wait(0.2 + _s.lag_ms * 0.003)
	print("Prise simultanée x16 : hôte %d, invité %d, désaccords ou doublons %d, refus affichés chez l'invité %d" % [wins[1], wins[2], broken, refused])


## L'invité puis l'hôte prennent, marchent et lancent ; on compare les trajectoires vues.
func _throws() -> void:
	for title: String in ["Poule", "Buche"]:
		for guest: bool in [true, false]:
			var prop := _prop(title)
			_put(prop, Vector3(-3, 0.3, 3.5))
			var from := Vector3(-4, 0.05, 3.5)
			var aside := Vector3(-5, 0.05, 0)
			_stand(aside if guest else from, Vector3.RIGHT)
			await _ask("stand", [from if guest else aside, Vector3.RIGHT])
			await _wait(0.6 + _s.lag_ms * 0.003)
			await _ask("watch", [prop.id])
			_watch(prop.id)
			if guest:
				await _ask("carry_and_throw")
			else:
				await carry_and_throw()
			await _wait(2.5)
			var theirs: Array = await _ask("trace")
			var mine := trace()
			var shape := _best_shift(mine, theirs)
			print("Lancer %s par %s : %.1f m, écart final %.1f cm | vu par l'invité : %s | par l'hôte : %s | meilleur recalage %d ms, écart moyen %.1f cm" % [
				title, "l'invité" if guest else "l'hôte", mine[1][0].distance_to(mine[1][-1]), mine[1][-1].distance_to(theirs[1][-1]) * 100.0,
				_smoothness(theirs[1]), _smoothness(mine[1]), shape[0], shape[1] * 100.0])
			if guest and title == "Poule":
				_picture("lancer")


func _knocks() -> void:
	var log_prop := _prop("Buche")
	for guest_falls: bool in [true, false]:
		_put(log_prop, Vector3(-4, 0.3, 3.5))
		_put(_prop("Poule"), Vector3(-0.8, 0.3, 3.5))
		var thrower := Vector3(-5, 0.05, 3.5)
		var victim := Vector3(-1.7, 0.05, 3.5)
		_stand(thrower if guest_falls else victim, Vector3.RIGHT)
		await _ask("stand", [victim if guest_falls else thrower, Vector3.RIGHT])
		await _wait(0.6 + _s.lag_ms * 0.003)
		var fell := false
		if guest_falls:
			await _ask("press_grab") # la victime tient la poule
			await _wait(0.3 + _s.lag_ms * 0.003)
			var held_before := _s.held_by(_s.players[_guest()]) != null
			_ask("watch_fall")
			await _throw_now()
			await _wait(0.9 + _s.lag_ms * 0.003)
			_picture("chute")
			await _ask("picture", ["chute"])
			fell = await _ask("fell")
			print("Bûche sur l'invité : tombé %s, tenait la poule %s, l'a lâchée %s, vu couché chez l'hôte %s" % [fell, held_before,
				_s.held_by(_s.players[_guest()]) == null, _s.players[_guest()]._tilt > 0.5])
		else:
			watch_fall()
			await _ask("_throw_now")
			await _wait(1.0 + _s.lag_ms * 0.003)
			print("Bûche sur l'hôte : tombé %s" % self.fell())
		await _wait(2.5)
	# Un objet léger ne renverse pas.
	_put(_prop("Poule"), Vector3(-4, 0.3, 3.5))
	_stand(Vector3(-5, 0.05, 3.5), Vector3.RIGHT)
	await _ask("stand", [Vector3(-1.7, 0.05, 3.5), Vector3.RIGHT])
	await _wait(0.6 + _s.lag_ms * 0.003)
	_ask("watch_fall")
	await _throw_now()
	await _wait(1.0 + _s.lag_ms * 0.003)
	print("Poule sur l'invité : tombé %s (attendu false)" % await _ask("fell"))


func _weights() -> void:
	for title: String in ["", "Poule", "Marmite"]:
		_put(_prop("Marmite"), Vector3(3, 0.3, 4))
		_put(_prop("Buche"), Vector3(3, 0.3, 0))
		_put(_prop("Poule"), Vector3(-3, 1.1, -2.5))
		if title != "":
			_put(_prop(title), Vector3(-5, 0.3, 3.5))
		_stand(Vector3(-5, 0.05, 0), Vector3.RIGHT)
		await _ask("stand", [Vector3(-6, 0.05, 3.5), Vector3.RIGHT])
		await _wait(0.6 + _s.lag_ms * 0.003)
		var speed: float = await _ask("run_speed", [title != ""])
		print("Course en portant %s : %.2f m/s" % ["rien" if title == "" else title, speed])
		await _wait(0.4)


## L'invité relie la bûche et la marmite, puis on tire la bûche.
func _rope() -> void:
	var rope := _prop("Corde")
	var log_prop := _prop("Buche")
	var pot := _prop("Marmite")
	_put(rope, Vector3(-3, 0.2, 3))
	_put(log_prop, Vector3(-2.2, 0.3, 1.6))
	_put(pot, Vector3(-3.6, 0.3, 1.6))
	_stand(Vector3(4, 0.05, 4), Vector3.LEFT)
	await _ask("stand", [Vector3(-3, 0.05, 4), Vector3.FORWARD])
	await _wait(0.8 + _s.lag_ms * 0.003)
	for step: Array in [["_request_as_me", "grab", rope.id], ["_request_as_me", "rope", _prop("Lanterne").id],
			["_request_as_me", "rope", log_prop.id], ["_request_as_me", "rope", pot.id]]:
		await _ask(step[0], [step[1], step[2]])
		await _wait(0.5 + _s.lag_ms * 0.003)
	print("Corde : lanterne refusée %s, reliée bûche-marmite %s, vue reliée chez l'invité %s" % [
		await _ask("was_refused"), rope.end_a == log_prop and rope.end_b == pot, await _ask("linked", [rope.id])])
	# L'hôte tire la bûche au loin : la marmite doit suivre.
	_stand(Vector3(-1.2, 0.05, 2.2), Vector3(-1, 0, -0.6))
	await _wait(0.3)
	_s._request(_s.me, "grab", log_prop.id)
	await _wait(0.5)
	var pot_from := pot.global_position
	_aim(Vector3.RIGHT)
	_key(KEY_D, false)
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	var longest := 0.0
	for frame: int in 180:
		await get_tree().physics_frame
		longest = maxf(longest, log_prop.global_position.distance_to(pot.global_position))
		if frame == 120:
			_picture("corde")
			_ask("picture", ["corde"])
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	print("Corde tirée : marmite déplacée de %.1f m, longueur max %.2f m (limite %.1f), hôte ralenti %s" % [
		pot_from.distance_to(pot.global_position), longest, rope.longueur, _s.me.loaded])
	if _s.held_by(_s.me) != null:
		_s._on_grab(_s.me)
	await _wait(0.5)
	_s._request(_s.me, "rope", pot.id)
	await _wait(0.6 + _s.lag_ms * 0.003)
	print("Corde détachée : %s, objet corde de retour au sol %s" % [not await _ask("linked", [rope.id]), not rope.freeze])


func _push_test() -> void:
	for title: String in ["Poule", "Marmite"]:
		for guest: bool in [false, true]:
			var prop := _prop(title)
			_put(_prop("Buche"), Vector3(4, 0.3, 0))
			_put(_prop("Marmite"), Vector3(3, 0.3, 0))
			_put(prop, Vector3(-3, 0.3, 4))
			var from := Vector3(-4.5, 0.05, 4)
			var aside := Vector3(-5, 0.05, 0)
			_stand(aside if guest else from, Vector3.RIGHT)
			await _ask("stand", [from if guest else aside, Vector3.RIGHT])
			await _wait(0.8 + _s.lag_ms * 0.003)
			var before := prop.global_position
			var speed: float = await _ask("run_speed", [false]) if guest else await run_speed(false)
			await _wait(0.8)
			print("Pousser %s, %s : objet déplacé de %.1f m, coureur à %.1f m/s" % [title, "invité" if guest else "hôte", before.distance_to(prop.global_position), speed])


## L'invité est-il, chez l'hôte, là où il se voit lui-même ?
func _check_avatar() -> void:
	await _wait(0.5 + _s.lag_ms * 0.003)
	var avatar := _s.players[_guest()]
	var own: Array = await _ask("own_state")
	print("Avatar de l'invité : écart %.2f m | vu %s | réel %s | horloge %.0f ms, retenus %d" % [avatar.global_position.distance_to(own[0]),
		avatar.global_position, own, avatar.buffer._offset, avatar.buffer._times.size()])


func own_state() -> Array:
	return [_s.me.global_position, _s.me.is_down(), _s.me._attacking, _s.me.velocity, _s._outbox.size(), Engine.get_frames_per_second()]


func _quit_while_holding() -> void:
	var hen := _prop("Poule")
	_put(hen, Vector3(-1, 0.3, 3))
	await _ask("stand", [Vector3(0, 0.05, 3), Vector3.LEFT])
	await _wait(0.8 + _s.lag_ms * 0.003)
	await _ask("press_grab")
	await _wait(0.6 + _s.lag_ms * 0.003)
	var held := hen.holder != null
	_order.rpc_id(_guest(), -1, "quit", [])
	await _wait(1.5)
	print("Départ de l'invité : tenait la poule %s, rendue libre %s, joueurs restants %d" % [held, hen.holder == null and hen.gravity_scale == 1.0, _s.players.size()])


# --- Gestes exécutables des deux côtés -----------------------------------

func positions() -> Array:
	return _s.props.map(func(p: Prop) -> Vector3: return p.global_position)


func holders() -> Array:
	return _s.props.map(func(p: Prop) -> int: return p.holder.peer if p.holder != null else 0)


func linked(id: int) -> bool:
	return _s.props[id].is_linked()


func stand(at: Vector3, look: Vector3) -> bool:
	_stand(at, look)
	return true


func grab_at(when: float) -> bool:
	_grab_at(when)
	return true


func press_grab() -> bool:
	_tap(KEY_E)
	return true


func _request_as_me(action: String, id: int) -> bool:
	_s._request(_s.me, action, id)
	return true


func was_refused() -> bool:
	var seen := _s.hud._flash_text != ""
	_s.hud._flash_text = ""
	return seen


func watch(id: int) -> bool:
	_watch(id)
	return true


func trace() -> Array:
	_watched = null
	return [_trace_times, _trace]


func carry_and_throw() -> bool:
	_tap(KEY_E)
	await _wait(0.7 + _s.ping_ms * 0.001)
	_key(KEY_W, true)
	await _wait(1.0)
	await _throw_charge(0.8)
	_key(KEY_W, false)
	return true


func _throw_now() -> bool:
	_tap(KEY_E)
	await _wait(0.6 + _s.ping_ms * 0.001)
	_s.me.intent.pitch = -0.12
	await _throw_charge(1.25)
	return true


func watch_fall() -> bool:
	_s.me.set_meta(&"fell", false)
	for frame: int in 300:
		await get_tree().physics_frame
		if _s.me.is_down():
			_s.me.set_meta(&"fell", true)
	return true


func fell() -> bool:
	return _s.me.get_meta(&"fell", false)


func run_speed(take: bool) -> float:
	if take:
		_tap(KEY_E)
		await _wait(0.8 + _s.ping_ms * 0.001)
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	await _wait(0.5)
	var from := _s.me.global_position
	await _wait(0.75)
	var speed := from.distance_to(_s.me.global_position) / 0.75
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	if take:
		_tap(KEY_E)
	return speed


func picture(title: String) -> bool:
	_picture(title)
	return true


func quit() -> bool:
	get_tree().quit()
	return true


# --- Petits outils -------------------------------------------------------

func _guest() -> int:
	return multiplayer.get_peers()[0]


## Demande à l'invité d'exécuter une fonction ci-dessus et attend sa réponse.
func _ask(method: String, args: Array = []) -> Variant:
	return await _ask_to(_guest(), method, args)


func _ask_to(peer: int, method: String, args: Array = []) -> Variant:
	_next += 1
	var id := _next
	_order.rpc_id(peer, id, method, args)
	while not _replies.has(id):
		await get_tree().process_frame
	return _replies[id]


@rpc("authority", "reliable", "call_remote", 5)
func _order(id: int, method: String, args: Array) -> void:
	var result: Variant = await callv(method, args)
	if id >= 0:
		_reply.rpc_id(1, id, result)


@rpc("any_peer", "reliable", "call_remote", 5)
func _reply(id: int, result: Variant) -> void:
	_replies[id] = result


func _prop(title: String) -> Prop:
	return _s.get_node("Props/" + title)


func _put(prop: Prop, at: Vector3) -> void:
	prop.set_holder(null)
	prop._teleport(Transform3D(Basis.IDENTITY, at))


func _stand(at: Vector3, look: Vector3) -> void:
	_s.me.place(at)
	_s.me._model.rotation.y = atan2(look.x, look.z)
	_aim(look)


func _aim(look: Vector3) -> void:
	_s.me.intent.yaw = atan2(-look.x, -look.z)
	_s.me.intent.pitch = -0.2


func _grab_at(when: float) -> void:
	while Time.get_unix_time_from_system() < when:
		await get_tree().process_frame
	_tap(KEY_E)


func _watch(id: int) -> void:
	_trace = []
	_trace_times = []
	_watched = _s.props[id]


func _throw_charge(seconds: float) -> void:
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await _wait(seconds)
	_mouse(MOUSE_BUTTON_RIGHT, false)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	Input.parse_input_event(event)


func _tap(key: Key) -> void:
	_key(key, true)
	_key(key, false)


func _mouse(button: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.position = Vector2(640, 500)
	event.pressed = down
	Input.parse_input_event(event)


func _picture(title: String) -> void:
	await RenderingServer.frame_post_draw
	var who := "hote" if _s.is_host() else "invite"
	get_viewport().get_texture().get_image().save_png("%s/%s_%s_%d.png" % [_folder, title, who, _s.lag_ms])


## Plus grand saut, et reculs brusques : ce que l'œil verrait comme une saccade.
func _smoothness(path: PackedVector3Array) -> String:
	var biggest := 0.0
	var jerks := 0
	for k: int in range(2, path.size()):
		var before := path[k - 1] - path[k - 2]
		var step := path[k] - path[k - 1]
		biggest = maxf(biggest, step.length())
		if before.length() > 0.03 and step.length() > 0.03 and before.normalized().dot(step.normalized()) < -0.3:
			jerks += 1
	return "pas max %.0f cm, reculs %d" % [biggest * 100.0, jerks]


## Décalage de temps qui superpose au mieux les deux trajectoires [ms, écart moyen en m].
func _best_shift(mine: Array, theirs: Array) -> Array:
	var best := [0, INF]
	for shift: int in range(-400, 601, 20):
		var total := 0.0
		var count := 0
		var k := 0
		for i: int in range(0, theirs[0].size(), 2):
			var at: float = theirs[0][i] - shift / 1000.0
			while k < mine[0].size() - 1 and mine[0][k] < at:
				k += 1
			total += mine[1][k].distance_to(theirs[1][i])
			count += 1
		if total / count < best[1]:
			best = [shift, total / count]
	return best
