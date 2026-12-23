class_name MapSearch
extends RefCounted
## Note beaucoup de graines à la fois, sur plusieurs fils, sans rien construire en 3D.

var _settings: MapGenSettings
var _seeds := PackedInt32Array()
var _found: Array[Dictionary] = []
var _task: int = -1


func start(settings: MapGenSettings, seeds: PackedInt32Array) -> void:
	_settings = settings.copy()
	_seeds = seeds
	_found.resize(seeds.size())
	_task = WorkerThreadPool.add_group_task(_try, seeds.size(), maxi(1, OS.get_processor_count() - 1), true) # sans priorité, Godot n'y met qu'un tiers des fils


func _try(k: int) -> void:
	var settings := _settings.copy()
	settings.map_seed = _seeds[k]
	var map := MapGenerator.make(settings)
	_found[k] = {"seed": _seeds[k], "score": map.score, "missing": map.missing, "broken": map.broken, "marks": map.marks}


func is_done() -> bool:
	return WorkerThreadPool.is_group_task_completed(_task)


func progress() -> int:
	return WorkerThreadPool.get_group_processed_element_count(_task)


## Attend la fin. La meilleure d'abord.
func finish() -> Array[Dictionary]:
	WorkerThreadPool.wait_for_group_task_completion(_task)
	_found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.score > b.score or (a.score == b.score and a.seed < b.seed))
	return _found
