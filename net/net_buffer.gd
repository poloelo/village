class_name NetBuffer
extends RefCounted
## File d'états horodatés reçus du réseau. On affiche avec un léger retard fixe,
## entre deux états connus : le mouvement reste lisse même si les paquets tremblent.

const DELAY: float = 100.0 ## ms

var _times: Array[float] = []
var _states: Array[Array] = []
var _offset: float = INF ## écart d'horloge estimé avec l'expéditeur, trajet compris


## Horloge au pas physique, pour un échantillonnage régulier.
static func now() -> float:
	return Engine.get_physics_frames() * 1000.0 / Engine.physics_ticks_per_second


func push(sent: float, state: Array) -> void:
	var gap := now() - sent
	if _offset == INF:
		_offset = gap
	else:
		# Suit vite une amélioration, lentement un ralentissement.
		_offset = lerpf(_offset, gap, 0.1 if gap < _offset else 0.01)
	if not _times.is_empty() and sent <= _times[-1]:
		return
	_times.append(sent)
	_states.append(state)
	if _times.size() > 40:
		_times.pop_front()
		_states.pop_front()


func is_empty() -> bool:
	return _times.is_empty()


func latest() -> Array:
	return _states[-1]


## [état avant, état après, proportion 0-1, durée entre les deux en secondes]
func sample() -> Array:
	var at := now() - _offset - DELAY
	for k: int in range(_times.size() - 1, -1, -1):
		if _times[k] <= at:
			if k == _times.size() - 1:
				break
			var length := _times[k + 1] - _times[k]
			return [_states[k], _states[k + 1], (at - _times[k]) / length, length / 1000.0]
	var edge: Array = _states[-1] if at >= _times[-1] else _states[0]
	return [edge, edge, 0.0, 1.0]
