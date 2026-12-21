class_name Session
extends Node3D
## Partie à deux par ENet. Chacun déplace son personnage ; l'hôte simule les objets et
## décide de tout ce qui les concerne. L'invité envoie des demandes et affiche le résultat.
## Lancement direct : godot --path . -- --host [--lag=100] [--jitter=20]   ou   -- --join=127.0.0.1

const PORT: int = 24567 ## UDP ; --port= pour en changer
const SEND_EVERY: int = 2 ## pas physiques entre deux envois (30 par seconde)
const PUSH_EVERY: float = 50.0 ## ms entre deux poussées envoyées pour un même objet
const REACH: float = 2.4 ## portée du bras, en mètres
const SPAWNS: Array[Vector3] = [Vector3(-3, 0.1, 3), Vector3(-1, 0.1, 3)]

@export var host_skin: Texture2D
@export var guest_skin: Texture2D
@export var player_scene: PackedScene

var lag_ms: float = 0.0 ## latence simulée, par trajet
var jitter_ms: float = 0.0
var ping_ms: float = 0.0
var players: Dictionary[int, Player] = {}
var props: Array[Prop] = []
var me: Player
var target: Prop ## objet visé par le joueur local

var _outbox: Array[Array] = [] ## messages retardés : [échéance, destinataire, méthode, arguments]
var _last_push: Dictionary[int, float] = {}
var _last_knock: Dictionary[int, float] = {}

@onready var hud: Hud = $Hud


static func arg(key: String, fallback: String = "") -> String:
	for text: String in OS.get_cmdline_user_args():
		if text == "--" + key:
			return "1"
		if text.begins_with("--%s=" % key):
			return text.substr(key.length() + 3)
	return fallback


func _ready() -> void:
	for node: Node in $Props.get_children():
		var prop := node as Prop
		prop.id = props.size()
		prop.session = self
		props.append(prop)
	multiplayer.peer_connected.connect(_add_player)
	multiplayer.peer_disconnected.connect(_remove_player)
	multiplayer.connected_to_server.connect(func() -> void: _add_player(multiplayer.get_unique_id()))
	multiplayer.connection_failed.connect(leave.bind("Connexion impossible"))
	multiplayer.server_disconnected.connect(leave.bind("L'hôte a quitté la partie"))
	hud.host_pressed.connect(host)
	hud.join_pressed.connect(join)
	if arg("host") != "":
		host(float(arg("lag", "0")))
	elif arg("join") != "":
		join(arg("join"))
	if arg("check") != "":
		var check: Node = load("res://tools/net_check.gd").new()
		check.name = "Check"
		add_child(check)


func _port() -> int:
	return int(arg("port", str(PORT)))


func is_host() -> bool:
	return multiplayer.is_server()


# --- Connexion -----------------------------------------------------------

func host(lag: float = 0.0) -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(_port(), 1) != OK:
		hud.show_menu("Impossible d'héberger : le port %d est déjà pris" % _port())
		return
	lag_ms = lag
	jitter_ms = float(arg("jitter", "0"))
	multiplayer.multiplayer_peer = peer
	_add_player(1)
	hud.show_game()


func join(address: String) -> void:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, _port()) != OK:
		hud.show_menu("Adresse invalide")
		return
	multiplayer.multiplayer_peer = peer
	hud.show_menu("Connexion à %s..." % address)


func leave(reason: String) -> void:
	for id: int in players.keys():
		_remove_player(id)
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_outbox.clear()
	for prop: Prop in props:
		prop.reset()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.show_menu(reason)


func _add_player(id: int) -> void:
	if players.has(id):
		return
	var player: Player = player_scene.instantiate()
	player.name = str(id)
	player.peer = id
	player.is_local = id == multiplayer.get_unique_id()
	player.skin = host_skin if id == 1 else guest_skin
	$Players.add_child(player)
	player.place(SPAWNS[0 if id == 1 else 1])
	players[id] = player
	if player.is_local:
		me = player
		me.grab_pressed.connect(_on_grab)
		me.rope_pressed.connect(_on_rope)
		me.throw_released.connect(_on_throw)
		me.prop_pushed.connect(_on_push)
		if arg("check") == "":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		hud.show_game()
	elif is_host():
		_set_lag.rpc_id(id, lag_ms, jitter_ms)


func _remove_player(id: int) -> void:
	if not players.has(id):
		return
	for prop: Prop in props:
		if prop.holder == players[id]:
			prop.set_holder(null)
	if players[id] == me:
		me = null
	players[id].queue_free()
	players.erase(id)


# --- Actions du joueur local ---------------------------------------------

func held_by(player: Player) -> Prop:
	for prop: Prop in props:
		if prop.holder == player:
			return prop
	return null


## L'objet le plus en face, à portée de bras.
func find_target(player: Player) -> Prop:
	var best: Prop = null
	var best_score := 0.45
	var chest := player.global_position + Vector3.UP
	for prop: Prop in props:
		var to := prop.global_position - chest
		if prop.holder != null or to.length() > REACH:
			continue
		var flat := (to * Vector3(1, 0, 1)).normalized()
		var ahead := (player.aim() * Vector3(1, 0, 1)).normalized()
		var score := maxf(flat.dot(ahead), flat.dot(player.facing())) - to.length() * 0.15
		if to.length() < 1.1: # à ses pieds : toujours attrapable
			score = maxf(score, 0.5)
		if score > best_score:
			best_score = score
			best = prop
	return best


func _on_grab() -> void:
	if held_by(me) != null:
		_release(Vector3.ZERO, -1.0)
	elif target != null:
		_request("grab", target.id)


func _on_throw(direction: Vector3, power: float) -> void:
	if held_by(me) != null:
		me.play_throw()
		_release(direction, power)


func _release(direction: Vector3, power: float) -> void:
	var prop := held_by(me)
	_request("release", prop.id, direction, power)
	if not is_host():
		prop.predict_release(direction, power)


func _on_rope() -> void:
	_request("rope", target.id if target != null else -1)


func _on_push(prop: Prop, direction: Vector3, speed: float) -> void:
	if is_host():
		prop.pushed(direction, speed, 0.25)
	elif NetBuffer.now() - _last_push.get(prop.id, -INF) >= PUSH_EVERY:
		_last_push[prop.id] = NetBuffer.now()
		_post(1, &"_push", [prop.id, direction, speed])


func _request(action: String, id: int, direction := Vector3.ZERO, power: float = 0.0) -> void:
	if is_host():
		_perform(me, action, id, direction, power)
	else:
		_post(1, &"_ask", [action, id, direction, power])


# --- Décisions de l'hôte -------------------------------------------------

## Les demandes passent ici une par une : la première prise gagne, l'autre est refusée.
func _perform(player: Player, action: String, id: int, direction: Vector3, power: float) -> void:
	var prop: Prop = props[id] if id >= 0 and id < props.size() else null
	match action:
		"grab":
			if prop == null or player.is_down() or held_by(player) != null:
				return
			if prop.holder != null:
				_tell(player, "Déjà pris")
			elif prop.is_linked():
				_tell(player, "Corde nouée : F pour la détacher")
			elif prop.global_position.distance_to(player.global_position + Vector3.UP) < REACH + 1.2: # marge de latence
				prop.set_holder(player)
		"release":
			if prop != null and prop.holder == player and direction.is_finite() and is_finite(power):
				var speed := prop.throw_velocity(direction.normalized(), power, player)
				prop.set_holder(null)
				prop.linear_velocity = speed
		"rope":
			_use_rope(player, prop)


func _use_rope(player: Player, prop: Prop) -> void:
	var held := held_by(player)
	if held == null or not held.est_corde:
		# Mains libres : F détache la corde visée, ou celle de l'objet visé.
		for rope: Prop in props:
			if rope.est_corde and prop != null and (rope == prop or rope.end_a == prop or rope.end_b == prop):
				rope.end_a = null
				rope.end_b = null
				rope.freeze = false
				return
		_tell(player, "Prends d'abord la corde")
	elif prop == null:
		_tell(player, "Rien à attacher ici")
	elif prop == held.end_a:
		held.end_a = null
	elif not prop.attachable:
		_tell(player, "%s : pas attachable" % prop.title)
	elif held.end_a == null:
		held.end_a = prop
	else:
		held.end_b = prop
		held.set_holder(null)


func knock(player: Player, direction: Vector3) -> void:
	var now := NetBuffer.now()
	if now - _last_knock.get(player.peer, -INF) < 2500.0:
		return
	_last_knock[player.peer] = now
	var held := held_by(player)
	if held != null:
		held.set_holder(null)
	if player.is_local:
		player.knock(direction)
	else:
		_post(player.peer, &"_knocked", [direction])


func _tell(player: Player, text: String) -> void:
	if player.is_local:
		hud.flash(text)
	else:
		_post(player.peer, &"_message", [text])


# --- Boucle --------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	_flush_outbox()
	if me == null:
		return
	target = find_target(me)
	var held := held_by(me)
	me.carrying = held != null
	me.loaded = held != null and (held.lourd or (held.est_corde and held.end_a != null and held.end_a.lourd) or _tows_heavy(held))
	if is_host():
		_break_stuck_holds()
	hud.refresh(self, held)
	var frame := Engine.get_physics_frames()
	if frame % SEND_EVERY == 0:
		for id: int in multiplayer.get_peers():
			_post(id, &"_player_state", [NetBuffer.now(), me.net_state()])
			if is_host():
				_post(id, &"_snapshot", _make_snapshot())
	if frame % 30 == 0 and not is_host():
		_post(1, &"_ping", [Time.get_ticks_msec()])


## L'objet tenu est noué à un objet lourd.
func _tows_heavy(held: Prop) -> bool:
	for rope: Prop in props:
		if rope.is_linked() and ((rope.end_a == held and rope.end_b.lourd) or (rope.end_b == held and rope.end_a.lourd)):
			return true
	return false


## Objet coincé derrière un mur ou retenu par une corde : il échappe des mains.
func _break_stuck_holds() -> void:
	for prop: Prop in props:
		if prop.holder != null and prop.global_position.distance_to(prop.holder.hold_point()) > 2.6 + (REACH if prop.linear_velocity.length() > 2.0 else 0.0):
			prop.set_holder(null)


func _make_snapshot() -> Array:
	var moves := PackedFloat32Array()
	var links := PackedInt32Array()
	for prop: Prop in props:
		var at := prop.global_position
		var turn := prop.global_basis.get_rotation_quaternion()
		moves.append_array([at.x, at.y, at.z, turn.x, turn.y, turn.z, turn.w])
		links.append_array([prop.holder.peer if prop.holder != null else 0,
			prop.end_a.id if prop.end_a != null else -1, prop.end_b.id if prop.end_b != null else -1])
	return [NetBuffer.now(), moves, links]


# --- Messages, avec latence simulée --------------------------------------

func _post(id: int, method: StringName, args: Array) -> void:
	if lag_ms <= 0.0:
		_send(id, method, args)
		return
	var due := Time.get_ticks_msec() + lag_ms + randf() * jitter_ms
	if not _outbox.is_empty():
		due = maxf(due, _outbox[-1][0])
	_outbox.append([due, id, method, args])


func _flush_outbox() -> void:
	while not _outbox.is_empty() and _outbox[0][0] <= Time.get_ticks_msec():
		var message: Array = _outbox.pop_front()
		_send(message[1], message[2], message[3])


func _send(id: int, method: StringName, args: Array) -> void:
	if multiplayer.get_peers().has(id):
		callv(&"rpc_id", [id, method] + args)


@rpc("authority", "reliable")
func _set_lag(lag: float, jitter: float) -> void:
	lag_ms = lag
	jitter_ms = jitter


@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _player_state(sent: float, state: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		players[id].buffer.push(sent, state)


@rpc("authority", "unreliable_ordered", "call_remote", 2)
func _snapshot(sent: float, moves: PackedFloat32Array, links: PackedInt32Array) -> void:
	for k: int in props.size():
		var m := k * 7
		var ends: Array[Prop] = [null, null]
		for e: int in 2:
			if links[k * 3 + 1 + e] >= 0:
				ends[e] = props[links[k * 3 + 1 + e]]
		props[k].receive(sent, Vector3(moves[m], moves[m + 1], moves[m + 2]),
			Quaternion(moves[m + 3], moves[m + 4], moves[m + 5], moves[m + 6]).normalized(),
			players.get(links[k * 3]), ends[0], ends[1])


@rpc("any_peer", "reliable")
func _ask(action: String, id: int, direction: Vector3, power: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if is_host() and players.has(sender):
		_perform(players[sender], action, id, direction, power)


@rpc("any_peer", "unreliable")
func _push(id: int, direction: Vector3, speed: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if is_host() and players.has(sender) and id >= 0 and id < props.size() and direction.is_finite() and is_finite(speed) \
			and props[id].global_position.distance_to(players[sender].global_position) < REACH + 1.0:
		props[id].pushed(direction.normalized(), speed, 0.6)


@rpc("authority", "reliable")
func _knocked(direction: Vector3) -> void:
	if me != null:
		me.knock(direction)


@rpc("authority", "reliable")
func _message(text: String) -> void:
	hud.flash(text)


@rpc("any_peer", "unreliable")
func _ping(sent: int) -> void:
	_post(multiplayer.get_remote_sender_id(), &"_pong", [sent])


@rpc("authority", "unreliable")
func _pong(sent: int) -> void:
	var measured := float(Time.get_ticks_msec() - sent)
	ping_ms = measured if ping_ms == 0.0 else lerpf(ping_ms, measured, 0.3)
