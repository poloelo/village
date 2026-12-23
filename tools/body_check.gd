extends "res://tools/net_check.gd"
## Test automatique des corps à deux instances : chacun a le même sur chaque écran.
## Hôte : --host --part=corps --check=DOSSIER [--lag=100]   Invité : --join=127.0.0.1 --part=corps --check=DOSSIER

var _bad: int = 0


func _run() -> void:
	var g := _s.game
	while _s.players.size() < 2 or _s.players.values().any(func(p: Player) -> bool: return not p.simulated and p.buffer.is_empty()):
		await get_tree().process_frame
	var guest: int = multiplayer.get_peers()[0]
	var pause := 0.6 + _s.lag_ms * 0.004
	await _wait(pause)
	print("=== corps, %d ms par trajet" % _s.lag_ms)
	var drawn := g.bodies.duplicate()
	await _same("Au salon", guest, drawn)
	for wolf: int in [1, guest]:
		g.start(wolf)
		await _wait(pause)
		var worn := drawn.duplicate()
		worn[wolf] = Player.WOLF_BODY
		await _same("En manche, loup : %s" % ("hôte" if wolf == 1 else "invité"), guest, worn)
		g._finish("essai")
		g.back_to_lobby()
		await _wait(pause)
		await _same("Retour au salon", guest, drawn)
	for mine: int in Player.BODIES.size():
		for theirs: int in Player.BODIES.size():
			g.bodies[1] = mine
			g.bodies[guest] = theirs
			await _wait(pause)
			await _same("Corps %d et %d" % [mine, theirs], guest, {1: mine, guest: theirs})
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	_order.rpc_id(guest, -1, "quit", [])
	await _wait(0.5)
	get_tree().quit()


func _same(title: String, guest: int, wanted: Dictionary) -> void:
	var here := bodies_seen()
	var there: Dictionary = await _ask_to(guest, "bodies_seen", [])
	var good := here == there and wanted.keys().all(func(id: int) -> bool: return here[id][0] == wanted[id])
	_bad += int(not good)
	print("%s %s : hôte %s, invité %s" % ["ok   " if good else "ÉCHEC", title, here, there])


## Ce qui est vraiment affiché : [numéro, fichier du modèle], par joueur.
func bodies_seen() -> Dictionary:
	var seen := {}
	for player: Player in _s.players.values():
		seen[player.peer] = [player.body, player._model.scene_file_path.get_file()]
	return seen
