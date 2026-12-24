class_name Round
extends Node
## Règles de la poursuite. L'hôte décide de tout et diffuse l'état complet 10 fois par
## seconde ; chaque écran l'applique tel quel, donc un message perdu n'a pas de conséquence.

enum Phase { LOBBY, PLAY, OVER }

@export_group("Manche")
@export var duration: float = 150.0 ## s
@export var villager_hp: int = 3
@export_group("Loup")
@export var wolf_tint: Color = Color(1.0, 0.32, 0.28)
@export var attack_damage: int = 1
@export var attack_reach: float = 1.8 ## m
@export var attack_half_angle: float = 65.0 ## degrés de part et d'autre de la visée
@export var attack_delay: float = 1.0 ## s entre deux coups
@export var attack_slow: float = 0.55 ## vitesse du loup pendant le geste
@export var hurt_push: float = 4.0 ## m/s, élan donné au villageois touché
@export_group("Répit")
@export var respite_time: float = 3.0 ## s sans pouvoir être refrappé après un coup
@export var respite_speed: float = 1.3 ## multiplie la vitesse pendant ce temps ; le loup court à 1,15
@export_group("Assommer")
@export var stun_protection: float = 2.0 ## s après le réveil
@export_group("Capture")
@export var capture_time: float = 2.0
@export var capture_radius: float = 2.2
@export_group("Rondes")
@export var patrols: int = 2 ## par villageois ; seulement sur la carte générée
@export var work_time: float = 8.0 ## s à chaque étape
@export_group("Départs")
@export var wolf_start: Vector3 = Vector3(0, 0.1, -17)
@export var villager_starts: Array[Vector3] = [Vector3(-3, 0.1, 17), Vector3(4, 0.1, 17), Vector3(0.5, 0.1, 17), Vector3(-1.5, 0.1, 16), Vector3(2.5, 0.1, 16), Vector3(6, 0.1, 17)]
@export var skins: Array[Texture2D] = []

# État diffusé
var phase: Phase = Phase.LOBBY
var number: int = 0 ## numéro de manche ; un changement replace tout le monde
var time_left: float = 0.0
var result: String = ""
var capture: float = 0.0 ## 0-1
var stun_left: float = 0.0
var wolf: int = 0 ## identifiant réseau du loup, 0 au salon
var order: Array[int] = [] ## joueurs par ordre d'arrivée
var hp: Dictionary[int, int] = {}
var respite: Dictionary[int, float] = {} ## s de répit restantes des villageois touchés
var bodies: Dictionary[int, int] = {} ## corps de chacun, tiré par l'hôte, gardé toute la partie

var patrol: Patrol ## les rondes, ou rien si la carte n'a pas de lieux de travail
var endless: bool = false ## bac à sable : ni chrono ni fin

var session: Session

var _shown_number: int = 0
var _shown_phase: int = -1
var _protected: float = 0.0
var _last_attack: float = -INF
var _history: Dictionary[int, Array] = {} ## [instant, position] récents, chez l'hôte

@onready var _hud: RoundHud = $RoundHud


func _ready() -> void:
	session = get_parent()
	_hud.start_pressed.connect(start)
	_hud.replay_pressed.connect(func() -> void:
		if session.solo.active:
			session.solo.restart()
		else:
			back_to_lobby())
	_hud.quit_pressed.connect(func() -> void: session.solo.quit())


func reset() -> void:
	phase = Phase.LOBBY
	endless = false
	patrol = null
	number = 0
	_shown_number = 0
	_shown_phase = -1
	wolf = 0
	order.clear()
	hp.clear()
	respite.clear()
	_history.clear()
	capture = 0.0
	stun_left = 0.0
	_hud.visible = false


func is_wolf(player: Player) -> bool:
	return player != null and wolf != 0 and player.peer == wolf


func is_dead(player: Player) -> bool:
	return phase != Phase.LOBBY and not is_wolf(player) and hp.get(player.peer, 1) <= 0


# --- Déroulement (hôte) --------------------------------------------------

func player_joined(id: int) -> void:
	order.append(id)
	hp[id] = villager_hp
	if not bodies.has(id):
		bodies[id] = randi() % Player.BODIES.size()


func player_left(id: int) -> void:
	order.erase(id)
	bodies.erase(id)
	hp.erase(id)
	respite.erase(id)
	_history.erase(id)
	if phase == Phase.PLAY:
		if id == wolf:
			_finish("Partie interrompue : le loup est parti")
		else:
			_check_eliminated()


func start(wolf_peer: int) -> void:
	if not session.is_host() or phase != Phase.LOBBY or not session.loading.is_empty() or order.size() < 2 or not order.has(wolf_peer):
		return
	for prop: Prop in session.props:
		prop.reset()
	wolf = wolf_peer
	for id: int in order:
		hp[id] = villager_hp
	respite.clear()
	number += 1
	time_left = duration if session.map == null else session.map.settings.day_length
	patrol = null if session.map == null else Patrol.new(session.map)
	if patrol != null:
		patrol.draw(patrols * (order.size() - 1))
		patrol.share(_villagers_left())
	result = ""
	capture = 0.0
	stun_left = 0.0
	_protected = 0.0
	_last_attack = -INF
	_history.clear()
	phase = Phase.PLAY
	session.set_open(false)
	_broadcast()


func back_to_lobby() -> void:
	if session.is_host() and phase == Phase.OVER:
		phase = Phase.LOBBY
		wolf = 0
		for id: int in order:
			hp[id] = villager_hp
		session.set_open(true)
		_broadcast()


func _finish(text: String) -> void:
	phase = Phase.OVER
	result = text
	capture = 0.0
	stun_left = 0.0
	_broadcast()


func _physics_process(delta: float) -> void:
	if not session.running:
		return
	if phase == Phase.PLAY:
		if not endless:
			time_left = maxf(time_left - delta, 0.0)
		stun_left = maxf(stun_left - delta, 0.0)
		for id: int in respite.keys():
			respite[id] = maxf(respite[id] - delta, 0.0)
	for player: Player in session.players.values():
		if player.simulated:
			var at_work := can_work(player) and not can_capture(player) and player.intent.direction == Vector3.ZERO
			player.capturing = player.intent.use and (at_work or can_capture(player))
			player.task = patrol.deed(patrol.trips[player.peer], patrol.trips[player.peer].step)[1] if at_work and player.intent.use else &""
			if at_work:
				player.task_at = patrol.middle(patrol.trips[player.peer])
	if session.is_host():
		if phase == Phase.PLAY:
			_record()
			_referee(delta)
		if Engine.get_physics_frames() % 6 == 0:
			_broadcast()
	_hud.refresh(self)


func _referee(delta: float) -> void:
	_protected = maxf(_protected - delta, 0.0)
	var holding := 0
	var with_rope := 0
	for id: int in order:
		var player := session.players[id]
		if can_capture(player) and player.latest_capturing():
			holding += 1
			var held := session.held_by(player)
			with_rope += int(held != null and held.est_corde)
	if holding >= 2 and with_rope >= 1:
		capture += delta / capture_time
		if capture >= 1.0:
			_finish("Les villageois ont capturé le loup !")
	else:
		capture = 0.0
	if phase == Phase.PLAY and patrol != null:
		_run_patrols(delta)
	if phase == Phase.PLAY and time_left <= 0.0:
		_finish("Temps écoulé : les villageois ont survécu !" if patrol == null else "La nuit tombe avant la fin des rondes : le loup a gagné !")


func _run_patrols(delta: float) -> void:
	for id: int in patrol.trips.keys():
		if session.players.has(id) and can_work(session.players[id]) and not can_capture(session.players[id]) and session.players[id].latest_capturing():
			patrol.work(id, delta / work_time)
	patrol.share(_villagers_left())
	if patrol.is_finished():
		if endless:
			patrol.draw(patrol.total)
		else:
			_finish("Toutes les rondes sont faites : les villageois ont gagné !")


func _villagers_left() -> Array[int]:
	return order.filter(func(id: int) -> bool: return id != wolf and hp[id] > 0)


func _check_eliminated() -> void:
	for id: int in order:
		if id != wolf and hp[id] > 0:
			return
	_finish("Le loup a éliminé les villageois !")


## Touché à l'instant : il ne peut pas être refrappé et court plus vite.
func in_respite(id: int) -> bool:
	return phase == Phase.PLAY and respite.get(id, 0.0) > 0.0


## Villageois debout, à portée du loup assommé.
func can_capture(player: Player) -> bool:
	if phase != Phase.PLAY or stun_left <= 0.0 or is_wolf(player) or is_dead(player) or player.is_down() or not session.players.has(wolf):
		return false
	var to := player.latest_position() - session.players[wolf].latest_position()
	return to.length() <= capture_radius


## Villageois les mains vides, sur le lieu de son étape.
func can_work(player: Player) -> bool:
	return phase == Phase.PLAY and patrol != null and not is_wolf(player) and not is_dead(player) and not player.is_down() \
		and patrol.is_there(player.peer, player.latest_position()) and session.held_by(player) == null


# --- Assommer (hôte) -----------------------------------------------------

## Vrai si l'objet lourd assomme bien le loup.
func try_stun() -> bool:
	if phase != Phase.PLAY or stun_left > 0.0 or _protected > 0.0:
		return false
	stun_left = session.settings.stun_time
	_protected = stun_left + stun_protection
	_broadcast()
	return true


# --- Coups ---------------------------------------------------------------

## Un loup simulé ici vient de frapper.
func attack(aim: Vector3, attacker: Player) -> void:
	if session.is_host():
		_strike(attacker, aim, 0.0)
	else:
		session.post(self, 1, &"_ask_strike", [aim, session.ping_ms])


@rpc("any_peer", "reliable")
func _ask_strike(aim: Vector3, ping: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	if session.is_host() and session.players.has(sender) and aim.is_finite() and is_finite(ping):
		_strike(session.players[sender], aim, clampf(ping, 0.0, 500.0))


## Le loup voit les autres en retard : on compare à l'endroit où il les voyait.
func _strike(attacker: Player, aim: Vector3, ping: float) -> void:
	var now := NetBuffer.now()
	if phase != Phase.PLAY or not is_wolf(attacker) or stun_left > 0.0 or now - _last_attack < attack_delay * 1000.0 - 150.0:
		return
	_last_attack = now
	var from := attacker.latest_position()
	var ahead := (aim * Vector3(1, 0, 1)).normalized()
	var victim: Player = null
	var nearest := attack_reach + 0.2
	for id: int in order:
		if id == wolf or hp[id] <= 0 or in_respite(id):
			continue
		# Entre deux personnages simulés ici, rien n'est vu en retard.
		var late := 0.0 if attacker.simulated and session.players[id].simulated else ping + NetBuffer.DELAY
		var to := _position_at(id, now - late) - from
		var flat := to * Vector3(1, 0, 1)
		var in_front := flat.length() < 0.5 or rad_to_deg(flat.angle_to(ahead)) <= attack_half_angle
		if flat.length() < nearest and absf(to.y) < 1.3 and in_front and not _wall_between(from, from + to):
			nearest = flat.length()
			victim = session.players[id]
	if victim == null:
		return
	hp[victim.peer] = maxi(hp[victim.peer] - attack_damage, 0)
	if hp[victim.peer] > 0:
		respite[victim.peer] = respite_time
	var push := ((_position_at(victim.peer, now) - from) * Vector3(1, 0, 1)).normalized() * hurt_push
	if victim.simulated:
		victim.hurt(push)
	else:
		session.post(self, victim.peer, &"_hurt", [push])
	if hp[victim.peer] == 0:
		var held := session.held_by(victim)
		if held != null:
			held.set_holder(null)
		_check_eliminated()
	_broadcast()


@rpc("authority", "reliable")
func _hurt(push: Vector3) -> void:
	if session.me != null:
		session.me.hurt(push)


func _record() -> void:
	for id: int in order:
		var past: Array = _history.get_or_add(id, [])
		past.append([NetBuffer.now(), session.players[id].latest_position()])
		if past.size() > 60:
			past.pop_front()


func _position_at(id: int, when: float) -> Vector3:
	var past: Array = _history.get(id, [])
	for k: int in range(past.size() - 1, -1, -1):
		if past[k][0] <= when:
			return past[k][1]
	return past[0][1] if not past.is_empty() else session.players[id].global_position


## À hauteur de poitrine : les murs arrêtent les coups, pas les clôtures.
func _wall_between(a: Vector3, b: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(a + Vector3.UP * 1.2, b + Vector3.UP * 1.2, 1)
	return not session.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


# --- Diffusion -----------------------------------------------------------

func _broadcast() -> void:
	var points := PackedInt32Array()
	var worn := PackedInt32Array()
	var rests := PackedFloat32Array()
	for id: int in order:
		points.append(hp[id])
		worn.append(bodies[id])
		rests.append(respite.get(id, 0.0))
	var state := [phase, number, time_left, result, capture, stun_left, wolf, PackedInt32Array(order), points, worn, rests, patrol.pack() if patrol != null else []]
	for id: int in multiplayer.get_peers():
		session.post(self, id, &"_sync", state)
	_apply()


@rpc("authority", "unreliable_ordered", "call_remote", 3)
func _sync(new_phase: int, new_number: int, left: float, text: String, progress: float, stun: float,
		wolf_peer: int, peers: PackedInt32Array, points: PackedInt32Array, worn: PackedInt32Array, rests: PackedFloat32Array, rounds: Array) -> void:
	phase = new_phase as Phase
	number = new_number
	time_left = left
	result = text
	capture = progress
	stun_left = stun
	wolf = wolf_peer
	order.assign(peers)
	if rounds.is_empty() or session.map == null:
		patrol = null
	else:
		if patrol == null:
			patrol = Patrol.new(session.map)
		patrol.unpack(rounds)
	hp.clear()
	bodies.clear()
	for k: int in peers.size():
		hp[peers[k]] = points[k]
		respite[peers[k]] = rests[k]
		bodies[peers[k]] = clampi(worn[k], 0, Player.BODIES.size() - 1)
	_apply()


## Met les personnages et l'écran en accord avec l'état.
func _apply() -> void:
	if not session.running:
		return
	var fresh := number != _shown_number
	if fresh:
		_shown_number = number
		for prop: Prop in session.props:
			prop.forget()
	for k: int in order.size():
		var player: Player = session.players.get(order[k])
		if player == null:
			continue
		player.set_body(Player.WOLF_BODY if is_wolf(player) else bodies[order[k]])
		player.dress(skins[k % skins.size()] if is_wolf(player) else null, wolf_tint if is_wolf(player) else Color.WHITE)
		player.is_wolf = is_wolf(player)
		player.speed_factor = session.settings.wolf_speed if player.is_wolf else (respite_speed if in_respite(player.peer) else 1.0)
		player.glows = in_respite(player.peer)
		player.attack_slow = attack_slow
		player.attack_delay = attack_delay
		player.set_hp(hp[order[k]], fresh)
		player.set_dead(is_dead(player))
	if fresh and number > 0:
		for player: Player in session.players.values():
			if player.simulated:
				player.revive()
				player.place(_start_of(player.peer))
				player.face(-player.global_position) # vers le centre de la cour
	if phase != _shown_phase:
		_shown_phase = phase
		if Session.arg("check") == "":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if phase == Phase.PLAY else Input.MOUSE_MODE_VISIBLE


func _start_of(id: int) -> Vector3:
	if id == wolf:
		return wolf_start
	var villagers := order.filter(func(other: int) -> bool: return other != wolf)
	return villager_starts[villagers.find(id) % villager_starts.size()]
