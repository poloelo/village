class_name DayClock
extends Node
## L'heure suit la partie : du matin au départ à la nuit quand le chrono arrive à zéro. Le chrono vient de l'hôte,
## donc le soleil est au même endroit chez tout le monde, sans rien envoyer de plus. Sonne la cloche à la tombée du soir.

signal bell_rang

const BELL: float = 17.4 ## heure de la cloche ; les premières torches s'allument juste après
## [part du chrono écoulée, heure] : le jour passe vite, le soir prend son temps.
const COURSE: Array[Vector2] = [Vector2(0.0, 8.0), Vector2(0.68, 16.5), Vector2(0.74, 17.4), Vector2(0.88, 19.3), Vector2(1.0, 20.9)]
const LOBBY: float = 8.0
const NIGHTFALL: float = 23.0 ## la nuit finit de tomber quand le temps est écoulé
const FALL: float = 0.6 ## heures par seconde, après la fin

@export var follows: bool = true ## faux : l'heure se règle à la main (F4)

var _before: float = -1.0

@onready var _session: Session = get_parent()
@onready var _light: WorldLight = $"../Lumiere"


func _process(delta: float) -> void:
	if follows and _session.running and not _session.game.endless and _session.map != null:
		var wanted := _wanted(_session.game, delta)
		if absf(wanted - _light.hour) > 0.4:
			_light.set_hour(wanted) # nouvelle partie, ou arrivée en cours de route
		elif not is_equal_approx(wanted, _light.hour):
			_light.set_hour(lerpf(_light.hour, wanted, 1.0 - exp(-4.0 * delta)))
	if _before >= 0.0 and _before < BELL and _light.hour >= BELL and _light.hour - _before < 0.5:
		bell_rang.emit()
	_before = _light.hour


func _wanted(game: Round, delta: float) -> float:
	if game.phase == Round.Phase.LOBBY:
		return LOBBY
	if game.phase == Round.Phase.OVER:
		return minf(_light.hour + FALL * delta * 4.0, NIGHTFALL) if game.time_left <= 0.0 else _light.hour
	return hour_at(1.0 - game.time_left / maxf(_session.map.settings.day_length, 1.0))


static func hour_at(part: float) -> float:
	for k: int in COURSE.size() - 1:
		if part <= COURSE[k + 1].x:
			return remap(maxf(part, 0.0), COURSE[k].x, COURSE[k + 1].x, COURSE[k].y, COURSE[k + 1].y)
	return COURSE[-1].y
