extends "res://tools/net_check.gd"
## Test automatique : les invités reçoivent la carte de l'hôte. Trois instances de carte.tscn, ou sept avec --guests=6.
## Hôte : godot --path . carte.tscn -- --host --graine=42 --part=carte --check=DOSSIER [--guests=1]
## Invités : godot --path . carte.tscn -- --join=127.0.0.1 --part=carte --check=DOSSIER [--graine=7]

var _bad: int = 0


func _run() -> void:
	var wanted := int(Session.arg("guests", "2"))
	var early := false
	var start := Time.get_ticks_msec()
	while _s.players.size() < wanted + 1:
		if not _s.loading.is_empty() and _s.players.size() > 1 and not early:
			early = true
			_s.game.start(1)
			_say(_s.game.phase == Round.Phase.LOBBY, "pas de manche tant qu'un invité charge")
		await get_tree().process_frame
	print("tout le monde est entré après %.1f s" % ((Time.get_ticks_msec() - start) / 1000.0))
	await _wait(1.5)
	var mine := seen()
	for id: int in multiplayer.get_peers():
		_say(await _ask_to(id, "seen") == mine, "invité %d : même graine (%d), même sol, mêmes bâtiments" % [id, _s.map.map.o.map_seed])
	var wolf := multiplayer.get_peers()[0]
	_s.game.start(wolf)
	_say(_s.game.phase == Round.Phase.PLAY, "la manche part")
	await _wait(3.0)
	var here := places_of()
	for id: int in multiplayer.get_peers():
		var there: Dictionary = await _ask_to(id, "places_of")
		var gap := 0.0
		for peer: int in here:
			gap = maxf(gap, here[peer][0].distance_to(there[peer][0]) if there.has(peer) else INF)
			_say(there.has(peer) and there[peer][1], "invité %d voit le joueur %d" % [id, peer])
		_say(gap < 0.3, "invité %d : tous les joueurs à la même place (%.2f m), loup à %.0f m" % [id, gap, here[wolf][0].length()])
	for peer: int in here:
		var at: Vector3 = here[peer][0]
		var alone := here.keys().all(func(other: int) -> bool: return other == peer or at.distance_to(here[other][0]) > 0.7)
		_say(alone and _s.me.moves.is_free(at + Vector3.UP * 0.05, 1), "joueur %d : sa place de départ est libre" % peer)
		_say(absf(at.y - _s.map.ground_at(at.x, at.z)) < 0.3, "joueur %d les pieds au sol" % peer)
	await _check_patrols(wolf)
	if get_node_or_null("/root/Main/Lumiere") != null:
		await _check_hour()
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	for id: int in multiplayer.get_peers():
		_order.rpc_id(id, -1, "quit", [])
	await _wait(0.5)
	get_tree().quit(mini(_bad, 1))


## Un villageois travaille : l'hôte compte, et chaque écran voit la même ronde.
func _check_patrols(wolf: int) -> void:
	var patrol := _s.game.patrol
	var worker: int = _s.game.order.filter(func(id: int) -> bool: return id != wolf)[-1]
	_say(patrol.trips.has(worker), "le joueur %d a une ronde : %s" % [worker, patrol.job_name(patrol.trips[worker])])
	var at := patrol.front(patrol.trips[worker]) + Vector3.UP * 0.1
	if worker == 1:
		await work_at(at)
	else:
		await _ask_to(worker, "work_at", [at])
	await _wait(0.5)
	_say(patrol.trips[worker].step == 1, "étape faite après %d s de travail" % ceili(_s.game.work_time))
	for id: int in multiplayer.get_peers():
		_say(await _ask_to(id, "steps") == steps(), "invité %d : mêmes rondes à l'écran" % id)


func work_at(at: Vector3) -> bool:
	_s.me.place(at)
	await _wait(0.3)
	_key(KEY_F, true)
	await _wait(_s.game.work_time + 0.4)
	_key(KEY_F, false)
	return true


func steps() -> Dictionary:
	var made := {}
	for id: int in _s.game.patrol.trips:
		made[id] = [_s.game.patrol.trips[id].job, _s.game.patrol.trips[id].option, _s.game.patrol.trips[id].step]
	return made


func _say(good: bool, text: String) -> void:
	_bad += int(not good)
	print("%s %s" % ["ok   " if good else "ÉCHEC", text])


## La carte telle qu'elle est posée ici : graine, sol touché par des rayons, nombre de roches et de bâtiments.
func seen() -> Array:
	var space := _s.get_world_3d().direct_space_state
	var hits := PackedInt32Array()
	for k: int in 400:
		var at := Vector3(fmod(k * 75.4877, 300.0) - 150.0, 300, fmod(k * 56.984, 240.0) - 120.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + Vector3.DOWN * 600.0, 1))
		hits.append(roundi(hit.position.y * 10.0) if not hit.is_empty() else -9999)
	return [_s.map.map.o.map_seed, hits, _s.map.get_node("Lieux").get_child_count(), _s.map.proof()[0]]


func places_of() -> Dictionary:
	var made := {}
	for player: Player in _s.players.values():
		made[player.peer] = [player.global_position, player.visible]
	return made


## Seulement avec carte_rendu.tscn : l'heure suit le chrono de l'hôte, au même point sur chaque écran.
func _check_hour() -> void:
	_say(hour_seen() < 9.5, "le matin au début de la manche (%.1f h)" % hour_seen())
	_s.game.time_left = _s.map.settings.day_length * 0.15
	await _wait(3.0)
	for id: int in multiplayer.get_peers():
		var there: float = await _ask_to(id, "hour_seen")
		_say(there > 18.5 and absf(there - hour_seen()) < 0.15, "invité %d : le même soir que l'hôte (%.2f h et %.2f h)" % [id, there, hour_seen()])


func hour_seen() -> float:
	return (get_node("/root/Main/Lumiere") as WorldLight).hour
