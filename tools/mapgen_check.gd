extends SceneTree
## Vérifie la carte 3D : collision du sol, chemins praticables de bout en bout, pas de trou.
## godot --headless --path . --script res://tools/mapgen_check.gd -- --seeds 26,42

const SLOPE: float = 1.0 ## 45 degrés, la limite du joueur

var _bad: int = 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for text: String in args[args.find("--seeds") + 1].split(","):
		var world := MapWorld.new()
		world.settings = MapGenSettings.new()
		world.settings.map_seed = int(text)
		var start := Time.get_ticks_msec()
		root.add_child(world)
		while not world.is_ready:
			await process_frame
		print("graine %s : %d ms" % [text, Time.get_ticks_msec() - start])
		await physics_frame
		await physics_frame
		_check_ground(world)
		_check_paths(world)
		world.free()
	print("=== %s" % ("tout est bon" if _bad == 0 else "%d problèmes" % _bad))
	quit(mini(_bad, 1))


func _say(good: bool, text: String) -> void:
	print("%s %s" % ["ok    " if good else "ECHEC ", text])
	_bad += int(not good)


func _check_ground(world: MapWorld) -> void:
	var space := world.get_world_3d().direct_space_state
	var shape := world.shape
	var worst := 0.0
	var holes := 0
	var query := PhysicsRayQueryParameters3D.new()
	for i: int in range(0, 40000):
		var x := shape.world_x(3.0 + fmod(i * 0.754877, 1.0) * (shape.map.w - 7))
		var z := shape.world_z(3.0 + fmod(i * 0.569840, 1.0) * (shape.map.h - 7))
		query.from = Vector3(x, 200, z)
		query.to = Vector3(x, -200, z)
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			holes += 1
		elif (hit.collider as Node).name.begins_with("Sol_"):
			worst = maxf(worst, absf(hit.position.y - shape.ground(x, z)))
	_say(holes == 0, "sol sans trou (%d)" % holes)
	_say(worst < 0.02, "la collision suit le sol calculé (écart %.3f m)" % worst)


func _check_paths(world: MapWorld) -> void:
	var space := world.get_world_3d().direct_space_state
	var shape := world.shape
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.4
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = 1
	var steep := 0.0
	var steep_at := Vector3.ZERO
	var blocks: Dictionary[String, Vector3] = {}
	for path: PackedInt32Array in shape.map.roads + shape.map.trails:
		for run: Array in shape.dry_runs(path):
			var line := MapShape.smooth(run)
			for k: int in line.size() - 1:
				var long := Vector2(line[k].x - line[k + 1].x, line[k].z - line[k + 1].z).length()
				for n: int in ceili(long):
					var spot := line[k].lerp(line[k + 1], n / long)
					var ahead := line[k].lerp(line[k + 1], (n + 1.25) / long)
					spot.y = shape.ground(spot.x, spot.z)
					var slope := absf(shape.ground(ahead.x, ahead.z) - spot.y) / 1.25
					if slope > steep:
						steep = slope
						steep_at = spot
					_look(space, query, spot, blocks)
	for deck: Array in shape.decks:
		for n: int in range(1, int(deck[0].distance_to(deck[1]))):
			_look(space, query, deck[0].lerp(deck[1], n / deck[0].distance_to(deck[1])) + Vector3.UP * 0.1, blocks)
	_say(steep < SLOPE, "pente des chemins : %.2f au plus, vers %s" % [steep, steep_at.round()])
	_say(blocks.is_empty(), "rien en travers des chemins et des passerelles%s" % ("" if blocks.is_empty() else " : %d, dont %s" % [blocks.size(), blocks.keys().slice(0, 6)]))


func _look(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D, spot: Vector3, blocks: Dictionary[String, Vector3]) -> void:
	query.transform.origin = spot + Vector3.UP * 1.25
	for hit: Dictionary in space.intersect_shape(query, 4):
		blocks["%s %s" % [(hit.collider as Node).name, (spot / 4.0).round() * 4.0]] = spot
