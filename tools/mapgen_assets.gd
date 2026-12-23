extends SceneTree
## Fabrique les pièces provisoires de la carte générée : roches, arbres lointains, passerelle, et `carte.tscn`.
## godot --headless --path . --script res://tools/mapgen_assets.gd
## Attention : écrase `decor/carte/*.tscn`. Une roche remplacée par un vrai modèle serait perdue.

const DIR: String = "res://decor/carte/"
const WOOD := Color(0.42, 0.31, 0.2)

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	var rock := ShaderMaterial.new()
	rock.shader = load(DIR + "roche.gdshader")
	_save(rock, "roche.tres")
	rock = load(DIR + "roche.tres")
	for k: int in 4:
		_cliff(k + 1, rock)
	for k: int in 3:
		_boulder(k + 1, rock)
	var ground := ShaderMaterial.new()
	ground.shader = load(DIR + "terrain.gdshader")
	_save(ground, "terrain.tres")
	_far_trees()
	_deck()
	_map_scene()
	quit()


func _save(made: Resource, file: String) -> void:
	ResourceSaver.save(made, DIR + file)
	made.take_over_path(DIR + file)


func _save_scene(root: Node, file: String) -> void:
	for node: Node in root.find_children("*", "", true, false):
		node.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, DIR + file)
	root.free()


# --- Roches --------------------------------------------------------------

## 8 m de large, 8 m de haut, 6 m de profondeur ; l'origine est au milieu de l'à-pic, +z vers le vide.
func _cliff(number: int, material: Material) -> void:
	_rng.seed = number * 71
	var blocks: Array[PackedVector3Array] = []
	var x := -4.2
	while x < 3.0:
		var wide := _rng.randf_range(2.6, 4.0)
		var top := 4.0 + _rng.randf_range(-1.3, 0.5)
		var out := _rng.randf_range(-0.6, 0.7)
		blocks.append(_block(x, x + wide, -4.6, top, out))
		if _rng.randf() < 0.7: # un ressaut au pied
			var low := _rng.randf_range(0.2, wide * 0.4)
			blocks.append(_block(x + low, x + low + wide * 0.7, -4.6, _rng.randf_range(-2.6, 0.6), out + 1.3))
		x += wide * 0.86
	_rock_scene("falaise_%d" % number, blocks, material)


## Un bloc penché : le bas avance, le haut recule.
func _block(x0: float, x1: float, y0: float, y1: float, out: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	var tall := y1 - y0
	for row: Array in [[0.0, 3.0, 0.0], [0.45, 2.1, 0.12], [0.9, 0.9, -0.08], [1.0, 0.2, 0.2]]:
		for x: float in [x0 + row[2], (x0 + x1) * 0.5, x1 - row[2]]:
			var push := 0.35 if x == (x0 + x1) * 0.5 else 0.0
			points.append(Vector3(x, y0 + tall * row[0], row[1] + out + push) + _shake(0.3))
	for x: float in [x0, x1]:
		points.append(Vector3(x, y0, -3.0) + _shake(0.1))
		points.append(Vector3(x, y1, -3.0) + _shake(0.25))
	return points


## Environ 2 m, posé au sol.
func _boulder(number: int, material: Material) -> void:
	_rng.seed = number * 37
	var blocks: Array[PackedVector3Array] = []
	for k: int in 1 + number % 2:
		var points := PackedVector3Array()
		var size := Vector3(1.2, 0.9, 1.0) * (1.0 - k * 0.45)
		for n: int in 13:
			var y := 1.0 - 2.0 * (n + 0.5) / 13.0
			var ring := sqrt(1.0 - y * y)
			points.append(Vector3(cos(n * 2.4) * ring, y, sin(n * 2.4) * ring) * size * _rng.randf_range(0.8, 1.15) + Vector3(k * 1.3, 0.45 - k * 0.2, k * 0.5))
		blocks.append(points)
	_rock_scene("rocher_%d" % number, blocks, material)


func _shake(size: float) -> Vector3:
	return Vector3(_rng.randf_range(-size, size), _rng.randf_range(-size, size), _rng.randf_range(-size, size))


func _rock_scene(title: String, blocks: Array[PackedVector3Array], material: Material) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var body := StaticBody3D.new()
	body.name = title.to_pascal_case()
	for k: int in blocks.size():
		for corner: Vector3 in _hull(blocks[k]):
			tool.add_vertex(corner)
		var solid := CollisionShape3D.new()
		solid.name = "Forme%d" % (k + 1)
		solid.shape = ConvexPolygonShape3D.new()
		(solid.shape as ConvexPolygonShape3D).points = blocks[k]
		body.add_child(solid)
	tool.generate_normals()
	tool.set_material(material)
	var seen := MeshInstance3D.new()
	seen.name = "Mesh"
	seen.mesh = tool.commit()
	body.add_child(seen)
	_save_scene(body, title + ".tscn")


## Les triangles de l'enveloppe convexe : on essaie tous les triplets, il y a peu de points.
func _hull(points: PackedVector3Array) -> PackedVector3Array:
	var made := PackedVector3Array()
	for a: int in points.size():
		for b: int in range(a + 1, points.size()):
			for c: int in range(b + 1, points.size()):
				var plane := Plane(points[a], points[b], points[c])
				var over := 0
				var under := 0
				for k: int in points.size():
					if k != a and k != b and k != c:
						over += int(plane.distance_to(points[k]) > 0.0)
						under += int(plane.distance_to(points[k]) < 0.0)
				if over == 0:
					made.append_array([points[a], points[b], points[c]])
				elif under == 0:
					made.append_array([points[a], points[c], points[b]])
	return made


# --- Arbres vus de loin --------------------------------------------------

## Une silhouette de quelques triangles par essence, à la taille du modèle 1.
func _far_trees() -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 1.0
	paint.metallic_specular = 0.0
	_save(paint, "loin.tres")
	for row: Array in [["sapin", Color8(63, 84, 54)], ["chene", Color8(88, 109, 54)], ["bouleau", Color8(122, 128, 61)]]:
		_rng.seed = 5
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		if row[0] == "sapin":
			for k: int in 5:
				var up := k / 5.0
				_cone(tool, lerpf(1.9, 8.0, up), lerpf(4.6, 10.0, up), lerpf(2.3, 0.8, up), 9, (row[1] as Color).darkened(0.22 - up * 0.22), k)
			_cone(tool, -0.2, 3.0, 0.2, 5, WOOD.darkened(0.2), 0)
		else:
			var tall := 6.4 if row[0] == "chene" else 8.0
			var wide := 2.7 if row[0] == "chene" else 1.7
			for k: int in 4: # des bouquets, pas une boule
				var out := Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * wide * (0.48 if k < 3 else 0.0)
				_ball(tool, Vector3(0, tall * (0.62 if k < 3 else 0.8), 0) + out, Vector3(wide * 0.62, tall * 0.2, wide * 0.62), (row[1] as Color).darkened(0.12 - k * 0.04))
			_cone(tool, -0.2, tall * 0.7, 0.28, 5, WOOD if row[0] == "chene" else Color(0.78, 0.75, 0.67), 0)
		tool.generate_normals()
		tool.set_material(load(DIR + "loin.tres"))
		_save(tool.commit(), row[0] + "_loin.res")


func _cone(tool: SurfaceTool, low: float, top: float, wide: float, sides: int, tint: Color, turn: float) -> void:
	tool.set_smooth_group(-1)
	for k: int in sides:
		var ring: Array[Vector3] = []
		for n: int in 2:
			var a := (k + n) * TAU / sides + turn
			ring.append(Vector3(cos(a), 0, sin(a)) * wide * (1.0 if (k + n) % 2 else 0.72) + Vector3.UP * low)
		tool.set_color(tint)
		for at: Vector3 in [ring[0], Vector3.UP * top, ring[1]]:
			tool.add_vertex(at)


func _ball(tool: SurfaceTool, at: Vector3, size: Vector3, tint: Color) -> void:
	var points := PackedVector3Array()
	for k: int in 11:
		var y := 1.0 - 2.0 * (k + 0.5) / 11.0
		points.append(Vector3(cos(k * 2.4) * sqrt(1.0 - y * y), y, sin(k * 2.4) * sqrt(1.0 - y * y)) * _rng.randf_range(0.85, 1.15))
	tool.set_smooth_group(-1)
	for corner: Vector3 in _hull(points):
		tool.set_color(tint.darkened(0.2 - corner.y * 0.2))
		tool.add_vertex(at + corner * size)


# --- Passerelle ----------------------------------------------------------

## Un tronçon de 2 m le long de z, tablier à y = 0. Répété et étiré pour couvrir le vide.
func _deck() -> void:
	var body := StaticBody3D.new()
	body.name = "Passerelle"
	_rng.seed = 3
	for title: String in ["Planches", "GardeCorps"]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.set_smooth_group(-1)
		if title == "Planches":
			for k: int in 5:
				_box(tool, Vector3(0, -0.05, -0.8 + k * 0.4), Vector3(2.2, 0.08, 0.34), WOOD.lightened(_rng.randf_range(0.0, 0.22)))
		for side: int in [-1, 1]:
			if title == "Planches":
				_box(tool, Vector3(side * 0.85, -0.2, 0), Vector3(0.16, 0.22, 2.0), WOOD.darkened(0.25))
			else:
				_box(tool, Vector3(side * 1.05, 0.5, -0.9), Vector3(0.12, 1.1, 0.12), WOOD.darkened(0.15))
				_box(tool, Vector3(side * 1.05, 0.98, 0), Vector3(0.09, 0.09, 2.0), WOOD.lightened(0.1))
		tool.generate_normals()
		tool.set_material(load(DIR + "loin.tres"))
		var seen := MeshInstance3D.new()
		seen.name = title
		seen.mesh = tool.commit()
		body.add_child(seen)
	for row: Array in [["Tablier", Vector3(2.2, 0.3, 2.0), Vector3(0, -0.16, 0)], ["Gauche", Vector3(0.12, 1.1, 2.0), Vector3(-1.05, 0.5, 0)], ["Droite", Vector3(0.12, 1.1, 2.0), Vector3(1.05, 0.5, 0)]]:
		var solid := CollisionShape3D.new()
		solid.name = row[0]
		solid.shape = BoxShape3D.new()
		(solid.shape as BoxShape3D).size = row[1]
		solid.position = row[2]
		body.add_child(solid)
	_save_scene(body, "passerelle.tscn")


func _box(tool: SurfaceTool, at: Vector3, size: Vector3, tint: Color) -> void:
	tool.set_color(tint)
	for axis: int in 3:
		for way: int in [-1, 1]:
			var out := Vector3.ZERO
			out[axis] = way * size[axis] * 0.5
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = size[(axis + 1) % 3] * 0.5 * way
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = size[(axis + 2) % 3] * 0.5
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				tool.add_vertex(at + out + u * corner.x + v * corner.y)


# --- Scène ---------------------------------------------------------------

## Mêmes menus, règles et objets que `village.tscn`, avec le terrain généré à la place du sien.
func _map_scene() -> void:
	var root := (load("res://village.tscn") as PackedScene).instantiate()
	for title: String in ["Terrain", "Lisiere", "Village", "Arbres", "Buissons", "ForetLointaine", "Herbes"]:
		var old := root.get_node(title)
		root.remove_child(old)
		old.free()
	var fences := root.get_node("Clotures")
	for part: Node in fences.get_children():
		fences.remove_child(part)
		part.free()
	root.get_node("YardMap").set_script(load("res://mapgen/map_yard.gd"))
	var made := Node3D.new()
	made.name = "Carte"
	made.set_script(load("res://mapgen/map_world.gd"))
	if not ResourceLoader.exists("res://carte_reglages.tres"):
		ResourceSaver.save(MapGenSettings.new(), "res://carte_reglages.tres")
	made.set("saved_settings", load("res://carte_reglages.tres"))
	root.add_child(made)
	root.move_child(made, 0)
	made.owner = root
	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, "res://carte.tscn")
	root.free()
