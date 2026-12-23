class_name Solo
extends Node
## Test solo : une partie sans réseau, dans une seule fenêtre, avec des bots.
## Lancement direct : godot --path . -- --solo=1 [--level=0]   (numéro dans TITLES) [--joueurs=7]

enum Kind { SANDBOX, HUNTED, WOLF, CAPTURE, SPECTATOR }

const TITLES: Array[String] = ["Bac à sable", "Un loup me chasse", "Je suis le loup", "Capture", "Bots seuls (spectateur)"]
const LEVELS: Array[String] = ["facile", "normal"]
const ME: int = 1

@export var levels: Array[Resource] = [] ## BotProfile, dans l'ordre de LEVELS

var active: bool = false
var kind: Kind
var level: int = 1
var crowd: int = 3 ## joueurs en tout, loup compris ; ni au bac à sable ni à la capture
var viewed: int = 0 ## bot suivi par le spectateur

var _course: Course

@onready var _session: Session = get_parent()
@onready var _yard: YardMap = $"../YardMap"


func title() -> String:
	return "%s, bots : %s" % [TITLES[kind], LEVELS[level]]


func start(new_kind: Kind, new_level: int, new_crowd: int = 0) -> void:
	kind = new_kind
	if new_crowd > 0:
		crowd = clampi(new_crowd, 3, Session.MAX_PLAYERS)
	level = clampi(new_level, 0, levels.size() - 1)
	await _yard.prepare()
	restart()


## Remet tout le monde et tous les objets en place. Les réglages en cours sont gardés.
func restart() -> void:
	_session.clear()
	_show_course(kind == Kind.SANDBOX)
	active = true
	_session.running = true
	_session.hud.show_game()
	var wolf := 2
	match kind:
		Kind.SANDBOX:
			_add_me()
			_add_bot(2).still = true
		Kind.HUNTED, Kind.CAPTURE:
			_add_me()
			_add_villagers(3, crowd - 2 if kind == Kind.HUNTED else 1)
			_add_bot(2)
		Kind.WOLF:
			_add_me()
			_add_villagers(2, crowd - 1)
			wolf = ME
		Kind.SPECTATOR:
			_add_villagers(3, crowd - 1)
			_add_bot(2)
	_session.game.start(wolf)
	match kind:
		Kind.SANDBOX: _set_sandbox()
		Kind.CAPTURE: _set_capture()
		Kind.SPECTATOR: _view(wolf)


func quit() -> void:
	active = false
	_show_course(false)
	_session.leave("")


## Le parcours, derrière le mur sud, n'existe que dans le bac à sable.
func _show_course(on: bool) -> void:
	if not _session.has_node("Cour/MurSud"):
		return # la carte du village n'a pas de parcours
	if on and _course == null:
		_course = Course.new()
		_session.add_child(_course)
	elif not on and _course != null:
		_course.queue_free()
		_course = null
	_session.get_node("Cour/MurSud").visible = not on
	for path: String in ["Cour/MurSudShape", "Enceinte/Sud"]:
		(_session.get_node(path) as CollisionShape3D).disabled = on


func _add_me() -> void:
	_session.spawn(ME, Keyboard.new())


func _add_bot(id: int) -> Bot:
	var bot := Bot.new()
	bot.profile = levels[level]
	bot.session = _session
	bot.yard = _yard
	_session.spawn(id, bot)
	return bot


## Un sur deux préfère la corde.
func _add_villagers(first: int, count: int) -> void:
	for k: int in count:
		_add_bot(first + k).prefers_rope = k % 2 == 1


## Le bot immobile est un loup : on peut le viser et l'assommer autant qu'on veut.
func _set_sandbox() -> void:
	_session.game.endless = true
	_put_player(ME, Vector3(0, 0.1, 6), Vector3.FORWARD)
	_put_player(2, Vector3(0, 0.1, 0), Vector3.BACK)
	var x := -3.0
	for prop: Prop in _session.props:
		prop.put(Vector3(x, 0.35, 4.6))
		x += 1.0


func _set_capture() -> void:
	_put_player(2, Vector3(0, 0.1, 2), Vector3.BACK)
	_put_player(ME, Vector3(-0.8, 0.1, 2.9), Vector3(1, 0, -1))
	_put_player(3, Vector3(1.4, 0.1, 3.4), Vector3(-1, 0, -1))
	for prop: Prop in _session.props:
		if prop.est_corde:
			prop.put(Vector3(-0.4, 1.2, 2.6))
			prop.set_holder(_session.players[ME])
	_session.knock(_session.players[2], true, Vector3.FORWARD * 0.1)


func _put_player(id: int, at: Vector3, toward: Vector3) -> void:
	_session.players[id].place(at)
	_session.players[id].face(toward)


# --- Spectateur ----------------------------------------------------------

func _view(id: int) -> void:
	viewed = id
	_session.players[id].show_view()


func view_next() -> void:
	var ids := _session.players.keys()
	for k: int in ids.size():
		var id: int = ids[(ids.find(viewed) + 1 + k) % ids.size()]
		if not _session.players[id].dead:
			_view(id)
			return


func _physics_process(_delta: float) -> void:
	if active and _session.me == null and _session.players.has(viewed) and _session.players[viewed].dead:
		view_next()


func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if active and _session.me == null and click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		view_next()
