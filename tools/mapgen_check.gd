extends SceneTree
## Vérifie la carte 3D : collision du sol, chemins praticables de bout en bout, pas de trou.
## godot --headless --path . --script res://tools/mapgen_check.gd -- --seeds 26,42 [--settings res://carte_decoree_reglages.tres] [--decorated]

const SLOPE: float = 1.0 ## 45 degrés, la limite du joueur

var _bad: int = 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	for text: String in args[args.find("--seeds") + 1].split(","):
		var world := MapWorld.new()
		world.settings = (load(args[args.find("--settings") + 1]) as MapGenSettings).copy() if args.has("--settings") else MapGenSettings.new()
		world.decorated = args.has("--decorated")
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
		_check_sites(world)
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


## Chaque lieu a son bâtiment, rien ne pousse dedans, et on va de la place à la façade sans grimper.
func _check_sites(world: MapWorld) -> void:
	var space := world.get_world_3d().direct_space_state
	var shape := world.shape
	_say(shape.homeless.is_empty(), "%d lieux posés, sans terrain : %s" % [shape.sites.size(), shape.homeless])
	var bodies := world.get_node("Lieux").get_children()
	var inside: Array[String] = []
	var shut: Array[String] = []
	var reached := _walk_from_square(shape)
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = 1
	for k: int in shape.sites.size():
		var site := shape.sites[k]
		var middle: Transform3D = site.middle
		var body := BoxShape3D.new()
		body.size = Vector3(site.half.x * 2.0, 2.4, site.half.y * 2.0)
		query.shape = body
		query.transform = middle.translated(Vector3.UP * 1.7)
		for hit: Dictionary in space.intersect_shape(query, 32):
			var other := hit.collider as Node
			if other.name.begins_with("Sol_") and (site.key == "lac" or site.key.begins_with("lanterne")):
				continue
			if other != bodies[k] and not (bodies[k] as Node).is_ancestor_of(other):
				inside.append("%s dans %s" % [other.name, site.key])
				break
		var front := middle * Vector3(0, 0, site.half.y + 1.6)
		if not reached.has(shape.fine_at(front.x, front.z)):
			shut.append("%s %s%s" % [site.key, front.round(), "" if reached.has(shape.fine_at(site.anchor.x, site.anchor.z)) else " (le lieu non plus)"])
	_say(inside.is_empty(), "rien dans les bâtiments %s" % [inside.slice(0, 6)])
	_say(shut.is_empty(), "façades accessibles à pied depuis la place %s" % [shut])


## Tous les points fins où l'on arrive en marchant.
func _walk_from_square(shape: MapShape) -> Dictionary[int, bool]:
	var links: Dictionary[int, Array] = {}
	for deck: Array in shape.decks:
		var a := shape.fine_at(deck[0].x, deck[0].z)
		var b := shape.fine_at(deck[1].x, deck[1].z)
		links.get_or_add(a, []).append(b)
		links.get_or_add(b, []).append(a)
	var start := shape.fine_at(0, 0)
	var reached: Dictionary[int, bool] = {start: true}
	var stack := PackedInt32Array([start])
	while not stack.is_empty():
		var i := stack[-1]
		stack.resize(stack.size() - 1)
		var next: Array = links.get(i, []).duplicate()
		var x := i % shape.wide
		if x > 4 and x < shape.wide - 5 and i > shape.wide * 4 and i < shape.heights.size() - shape.wide * 4:
			for way: int in [-1, 1, -shape.wide, shape.wide]:
				if absf(shape.heights[i + way] - shape.heights[i]) < MapShape.STEP * SLOPE and (shape.site_gap[i + way] > 0.3 or shape.site_gap[i + way] == INF):
					next.append(i + way)
		for other: int in next:
			if not reached.has(other):
				reached[other] = true
				stack.append(other)
	return reached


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
