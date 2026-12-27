extends Node
## Test automatique du mode solo : les 5 situations, le panneau F1 et l'absence de triche.
## godot --headless --fixed-fps 60 --path . -- --part=solo --check=DOSSIER [--photos]
## (--photos : avec une fenêtre, sans --headless)

var _s: Session
var _bad: int = 0


func _ready() -> void:
	_s = get_parent()
	_run()


func _run() -> void:
	await _wait(0.3)
	await _sandbox()
	await _hunted()
	await _me_wolf()
	await _capture()
	await _spectator()
	await _panel()
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


func _expect(title: String, got: Variant, wanted: Variant) -> void:
	if got != wanted:
		_bad += 1
	print("%s %s : %s%s" % ["ok   " if got == wanted else "ÉCHEC", title, got, "" if got == wanted else " (attendu %s)" % wanted])


## Passe par le vrai bouton du menu.
func _open(kind: Solo.Kind) -> void:
	if _s.solo.active:
		_s.solo.quit()
		_expect("Retour au menu", _s.hud._menu.visible and _s.players.is_empty(), true)
	_press(_s.hud, Solo.TITLES[kind])
	while not _s.running:
		await get_tree().physics_frame
	await _wait(0.3)
	print("--- %s : %d joueurs, loup %d" % [_s.solo.title(), _s.players.size(), _s.game.wolf])


func _press(where: Node, text: String) -> void:
	for button: Node in where.find_children("*", "Button", true, false):
		if (button as Button).text == text:
			(button as Button).pressed.emit()
			return
	_expect("Bouton « %s » trouvé" % text, false, true)


# --- Situations ----------------------------------------------------------

func _sandbox() -> void:
	await _open(Solo.Kind.SANDBOX)
	var bot := _s.players[2]
	var from := bot.global_position
	_expect("Je suis simulé et c'est moi", [_s.me.simulated, _s.me.is_me], [true, true])
	_expect("Le bot est simulé, ce n'est pas moi", [bot.simulated, bot.is_me], [true, false])
	await _photo("bac_a_sable")
	# Vraies touches : prendre la bûche posée devant, viser, lancer sur le bot.
	_s.me.place(Vector3(-3, 0.1, 5.6))
	_s.me.face(Vector3.FORWARD)
	await _wait(0.3)
	_tap(KEY_E)
	await _wait(0.6)
	var held := _s.held_by(_s.me)
	_expect("Objet pris au clavier", held != null and held.lourd, true)
	bot.place(Vector3(-3, 0.1, 2.4))
	from = bot.global_position
	await _wait(0.4)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await _wait(1.0)
	_expect("La charge monte tant qu'on appuie", _s.me.charge > 0.6, true)
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await _wait(0.9)
	_expect("Bot immobile assommé pour %.1f s" % _s.game.stun_left, _s.game.stun_left > 5.0, true)
	await _photo("bac_assomme")
	await _wait(6.5)
	_expect("Pas de chrono", _s.game.time_left, _s.game.duration)
	_expect("Le bot n'a pas marché", bot.global_position.distance_to(from) < 2.0, true)
	_expect("Je cours au clavier (m/s)", snappedf(await _run_speed(), 0.1), _s.settings.run_speed)


func _hunted() -> void:
	await _open(Solo.Kind.HUNTED)
	_expect("Loup et allié sont des bots", [_s.players[2].controller is Bot, _s.players[3].controller is Bot], [true, true])
	var ally_moved := false
	var from := _s.players[3].global_position
	var frames := 0
	while _s.game.hp[1] == 3 and _s.game.phase == Round.Phase.PLAY and frames < 60 * 100:
		await get_tree().physics_frame
		frames += 1
		ally_moved = ally_moved or _s.players[3].global_position.distance_to(from) > 3.0
	_expect("L'allié agit", ally_moved, true)
	_expect("Sans bouger, je me fais frapper (après %.0f s)" % (frames / 60.0), _s.game.hp[1] < 3, true)
	await _photo("chasse")


func _me_wolf() -> void:
	await _open(Solo.Kind.WOLF)
	_expect("Je suis le loup", _s.me.is_wolf, true)
	_expect("Face à deux villageois bots", _s.game.order.size(), 3)
	var villager := _s.players[2]
	# Un bot ne sait rien de ce qu'il n'a pas vu.
	_s.me.place(Vector3(0, 0.1, 19))
	villager.place(Vector3(0, 0.1, 10))
	villager.face(Vector3.FORWARD)
	var bot := villager.controller as Bot
	bot.people.clear()
	bot._pending.clear()
	_expect("Loup dans son dos : pas vu", bot.sees(_s.me.global_position + Vector3.UP, 30.0), false)
	villager.face(Vector3.BACK)
	_expect("Face à lui : vu", bot.sees(_s.me.global_position + Vector3.UP, 30.0), true)
	bot._watch()
	bot._notice()
	_expect("Vu, mais pas encore réagi", bot.people.has(1), false)
	villager.place(Vector3(-13.4, 0.1, -9))
	_s.me.place(Vector3(-15, 0.1, -9))
	villager.face(Vector3.LEFT)
	_expect("Derrière un mur : pas vu", bot.sees(_s.me.global_position + Vector3.UP, 30.0), false)
	# Mon coup part au vrai clic et touche un bot.
	Bot.frozen = true
	_s.me.place(Vector3(-2, 0.1, 1.5))
	_s.me.face(Vector3.RIGHT)
	villager.place(Vector3(-0.7, 0.1, 1.5))
	await _wait(0.4)
	_s.me.intent.strike = true
	await _wait(0.3)
	_expect("Mon coup retire 1 PV au bot", _s.game.hp[2], 2)
	Bot.frozen = false


func _capture() -> void:
	for attempt: int in 8:
		if attempt == 0:
			await _open(Solo.Kind.CAPTURE)
		else:
			_press(_s.game._hud, "Rejouer")
			await _wait(0.3)
		_expect("Loup déjà assommé", _s.game.stun_left > 5.0, true)
		var held := _s.held_by(_s.me)
		_expect("Corde en main", held != null and held.est_corde, true)
		if attempt == 0:
			await _photo("capture")
		_key(KEY_F, true)
		var ally := _s.players[3]
		var story: Array[String] = []
		for step: int in 7:
			await _wait(0.5)
			var bot := ally.controller as Bot
			story.append("%.1f m %s F %s vu corde %s jauge %.1f moi %.1f m" % [ally.global_position.distance_to(_s.players[2].global_position), "tombé" if ally.is_down() else "debout",
				ally.intent.use, bot.people[1].held if bot.people.has(1) else -9, _s.game.capture, _s.me.global_position.distance_to(_s.players[2].global_position)])
		if _s.game.phase != Round.Phase.OVER:
			print("\n".join(story))
		_key(KEY_F, false)
		_expect("Capturé en tenant F avec l'allié", _s.game.result, "Les villageois ont capturé le loup !")


func _spectator() -> void:
	await _open(Solo.Kind.SPECTATOR)
	_expect("Aucun joueur humain", _s.me == null, true)
	var first := _s.solo.viewed
	_mouse(MOUSE_BUTTON_LEFT, true)
	_mouse(MOUSE_BUTTON_LEFT, false)
	await _wait(0.1)
	_expect("Clic : autre bot suivi", _s.solo.viewed != first, true)
	_expect("Sa caméra est à l'écran", get_viewport().get_camera_3d() == _s.players[_s.solo.viewed]._camera, true)
	await _wait(5.0)
	await _photo("spectateur")


# --- Panneau -------------------------------------------------------------

func _panel() -> void:
	await _open(Solo.Kind.SANDBOX)
	var panel: TestPanel = _s.solo.get_node("Panel")
	_tap(KEY_F1)
	await _wait(0.1)
	_expect("F1 ouvre le panneau", panel._box.visible, true)
	await _photo("panneau")
	for change: Array in [[&"run_speed", 6.0], [&"jump_height", 2.0], [&"throw_factor", 1.5], [&"stun_time", 3.0]]:
		panel._sliders[Settings.SLIDERS.find_custom(func(s: Array) -> bool: return s[0] == change[0])].value = change[1]
	_expect("Course réglée à 6 (m/s)", snappedf(await _run_speed(), 0.1), 6.0)
	_s.me.place(Vector3(0, 0.05, 16))
	await _wait(0.3)
	_tap(KEY_SPACE)
	var top := 0.0
	for frame: int in 60:
		await get_tree().physics_frame
		top = maxf(top, _s.me.global_position.y)
	_expect("Saut réglé à 2 m (%.2f)" % top, absf(top - 2.0) < 0.15, true)
	_s.me.velocity = Vector3.ZERO
	_expect("Lancer 1,5 fois plus fort", snappedf(_s.props[0].throw_velocity(Vector3.FORWARD, 1.0, _s.me).length(), 0.1),
		snappedf(11.0 * 0.65 * 1.5, 0.1))
	_s.game._protected = 0.0
	_s.game.try_stun()
	_expect("Assommage réglé à 3 s", _s.game.stun_left > 2.9 and _s.game.stun_left <= 3.0, true)
	# Ralenti : même distance en temps de jeu.
	_press(panel, "Remettre à zéro (joueurs et objets)")
	await _wait(0.3)
	_expect("Remise à zéro : place de départ", _s.me.global_position.distance_to(Vector3(0, 0, 6)) < 0.3, true)
	_expect("  réglages gardés", _s.settings.run_speed, 6.0)
	panel._slow.button_pressed = true
	_expect("Ralenti", [Engine.time_scale, Engine.physics_ticks_per_second], [0.25, 15])
	panel._slow.button_pressed = false
	_expect("Fin du ralenti", [Engine.time_scale, Engine.physics_ticks_per_second], [1.0, 60])
	_press(panel, "Reprendre les réglages enregistrés")
	_expect("Réglages enregistrés repris", _s.settings.run_speed, _s.saved_settings.run_speed)
	# Enregistrement, sur une copie pour ne pas toucher au vrai fichier.
	var real := _s.saved_settings
	_s.saved_settings = real.duplicate()
	_s.saved_settings.resource_path = "res://reglages_essai.tres"
	_s.settings.run_speed = 5.5
	panel._sliders[Settings.SLIDERS.size()].value = 12.0
	panel._springs.button_pressed = false
	await _wait(0.1)
	_press(panel, "Enregistrer mes réglages")
	var read: Settings = ResourceLoader.load("res://reglages_essai.tres", "", ResourceLoader.CACHE_MODE_IGNORE)
	_expect("Fichier relu : course", read.run_speed, 5.5)
	_expect("Fichier relu : raideur de la tête, case des ressorts", [read.head_stiffness, read.secondary_motion], [12.0, false])
	_expect("Case décochée : ressorts coupés", _s.me.anim.motion.on, false)
	_expect("Message affiché", panel._notice.text, "Enregistré dans reglages_essai.tres")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("res://reglages_essai.tres"))
	_s.saved_settings = real
	_s.settings.apply(real.values())
	# Vol : monter, traverser un mur, ne pas rester sous le sol.
	_s.me.place(Vector3(0, 0.05, 6))
	await _wait(0.3)
	_tap(KEY_F3)
	_key(KEY_SPACE, true)
	await _wait(1.0)
	_key(KEY_SPACE, false)
	await _wait(0.5)
	var high := _s.me.global_position.y
	await _wait(0.5)
	_expect("F3 : il vole et reste en l'air (%.1f m)" % high, high > 5.0 and absf(_s.me.global_position.y - high) < 0.1 and _s.me.flying, true)
	_expect("  case cochée", panel._fly.button_pressed, true)
	_key(KEY_CTRL, true)
	await _wait(2.5)
	_key(KEY_CTRL, false)
	_expect("Il traverse le sol (%.1f m)" % _s.me.global_position.y, _s.me.global_position.y < -3.0, true)
	panel._fly.button_pressed = false
	await _wait(1.5)
	_expect("Arrêté sous le sol : reposé dessus (%.2f m)" % _s.me.global_position.y, _s.me.is_on_floor() and _s.me.global_position.y > -0.1 and not _s.me.flying, true)
	# Bots figés.
	_s.solo.quit()
	await _open(Solo.Kind.SPECTATOR)
	await _wait(2.0)
	_tap(KEY_F1)
	panel._freeze.button_pressed = true
	await _wait(0.8)
	var before: Array = _s.players.values().map(func(p: Player) -> Vector3: return p.global_position)
	await _wait(1.0)
	var after: Array = _s.players.values().map(func(p: Player) -> Vector3: return p.global_position)
	_expect("Bots figés", range(3).all(func(k: int) -> bool: return before[k].distance_to(after[k]) < 0.05), true)
	_s.solo.quit()
	await _wait(0.1)
	_expect("Quitter annule le gel et ferme le panneau", [Bot.frozen, panel._box.visible], [false, false])


# --- Petits outils -------------------------------------------------------

func _run_speed() -> float:
	_s.me.place(Vector3(0, 0.05, 17))
	_s.me.face(Vector3.FORWARD)
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	await _wait(0.8)
	var from := _s.me.global_position
	for frame: int in 30:
		await get_tree().physics_frame
	var speed := from.distance_to(_s.me.global_position) / 0.5
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	return speed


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
		await get_tree().create_timer(0.7, true, true).timeout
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
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/solo_%s.png" % [Session.arg("check"), title])
