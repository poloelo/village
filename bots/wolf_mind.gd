class_name WolfMind
extends RefCounted
## Loup : cherche, poursuit ce qu'il voit, va à la dernière position connue, frappe à portée.

var b: Bot
var _next_strike: float = 0.0
var _reach_guess: float = 1.0
var _hunch := Vector3.INF ## où la proie a sans doute filé
var _haunts: Array[Vector3] = [] ## lieux de ronde, le dernier visité à la fin


func _init(bot: Bot) -> void:
	b = bot


func decide() -> void:
	var prey := _choose_prey()
	if prey == null:
		if _hunch != Vector3.INF and b.flat_distance(_hunch) > 1.5 and not b.blocked:
			b.go_to(_hunch, true)
		else:
			_hunch = Vector3.INF
			_prowl()
		return
	var spot := prey.guess(b.now)
	var distance := b.flat_distance(spot)
	var heading := (prey.velocity * Vector3(1, 0, 1)).limit_length(1.0)
	_hunch = prey.at + heading * 5.0
	b.look_at_point(spot + Vector3.UP * 1.2)
	if not b.is_fresh(prey):
		b.go_to(prey.at + heading, true)
		if distance < 1.0 and not b.is_other_level(prey.at):
			prey.time -= 10.0 # arrivé, plus personne : il devine la suite
		return
	var ahead := spot + prey.velocity * Vector3(1, 0, 1) * clampf(distance / 8.0, 0.0, 0.6)
	if b.profile.dodges and distance > 4.0 and distance < 9.0 and _is_armed(prey):
		var forward := (spot - b.player.global_position).normalized()
		ahead = b.player.global_position + forward * 2.0 + forward.cross(Vector3.UP) * 1.6 * signf(sin(b.now * 5.0))
	if distance > 0.9 or b.is_other_level(spot):
		b.go_to(ahead, true)
	if distance < b.session.game.attack_reach * _reach_guess and not b.is_other_level(spot) and b.off_target(spot) < 30.0 and not b.session.game.in_respite(b.people.find_key(prey)) and b.now >= _next_strike:
		b.player.intent.strike = true
		_next_strike = b.now + b.session.game.attack_delay + randf() * b.profile.strike_pause
		_reach_guess = clampf(randfn(0.95, 0.08), 0.7, 1.1) # il juge mal la distance


## Sur la carte générée, il rôde d'un lieu de ronde à l'autre : un des trois plus proches parmi ceux qu'il n'a pas vus depuis longtemps.
func _prowl() -> void:
	var patrol := b.session.game.patrol
	if patrol == null:
		b.search()
		return
	if _haunts.is_empty():
		_haunts = patrol.fronts()
		_next_haunt()
	elif b.flat_distance(_haunts[0]) < 4.0 or b.blocked:
		b.blocked = false
		_haunts.append(_haunts.pop_front())
		_next_haunt()
	b.go_to(_haunts[0], true)


func _next_haunt() -> void:
	@warning_ignore("integer_division")
	var old := range(_haunts.size() * 2 / 3)
	old.sort_custom(func(i: int, j: int) -> bool: return b.flat_distance(_haunts[i]) < b.flat_distance(_haunts[j]))
	_haunts.push_front(_haunts.pop_at(old[randi() % mini(3, old.size())]))


## La plus proche, de préférence vue à l'instant.
func _choose_prey() -> Bot.Sight:
	var best: Bot.Sight = null
	var best_score := INF
	for id: int in b.people:
		var sight := b.people[id]
		var age := b.now - sight.time
		if b.session.game.hp.get(id, 0) <= 0 or age > 6.0: # les PV sont affichés à l'écran
			continue
		var score := b.flat_distance(sight.at) + age * 3.0 + (6.0 if b.session.game.in_respite(id) else 0.0) # la lueur se voit
		if score < best_score:
			best_score = score
			best = sight
	return best


func _is_armed(prey: Bot.Sight) -> bool:
	return prey.held >= 0 and b.session.props[prey.held].lourd
