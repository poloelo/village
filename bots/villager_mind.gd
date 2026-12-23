class_name VillagerMind
extends RefCounted
## Villageois : fuit, s'arme, lance sur le loup, puis vient à la capture avec la corde.

var b: Bot
var _stun_seen: float = -1.0
var _flee_goal := Vector3.INF
var _next_flee: float = 0.0
var _next_glance: float = 0.0
var _glance_until: float = 0.0
var _next_grab: float = 0.0
var _tries: int = 0
var _refused: Dictionary[int, float] = {} ## objets impossibles à prendre, oubliés un moment
var _armed_since: float = 0.0


func _init(bot: Bot) -> void:
	b = bot


func decide() -> void:
	var game := b.session.game
	var intent := b.player.intent
	var held := b.session.held_by(b.player)
	var wolf: Bot.Sight = b.people.get(game.wolf)
	intent.use = false
	# « Le loup est assommé » s'affiche chez tout le monde : il lui faut le temps de le lire.
	if game.stun_left <= 0.0:
		_stun_seen = -1.0
	elif _stun_seen < 0.0:
		_stun_seen = b.now + b.profile.reaction_max
	var stunned := _stun_seen >= 0.0 and b.now >= _stun_seen
	if b.player.charge >= 0.0 and held != null and wolf != null and not stunned:
		_aim(held, wolf)
		return
	intent.charge = false
	if stunned and _ally() != 0:
		_capture(held, wolf)
		return
	var danger := wolf != null and b.now - wolf.time < 4.0 and not stunned
	var distance := b.flat_distance(wolf.guess(b.now)) if danger else INF
	if danger and b.is_high() and wolf.at.y < 0.6:
		_stay_high(wolf) # il est en bas : le toit protège tant qu'il ne grimpe pas
		return
	if danger and held != null and held.lourd and distance < 10.0:
		_aim(held, wolf)
	elif danger and distance < _safe_distance(wolf) and (held == null or not held.lourd):
		var weapon := _nearest(false) if held == null else null
		if weapon != null and b.flat_distance(b.things[weapon.id].at) < distance * 0.6:
			_fetch(weapon)
		else:
			_flee(wolf)
	else:
		_prepare(held)


# --- Fuir ----------------------------------------------------------------

## Sur un toit, le loup en bas : il s'écarte du bord où le loup va grimper et le surveille.
func _stay_high(wolf: Bot.Sight) -> void:
	var me := b.player.global_position
	var away := (me - wolf.at) * Vector3(1, 0, 1)
	var spot := b.yard.nearest_roof(me)
	spot += away.normalized() * 1.2
	if b.flat_distance(spot) > 0.6:
		b.go_to(spot, false)
	b.look_at_point(wolf.guess(b.now) + Vector3.UP)
	_flee_goal = Vector3.INF


## Un loup occupé ailleurs laisse le temps de s'équiper.
func _safe_distance(wolf: Bot.Sight) -> float:
	var to_me := (b.player.global_position - wolf.at) * Vector3(1, 0, 1)
	var flat := wolf.velocity * Vector3(1, 0, 1)
	return 14.0 if flat.length() > 1.0 and flat.angle_to(to_me) < deg_to_rad(35.0) else 8.0


func _flee(wolf: Bot.Sight) -> void:
	var me := b.player.global_position
	var threat := wolf.guess(b.now)
	if b.now >= _next_flee or b.blocked or b.flat_distance(_flee_goal) < 1.5:
		_next_flee = b.now + randf_range(0.5, 0.9)
		b.blocked = false
		var best := -INF
		var chosen := me
		for spot: Vector3 in b.yard.points:
			var mine := b.flat_distance(spot)
			var is_roof := b.yard.is_roof(spot)
			if mine < (1.5 if is_roof and not b.is_high() else 4.0) or mine > 24.0:
				continue
			if is_roof and (b.player.loaded or b.is_high() or threat.distance_to(me) < 4.0):
				continue # pas le temps de grimper, ou les mains prises
			var score := threat.distance_to(spot) - mine * 0.6 + randf() * 2.0
			score -= maxf((spot - me).normalized().dot((threat - me).normalized()), 0.0) * 22.0
			if not b.yard.clear(threat + Bot.EYE, spot + Vector3.UP):
				score += 6.0 # hors de vue du loup
			if is_roof:
				score += 5.0 # le loup y grimpe lentement
			if spot == _flee_goal:
				score += 3.0
			if score > best:
				best = score
				chosen = spot
		_flee_goal = chosen
	b.go_to(_flee_goal, true)
	# Coup d'œil en arrière de temps en temps.
	if b.now >= _next_glance:
		_glance_until = b.now + 0.7
		_next_glance = b.now + randf_range(1.6, 2.4)
	if b.now < _glance_until:
		b.look_at_point(threat + Vector3.UP * 1.2)


# --- S'équiper -----------------------------------------------------------

func _prepare(held: Prop) -> void:
	var game := b.session.game
	if game.patrol != null and game.patrol.trips.has(b.player.peer):
		_patrol(held)
		return
	if held == null:
		var wanted := _nearest(_wants_rope())
		if wanted != null:
			_fetch(wanted)
		else:
			b.search()
		_armed_since = b.now
		return
	var ally: Bot.Sight = b.people.get(_ally())
	if held.est_corde and _ally() == 0:
		b.player.intent.grab = true # seul, la corde ne sert plus : il la pose
	elif ally != null and b.now - _armed_since > (1.0 if held.est_corde else 5.0) and b.flat_distance(ally.at) > 7.0 and not b.blocked:
		b.go_to(ally.at, true) # reste assez près de l'autre pour capturer à deux
	elif ally == null and held.est_corde:
		b.search()
	else:
		b.blocked = false
		b.scan()


## Sa ronde d'abord : il lâche ce qu'il tient, va sur place et travaille en surveillant autour de lui.
func _patrol(held: Prop) -> void:
	var game := b.session.game
	b.blocked = false
	if held != null:
		b.player.intent.grab = true
	elif game.can_work(b.player):
		b.player.intent.use = true
		b.scan()
	else:
		b.go_to(game.patrol.front(game.patrol.trips[b.player.peer]), true)


## La corde si un autre est déjà armé ; un objet lourd si quelqu'un a déjà la corde.
func _wants_rope() -> bool:
	if _ally() == 0 or _held_by_ally(func(prop: Prop) -> bool: return prop.est_corde):
		return false
	return b.prefers_rope or _held_by_ally(func(prop: Prop) -> bool: return prop.lourd)


func _nearest(rope: bool) -> Prop:
	var best: Prop = null
	var nearest := INF
	for id: int in b.things:
		var prop := b.session.props[id]
		var sight := b.things[id]
		if (prop.est_corde if rope else prop.lourd) and sight.holder == 0 and b.now > _refused.get(id, -1.0) \
				and b.flat_distance(sight.at) < nearest:
			nearest = b.flat_distance(sight.at)
			best = prop
	return best


func _fetch(prop: Prop) -> void:
	var at := b.things[prop.id].at
	b.ignored_prop = prop
	if b.flat_distance(at) > 1.2:
		b.go_to(at, true)
	if b.flat_distance(at) < 3.0:
		b.look_at_point(at)
	if b.blocked:
		b.blocked = false
		_refused[prop.id] = b.now + 8.0
	if b.player.target == prop and b.flat_distance(at) < 1.9 and b.now >= _next_grab:
		b.player.intent.grab = true
		_next_grab = b.now + 0.5
		_tries += 1
		if _tries > 5:
			_tries = 0
			_refused[prop.id] = b.now + 8.0


# --- Lancer --------------------------------------------------------------

## Fait face, arme en gardant le bouton appuyé, et lâche quand le tir paraît bon.
func _aim(held: Prop, wolf: Bot.Sight) -> void:
	_tries = 0
	var intent := b.player.intent
	var fresh := b.is_fresh(wolf)
	var spot := wolf.guess(b.now)
	var distance := b.flat_distance(spot)
	intent.charge = intent.charge or (fresh and distance < 9.0)
	var from := b.player.global_position + Vector3.UP * 1.6 # l'objet part de l'épaule
	var flat := (spot - from) * Vector3(1, 0, 1)
	var best := INF
	var good := 0.0
	var lead := flat
	for k: int in 20: # l'arc qui passe à hauteur de poitrine, senti par l'habitude
		var pitch := -0.35 + k * 0.05
		var speed := held.throw_velocity(flat.normalized() * cos(pitch) + Vector3.UP * sin(pitch), maxf(b.player.charge, 0.0), b.player)
		var time := maxf(flat.length() - 0.3, 0.1) / maxf((speed * Vector3(1, 0, 1)).length(), 0.1)
		var miss := absf(from.y + speed.y * time - 4.9 * time * time - 1.0)
		if miss < best:
			best = miss
			good = pitch
			lead = flat + wolf.velocity * Vector3(1, 0, 1) * time * 0.4
	b.look_at_point(b.player.global_position + Bot.EYE + lead.normalized() * 5.0 + Vector3.UP * tan(good) * 5.0)
	if b.player.charge < 0.0:
		return
	# Collé au loup, l'objet n'a pas l'élan pour l'assommer : il recule d'abord.
	if fresh and distance < 1.9:
		b.go_to(b.player.global_position - flat.normalized() * 3.0, true)
	var good_shot := fresh and best < 0.45 and b.player.charge > 0.55 and distance > 1.7 and distance < 4.0
	if good_shot and b.off_target(b.player.global_position + lead) < 12.0 and not _ally_in_the_way(lead):
		intent.charge = false # relâche : c'est parti
	elif not fresh and b.now - wolf.time > 2.5:
		intent.charge = false # un bouton appuyé finit par se relâcher


func _ally_in_the_way(flat: Vector3) -> bool:
	return _allies().any(func(id: int) -> bool:
		var ally: Bot.Sight = b.people.get(id)
		if ally == null or not b.is_fresh(ally):
			return false
		var to := (ally.at - b.player.global_position) * Vector3(1, 0, 1)
		return to.length() < flat.length() and rad_to_deg(to.angle_to(flat)) < 15.0)


# --- Capturer ------------------------------------------------------------

func _allies() -> Array[int]:
	var game := b.session.game
	return game.order.filter(func(id: int) -> bool: return id != game.wolf and id != b.player.peer and game.hp[id] > 0)


## Le villageois en vie le plus proche parmi ceux qu'il a vus, à défaut n'importe lequel ; 0 s'il est seul.
func _ally() -> int:
	var best := 0
	var nearest := INF
	for id: int in _allies():
		var away := b.flat_distance(b.people[id].at) if b.people.has(id) else 1e6
		if away < nearest:
			nearest = away
			best = id
	return best


## L'objet que tient un autre villageois, d'après ce qu'il a vu.
func _held_by_ally(wanted: Callable) -> bool:
	return _allies().any(func(id: int) -> bool:
		return b.people.has(id) and b.people[id].held >= 0 and wanted.call(b.session.props[b.people[id].held]))


func _capture(held: Prop, wolf: Bot.Sight) -> void:
	var game := b.session.game
	var i_have_rope := held != null and held.est_corde
	var rope_there := i_have_rope or _held_by_ally(func(prop: Prop) -> bool: return prop.est_corde)
	var rope := _nearest(true)
	if not rope_there and rope != null:
		var at := b.things[rope.id].at
		var trip := b.flat_distance(at) + (at.distance_to(wolf.at) if wolf != null else 8.0)
		if trip / b.session.settings.run_speed + game.capture_time + 0.5 < game.stun_left:
			if held != null:
				b.player.intent.grab = true # pose ce qu'il tient
			else:
				_fetch(rope)
			return
	var speed := b.session.settings.run_speed * (b.player.heavy_factor if b.player.loaded else 1.0)
	var way := maxf(b.flat_distance(wolf.at) - 1.6, 0.0) if wolf != null else 6.0
	var in_time := way / speed + game.capture_time * (1.0 - game.capture) < game.stun_left
	if not rope_there or not in_time:
		_use_respite(held, wolf)
	elif game.can_capture(b.player): # l'écran affiche « Maintenez F »
		b.player.intent.use = true
		if wolf != null:
			b.look_at_point(wolf.at + Vector3.UP * 0.4)
			if b.flat_distance(wolf.at) > 1.6:
				b.go_to(wolf.at, false)
	elif wolf != null:
		b.go_to(wolf.at, true)
		b.look_at_point(wolf.at + Vector3.UP * 0.4)
	else:
		b.search()


## Capture impossible cette fois : il se réarme ou prend de la distance avant le réveil.
func _use_respite(held: Prop, wolf: Bot.Sight) -> void:
	if held == null and b.session.game.stun_left > 1.0:
		_prepare(held)
	elif held != null and held.lourd and wolf != null and b.flat_distance(wolf.at) > 4.0:
		b.look_at_point(wolf.at + Vector3.UP)
	elif wolf != null and b.flat_distance(wolf.at) < 12.0:
		_flee(wolf)
	else:
		_prepare(held)
