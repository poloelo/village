extends SceneTree
## Construit decor/ puis village.tscn, à partir de main.tscn. Étape 2 sur 2, avec une fenêtre :
## godot --path . -s tools/village/build.gd -- --refaire
## ATTENTION : écrase village.tscn, donc aussi ce qui y a été déplacé à la main.

const Plan := preload("res://tools/village/layout.gd")
const Trees := preload("res://tools/village/tree_maker.gd")
const Houses := preload("res://tools/village/house_maker.gd")
const KINDS: Dictionary[String, int] = {"chene": 4, "bouleau": 3, "sapin": 4, "buisson": 2}
const TRUNK: Dictionary[String, float] = {"chene": 0.27, "bouleau": 0.16, "sapin": 0.22}

var _rng := RandomNumberGenerator.new()
var _root: Node3D
var _meshes: Dictionary[String, ArrayMesh] = {}
var _taken: Array[Vector2] = []


func _init() -> void:
	if ResourceLoader.exists("res://village.tscn") and not "--refaire" in OS.get_cmdline_user_args():
		print("village.tscn existe déjà : ajouter -- --refaire pour l'écraser")
		quit(1)
		return
	_rng.seed = 12
	for folder: String in ["arbres", "maisons", "matieres", "lots"]:
		DirAccess.make_dir_recursive_absolute("res://decor/" + folder)
	_make_trees()
	_root = (load("res://main.tscn") as PackedScene).instantiate()
	for title: String in ["Cour", "Enceinte", "Cabane1", "Cabane2", "Cabane3", "Clotures", "Cachettes"]:
		var old := _root.get_node(title)
		_root.remove_child(old)
		old.free()
	_air()
	_ground()
	_village()
	_forest()
	_plants()
	_game()
	_own(_root)
	var scene := PackedScene.new()
	print("scène : ", error_string(scene.pack(_root)), ", ", error_string(ResourceSaver.save(scene, "res://village.tscn")))
	_root.free()
	quit()


## Les enfants d'une scène posée restent à elle.
func _own(node: Node) -> void:
	for child: Node in node.get_children():
		child.owner = _root
		if child.scene_file_path == "":
			_own(child)


func _group(title: String) -> Node3D:
	var made := Node3D.new()
	made.name = title
	_root.add_child(made)
	return made


func _save(resource: Resource, path: String) -> Resource:
	ResourceSaver.save(resource, path)
	resource.take_over_path(path)
	return resource


func _save_scene(node: Node, path: String) -> PackedScene:
	for child: Node in node.find_children("*", "", true, false):
		child.owner = node
	var scene := PackedScene.new()
	scene.pack(node)
	node.free()
	return _save(scene, path) as PackedScene


func _foliage(title: String, picture: String, wind: float, grazing: float) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = load("res://decor/feuillage.gdshader")
	made.set_shader_parameter("dessin", load("res://decor/textures/%s.png" % picture))
	made.set_shader_parameter("vent", wind)
	made.set_shader_parameter("rasant", grazing)
	return _save(made, "res://decor/matieres/%s.tres" % title) as ShaderMaterial


func _make_trees() -> void:
	var materials := {
		"chene": _foliage("feuilles_chene", "feuilles_chene", 0.1, 1.0),
		"bouleau": _foliage("feuilles_bouleau", "feuilles_bouleau", 0.14, 1.0),
		"sapin": _foliage("feuilles_sapin", "branche_sapin", 0.07, 0.0),
	}
	for bark: Array in [["ecorce", Trees.BARK], ["ecorce_bouleau", Trees.BIRCH_BARK]]:
		var made := StandardMaterial3D.new()
		made.albedo_color = bark[1]
		made.albedo_texture = load("res://decor/textures/paille.png")
		made.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		made.uv1_triplanar = true
		made.uv1_scale = Vector3.ONE * 0.8
		made.roughness = 0.9
		materials[bark[0]] = _save(made, "res://decor/matieres/%s.tres" % bark[0])
	var maker := Trees.new()
	for kind: String in KINDS:
		for n: int in KINDS[kind]:
			var title := "%s_%d" % [kind, n + 1]
			_meshes[title] = _save(maker.make(kind, n, materials), "res://decor/arbres/%s.res" % title) as ArrayMesh
			var tree := StaticBody3D.new() if TRUNK.has(kind) else Node3D.new()
			tree.name = title.capitalize().replace(" ", "")
			var seen := MeshInstance3D.new()
			seen.name = "Mesh"
			seen.mesh = _meshes[title]
			tree.add_child(seen)
			if TRUNK.has(kind):
				var solid := CollisionShape3D.new()
				solid.name = "Tronc"
				solid.shape = CylinderShape3D.new()
				(solid.shape as CylinderShape3D).radius = TRUNK[kind]
				(solid.shape as CylinderShape3D).height = 4.0
				solid.position.y = 2.0
				tree.add_child(solid)
			_save_scene(tree, "res://decor/arbres/%s.tscn" % title)


# --- Terrain -------------------------------------------------------------

## Même ciel et même soleil que la cour, plus une brume légère qui fond la forêt au loin.
func _air() -> void:
	var world := _root.get_node("Ambiance") as WorldEnvironment
	var env := world.environment.duplicate() as Environment
	env.fog_enabled = true
	env.fog_light_color = Color(0.74, 0.8, 0.8)
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.0
	world.environment = env


func _ground() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cells := 64
	var half := Plan.GROUND * 0.5
	for z: int in cells + 1:
		for x: int in cells + 1:
			var at := Vector2(x, z) / cells * Plan.GROUND - Vector2.ONE * half
			tool.set_uv(Vector2(x, z) / cells)
			tool.add_vertex(Vector3(at.x, Plan.height(at), at.y))
	for z: int in cells:
		for x: int in cells:
			var k := z * (cells + 1) + x
			for n: int in [k, k + 1, k + cells + 2, k, k + cells + 2, k + cells + 1]:
				tool.add_index(n)
	tool.generate_normals()
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = load("res://decor/textures/sol.png")
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	paint.roughness = 0.95
	tool.set_material(_save(paint, "res://decor/matieres/sol.tres"))
	var body := StaticBody3D.new()
	body.name = "Terrain"
	_root.add_child(body)
	var seen := MeshInstance3D.new()
	seen.name = "Sol"
	seen.mesh = _save(tool.commit(), "res://decor/sol.res")
	body.add_child(seen)
	var solid := CollisionShape3D.new()
	solid.name = "SolShape"
	solid.shape = BoxShape3D.new()
	(solid.shape as BoxShape3D).size = Vector3(90, 0.5, 90)
	solid.position.y = -0.25
	body.add_child(solid)
	var wall := StaticBody3D.new()
	wall.name = "Lisiere"
	wall.add_to_group("infranchissable", true)
	_root.add_child(wall)
	for k: int in 32:
		var turn := Basis(Vector3.UP, k * TAU / 32.0)
		var part := CollisionShape3D.new()
		part.name = "Bord%d" % k
		part.shape = BoxShape3D.new()
		(part.shape as BoxShape3D).size = Vector3(8.8, 14, 1.0)
		part.transform = Transform3D(turn, turn * Vector3(0, 7, Plan.EDGE + 0.5))
		wall.add_child(part)


# --- Village -------------------------------------------------------------

func _village() -> void:
	var maker := Houses.new()
	var made: Dictionary[String, StaticBody3D] = {}
	for row: Array in Plan.HOUSES:
		made[row[0]] = maker.house(row[0], row[3], row[4], [Houses.PLASTER, Houses.CREAM][row[8]], [Houses.THATCH, Houses.OLD_THATCH][row[9]], row[5], row[6], row[7])
	made["Chapelle"] = maker.chapel("Chapelle")
	made["Puits"] = maker.well()
	made["EtalRouge"] = maker.stall("EtalRouge", Houses.BRICK)
	made["EtalVert"] = maker.stall("EtalVert", Color(0.38, 0.46, 0.27))
	made["Foin"] = maker.hay("Foin")
	made["Tonneaux"] = maker.barrels("Tonneaux")
	made["Bois"] = maker.woodpile("Bois")
	made["Charrette"] = maker.cart("Charrette")
	var runs: Array = []
	for field: Array in Plan.WHEAT + [Plan.GARDEN]:
		var c: Vector2 = field[0]
		var h: Vector2 = field[1] + Vector2(0.7, 0.7)
		var p: Array[Vector3] = [Vector3(c.x - h.x, 0, c.y - h.y), Vector3(c.x + h.x, 0, c.y - h.y), Vector3(c.x + h.x, 0, c.y + h.y), Vector3(c.x - h.x, 0, c.y + h.y)]
		runs.append_array([[p[0], p[1]], [p[2], p[3]], [p[3], p[0]]])
		runs.append([p[1], p[1].lerp(p[2], 0.36)])
		runs.append([p[1].lerp(p[2], 0.62), p[2]])
	runs.append_array([
		[Vector3(-9, 0, -14.5), Vector3(-4.6, 0, -18.5)], [Vector3(7, 0, -13), Vector3(11, 0, -14.5)],
		[Vector3(-17.5, 0, 7), Vector3(-14.5, 0, 9)], [Vector3(16.5, 0, 9), Vector3(20.5, 0, 9.6)],
		[Vector3(-19, 0, -9.5), Vector3(-16.6, 0, -13)], [Vector3(4, 0, 20), Vector3(8.5, 0, 21.5)],
		[Vector3(22, 0, -2.6), Vector3(22, 0, -8)], [Vector3(-12, 0, 21), Vector3(-6, 0, 22.5)],
	])
	made["Clotures"] = maker.fences(runs)
	for key: String in maker.materials:
		_save(maker.materials[key], "res://decor/matieres/%s.tres" % key)
	var scenes: Dictionary[String, PackedScene] = {}
	for title: String in made:
		var seen := made[title].get_node("Mesh") as MeshInstance3D
		_save(seen.mesh, "res://decor/maisons/%s.res" % title.to_snake_case())
		if title != "Clotures":
			scenes[title] = _save_scene(made[title], "res://decor/maisons/%s.tscn" % title.to_snake_case())
	_root.add_child(made["Clotures"]) # la carte des bots les lit une par une
	var village := _group("Village")
	for row: Array in Plan.HOUSES:
		_put(village, scenes[row[0]], row[0], row[1], row[2])
	_put(village, scenes["Chapelle"], "Chapelle", Plan.CHAPEL[0], Plan.CHAPEL[1])
	for row: Array in [["Puits", 5.2, -4.4, 20], ["EtalRouge", -6.8, -5.2, 40], ["EtalVert", 8.2, 6.4, -125], ["Charrette", -7.6, 6.4, 115],
			["Foin", -18.6, 13.5, 20], ["Foin", -19.4, 15.6, 80], ["Foin", 21.5, 8.5, 60], ["Foin", -29, -8.6, 0], ["Foin", 9.5, -20.5, 35],
			["Tonneaux", 6.6, -13.6, 0], ["Tonneaux", -15.6, 4.6, 90], ["Tonneaux", 13.8, 0.2, 180], ["Tonneaux", 7.6, 13.0, 60], ["Tonneaux", -9.4, -6.4, 200],
			["Bois", -8.6, 17.6, -32], ["Bois", 18.6, -11.2, 48], ["Bois", -21.2, -16.5, 104], ["Bois", 22.8, 17.8, 32]]:
		_put(village, scenes[row[0]], row[0], Vector3(row[1], 0, row[2]), row[3])


func _put(parent: Node3D, scene: PackedScene, title: String, at: Vector3, degrees: float, big: float = 1.0) -> void:
	var made := scene.instantiate() as Node3D
	made.name = title
	made.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(degrees)).scaled(Vector3.ONE * big), at)
	parent.add_child(made, true)
	_taken.append(Vector2(at.x, at.z))


# --- Forêt ---------------------------------------------------------------

func _pick(at: Vector2) -> String:
	var north := -at.y / Plan.FOREST + sin(at.x * 0.13) * 0.35 + _rng.randf_range(-0.35, 0.35)
	var kind := "sapin" if north > 0.22 else ("bouleau" if _rng.randf() < 0.3 else "chene")
	return "%s_%d" % [kind, _rng.randi_range(1, KINDS[kind])]


func _forest() -> void:
	# Dans la zone jouable : de vraies scènes, à déplacer à la main.
	var near := _group("Arbres")
	for at: Vector3 in [Vector3(-6.2, 0, 1.6), Vector3(9.4, 0, 1.8), Vector3(-19.5, 0, -7.6), Vector3(6.4, 0, 24), Vector3(21.5, 0, -16.5), Vector3(-14, 0, 24), Vector3(8.6, 0, -25)]:
		_tree(near, "chene_%d" % _rng.randi_range(1, 4), at)
	var count := 0
	for k: int in 6000:
		var at := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf_range(24.0 * 24.0, (Plan.EDGE - 0.8) * (Plan.EDGE - 0.8)))
		# Clairsemée au bord du village, serrée vers la lisière.
		var gap := lerpf(5.2, 2.9, clampf((at.length() - 26.0) / 9.0, 0.0, 1.0))
		if Plan.to_path(at) < 1.3 or Plan.to_house(at) < 3.0 or Plan.to_field(at) < 2.2 or not _is_open(at, gap):
			continue
		var title := _pick(at)
		_tree(near, title, Vector3(at.x, 0, at.y))
		count += 1
	var bushes := _group("Buissons")
	var bush_count := 0
	for k: int in 900:
		var at := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf_range(100.0, 1700.0))
		if bush_count < 70 and Plan.to_path(at) > 0.6 and Plan.to_house(at) > 1.0 and Plan.to_field(at) > 1.2 and _is_open(at, 1.7):
			_put(bushes, load("res://decor/arbres/buisson_%d.tscn" % _rng.randi_range(1, 2)), "Buisson", Vector3(at.x, 0, at.y), _rng.randf() * 360.0, _rng.randf_range(0.7, 1.35))
			bush_count += 1
	# Au-delà, un décor regroupé par secteurs : seuls les secteurs vus sont dessinés.
	var places: Dictionary[String, Array] = {}
	var far_count := 0
	for k: int in 14000:
		var at := Vector2.from_angle(_rng.randf() * TAU) * sqrt(_rng.randf_range((Plan.EDGE + 1.0) ** 2, Plan.FOREST ** 2))
		if not _is_open(at, 2.7 if at.length() < 56.0 else 3.3):
			continue
		_taken.append(at)
		var title := _pick(at)
		if at.length() < 52.0 and _rng.randf() < 0.3:
			title = "buisson_%d" % _rng.randi_range(1, 2)
		var sector := int((at.angle() + PI) / TAU * 12.0) % 12
		var turn := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.9, 1.4))
		places.get_or_add("%d/%s" % [sector, title], []).append(Transform3D(turn, Vector3(at.x, Plan.height(at) - 0.1, at.y)))
		far_count += 1
	var far := _group("ForetLointaine")
	for key: String in places:
		_crowd(far, key.replace("/", "_"), _meshes[key.get_slice("/", 1)], places[key])
	print("arbres jouables %d, buissons %d, forêt lointaine %d en %d lots" % [count + 7, bush_count, far_count, places.size()])


## Taille 1 : un corps physique ne se met pas à l'échelle. La variété vient des modèles.
func _tree(parent: Node3D, title: String, at: Vector3) -> void:
	_put(parent, load("res://decor/arbres/%s.tscn" % title), title.to_pascal_case(), at, _rng.randf() * 360.0)


func _is_open(at: Vector2, gap: float) -> bool:
	for other: Vector2 in _taken:
		if other.distance_squared_to(at) < gap * gap:
			return false
	return true


func _crowd(parent: Node3D, title: String, mesh: Mesh, places: Array, shadow: bool = true) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = mesh
	many.instance_count = places.size()
	for k: int in places.size():
		many.set_instance_transform(k, places[k])
	var made := MultiMeshInstance3D.new()
	made.name = title
	made.multimesh = _save(many, "res://decor/lots/%s_%s.res" % [String(parent.name).to_snake_case(), title]) as MultiMesh
	if not shadow:
		made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(made)
	return made


# --- Herbe et blé --------------------------------------------------------

func _tuft(title: String, high: float, wide: float, material: Material) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 3:
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * PI / 3.0) * wide * 0.5
		for corner: Vector2 in [Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(1, 0)]:
			tool.set_color(Color(1, 1, 1, corner.y))
			tool.set_uv(Vector2(corner.x * 0.5 + 0.5, 1.0 - corner.y))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(way * corner.x + Vector3.UP * high * corner.y)
	tool.set_material(material)
	return _save(tool.commit(), "res://decor/%s.res" % title) as ArrayMesh


func _plants() -> void:
	var plants := _group("Herbes")
	var grass := _tuft("touffe", 0.36, 0.55, _foliage("herbe", "herbe", 0.05, 1.0))
	var places: Dictionary[int, Array] = {}
	for k: int in 15000:
		var at := Vector2(_rng.randf_range(-50, 50), _rng.randf_range(-50, 50))
		if Plan.to_path(at) < 0.35 or Plan.to_house(at) < 0.7 or Plan.to_field(at) < 0.3 or (sin(at.x * 0.5) + cos(at.y * 0.43 + at.x * 0.2)) < _rng.randf_range(-1.6, 1.0):
			continue
		var turn := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.7, 1.4))
		var cell := int((at.x + 50) / 20.0) + int((at.y + 50) / 20.0) * 5
		places.get_or_add(cell, []).append(Transform3D(turn, Vector3(at.x, Plan.height(at), at.y)))
	for cell: int in places:
		var made := _crowd(plants, "herbe_%d" % cell, grass, places[cell], false)
		made.visibility_range_end = 45.0
		made.visibility_range_end_margin = 5.0
	var wheat := _tuft("epis", 0.95, 0.7, _foliage("ble", "ble", 0.09, 1.0))
	var stalks: Array = []
	for field: Array in Plan.WHEAT:
		var c: Vector2 = field[0]
		var h: Vector2 = field[1]
		var x := -h.x + 0.3
		while x < h.x:
			var z := -h.y + 0.3
			while z < h.y:
				var turn := Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.85, 1.1))
				stalks.append(Transform3D(turn, Vector3(c.x + x + _rng.randf_range(-0.1, 0.1), 0, c.y + z + _rng.randf_range(-0.1, 0.1))))
				z += 0.42
			x += 0.42
	_crowd(plants, "ble", wheat, stalks, false)
	var rows: Array = []
	for x: int in 9:
		for z: int in 8:
			rows.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(0.3, 0.42)), Vector3(Plan.GARDEN[0].x - 4.0 + x, -0.05, Plan.GARDEN[0].y - 3.1 + z * 0.9)))
	_crowd(plants, "potager", _meshes["buisson_1"], rows, false)


# --- Jeu -----------------------------------------------------------------

func _game() -> void:
	for row: Array in [["Buche", -7.5, 0.25, 9.6], ["Corde", -13, 0.1, -10], ["Marmite", 15, 0.3, -9], ["Lanterne", 2, 0.3, 11],
			["Poule", 1, 0.35, -3], ["Buche2", 14.5, 0.25, 10.5], ["Marmite2", 1, 0.3, -15]]:
		(_root.get_node("Props/" + row[0]) as Node3D).transform = Transform3D(Basis.IDENTITY, Vector3(row[1], row[2], row[3]))
	var game := _root.get_node("Round")
	game.set("wolf_start", Vector3(-6, 0.1, -30))
	game.set("villager_starts", [Vector3(-1, 0.1, 12), Vector3(3, 0.1, 12), Vector3(1, 0.1, 11.4), Vector3(-2, 0.1, 12.6), Vector3(4, 0.1, 12.6), Vector3(0, 0.1, 11.3)] as Array[Vector3])
	_root.get_node("YardMap").set("reach", 24) # les bots fouillent et fuient dans le village, pas au fond des bois
