class_name WolfMind
extends RefCounted
## Loup : cherche, poursuit ce qu'il voit, va à la dernière position connue, frappe à portée.

var b: Bot
var _next_strike: float = 0.0
var _reach_guess: float = 1.0
var _hunch := Vector3.INF ## où la proie a sans doute filé


func _init(bot: Bot) -> void:
	b = bot


func decide() -> void:
	var prey := _choose_prey()
	if prey == null:
		if _hunch != Vector3.INF and b.flat_distance(_hunch) > 1.5 and not b.blocked:
			b.go_to(_hunch, true)
		else:
			_hunch = Vector3.INF
			b.search()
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
	if distance < b.session.game.attack_reach * _reach_guess and not b.is_other_level(spot) and b.off_target(spot) < 30.0 and b.now >= _next_strike:
		b.player.intent.strike = true
		_next_strike = b.now + b.session.game.attack_delay + randf() * b.profile.strike_pause
		_reach_guess = clampf(randfn(0.95, 0.08), 0.7, 1.1) # il juge mal la distance


## La plus proche, de préférence vue à l'instant.
func _choose_prey() -> Bot.Sight:
	var best: Bot.Sight = null
	var best_score := INF
	for id: int in b.people:
		var sight := b.people[id]
		var age := b.now - sight.time
		if b.session.game.hp.get(id, 0) <= 0 or age > 6.0: # les PV sont affichés à l'écran
			continue
		var score := b.flat_distance(sight.at) + age * 3.0
		if score < best_score:
			best_score = score
			best = sight
	return best


func _is_armed(prey: Bot.Sight) -> bool:
	return prey.held >= 0 and b.session.props[prey.held].lourd
