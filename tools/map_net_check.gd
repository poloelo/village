extends "res://tools/net_check.gd"
## Test automatique : les invités reçoivent la carte de l'hôte. Trois instances de carte.tscn.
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
		_say(absf(at.y - _s.map.ground_at(at.x, at.z)) < 0.3, "joueur %d les pieds au sol" % peer)
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	for id: int in multiplayer.get_peers():
		_order.rpc_id(id, -1, "quit", [])
	await _wait(0.5)
	get_tree().quit(mini(_bad, 1))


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
