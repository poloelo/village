extends SceneTree
## Fabrique la végétation du jeu dans `decor/flore/` : matières, arbres (proche, allégé, silhouette), buissons, herbes.
## Deux passages, car Godot doit importer les photos des arbres entre les deux :
## godot --path . --script res://tools/flore/fabrique.gd -- --photos ; godot --headless --path . --import ;
## godot --headless --path . --script res://tools/flore/fabrique.gd

const PAINT: String = "res://decor/flore/ambiance/"
const MATTERS: String = "res://decor/flore/matieres/"
const TREES: String = "res://decor/flore/arbres/"
const HERBS: String = "res://decor/flore/herbes/"
## Arbre : graine, hauteur dessinée, hauteur rendue (la carte l'agrandit encore de 0,95 à 2,2), puis
## sapin : bas des branches ; feuillu : tronc nu, demi-largeur, maîtresses branches, grosseur
const MODELS: Dictionary[String, Array] = {
	"sapin_1": [40, 13.0, 8.6, 0.2], "sapin_2": [41, 16.0, 10.4, 0.25], "sapin_3": [42, 12.0, 8.0, 0.2], "sapin_4": [47, 15.0, 9.6, 0.28],
	"chene_1": [31, 13.0, 8.4, 0.26, 0.4, 15, 0.025], "chene_2": [36, 15.0, 9.8, 0.36, 0.31, 17, 0.024],
	"chene_3": [50, 14.0, 9.0, 0.3, 0.36, 15, 0.025], "chene_4": [58, 12.0, 8.2, 0.27, 0.43, 14, 0.027],
	"bouleau_1": [71, 13.0, 8.8, 0.32, 0.21, 16, 0.017], "bouleau_2": [72, 14.0, 9.6, 0.38, 0.19, 17, 0.016], "bouleau_3": [75, 12.0, 8.0, 0.3, 0.23, 14, 0.017]}
const TALL: Array[float] = [0.95, 0.95, 1.3, 1.25, 1.4, 0.8, 0.42, 0.3] ## m, herbes par case de la planche
const REACH: Array[float] = [40.0, 40.0, 46.0, 46.0, 46.0, 34.0, 27.0, 25.0] ## m, distance où chacune a disparu

var _matters: Dictionary[String, Material] = {}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	for folder: String in [MATTERS, TREES, HERBS]:
		DirAccess.make_dir_recursive_absolute(folder)
	for species: String in ["chene", "sapin", "bouleau"]:
		_matters["ecorce_" + species] = _keep(_bark("ecorce_" + species), "ecorce_" + species)
	_matters["feuilles_chene"] = _keep(_leaves("rameau_chene", {"vent": 0.1, "rasant": 0.8}), "feuilles_chene")
	_matters["feuilles_bouleau"] = _keep(_leaves("rameau_chene", {"vent": 0.14, "rasant": 0.8, "soleil": Color(1.0, 0.99, 0.84), "ombre": Color(0.56, 0.6, 0.6)}), "feuilles_bouleau")
	_matters["feuilles_sapin"] = _keep(_leaves("branche_sapin", {"vent": 0.14, "rasant": 0.5}), "feuilles_sapin")
	var full: Dictionary[String, ArrayMesh] = {}
	for title: String in MODELS:
		full[title] = _tree(title, false)
	if OS.get_cmdline_user_args().has("--photos"):
		for species: String in ["chene", "sapin", "bouleau"]:
			await _photograph(species, full[species + "_1"])
		quit()
		return
	for title: String in MODELS:
		_save(full[title], TREES + title)
		_save(_tree(title, true), TREES + title + "_moyen")
		if title.begins_with("chene"):
			_scene(title)
	for species: String in ["chene", "sapin", "bouleau"]:
		_matters[species + "_loin"] = _keep(_leaves(species + "_loin", {"vent": 0.0, "rasant": 0.7, "ombre": Color(0.35, 0.37, 0.4), "soleil": Color.WHITE, "jaunissement": 0.12}), species + "_loin")
		_save(_silhouette(species, full[species + "_1"].get_aabb()), TREES + species + "_loin")
	for k: int in 2:
		_save(_sized(FloreMaker.new(90 + k).shrub([1.5, 1.9][k], [6, 7][k]), 1.0, "chene"), TREES + "buisson_%d" % (k + 1))
	for cell: int in 8:
		var carpet := cell >= 6
		var made := FloreMaker.new(70 + cell).herb(cell, TALL[cell], 4 if carpet else 3, 0.36 if cell == 6 else (0.25 if carpet else 1.0))
		made.surface_set_material(0, _keep(_leaves("herbes", {"vent": 0.09, "rasant": 0.5, "jaunissement": 0.12, "portee": REACH[cell]}), "herbe_%d" % cell))
		_save(made, HERBS + "herbe_%d" % cell)
	var wheat := FloreMaker.new(80).herb(3, 1.15, 2)
	wheat.surface_set_material(0, _keep(_leaves("herbes", {"vent": 0.09, "rasant": 0.4, "soleil": Color(1.0, 0.94, 0.72), "ombre": Color(0.6, 0.55, 0.42), "jaunissement": 0.0}), "ble"))
	_save(wheat, HERBS + "ble")
	_grounds()
	quit()


func _save(what: Resource, path: String) -> void:
	ResourceSaver.save(what, path + ".res", ResourceSaver.FLAG_COMPRESS)
	if what is ArrayMesh:
		@warning_ignore("integer_division")
		print("%s : %d triangles, %.1f m" % [path.get_file(), (what as ArrayMesh).get_faces().size() / 3, (what as ArrayMesh).get_aabb().end.y])


## Un arbre à poser à la main, avec son tronc solide.
func _scene(title: String) -> void:
	var tree := StaticBody3D.new()
	tree.name = title.to_pascal_case()
	var seen := MeshInstance3D.new()
	seen.name = "Mesh"
	seen.mesh = load(TREES + title + ".res")
	tree.add_child(seen)
	var solid := CollisionShape3D.new()
	solid.name = "Tronc"
	var form := CylinderShape3D.new()
	form.radius = 0.27
	form.height = 4.0
	solid.shape = form
	solid.position.y = 2.0
	tree.add_child(solid)
	for part: Node in tree.get_children():
		part.owner = tree
	var packed := PackedScene.new()
	packed.pack(tree)
	ResourceSaver.save(packed, TREES + title + ".tscn")
	tree.free()


func _keep(what: Material, title: String) -> Material:
	ResourceSaver.save(what, MATTERS + title + ".tres")
	return load(MATTERS + title + ".tres")


func _bark(title: String) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = load(PAINT + title + ".png")
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	paint.vertex_color_use_as_albedo = true # la teinte de chaque arbre
	paint.roughness = 1.0
	paint.metallic_specular = 0.1
	return paint


func _leaves(title: String, values: Dictionary) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://decor/flore/feuillage_peint.gdshader")
	paint.set_shader_parameter("dessin", load(PAINT + title + ".png"))
	for key: String in values:
		paint.set_shader_parameter(key, values[key])
	return paint


func _tree(title: String, simple: bool) -> ArrayMesh:
	var row := MODELS[title]
	var species := title.get_slice("_", 0)
	var maker := FloreMaker.new(row[0])
	maker.simple = simple
	var made := maker.fir(row[1], row[3]) if species == "sapin" else maker.broadleaf(row[1], row[3], row[4], row[5], row[6])
	return _sized(made, row[2] / row[1], species)


## Met à l'échelle, et donne ses matières : le bois, puis les feuilles.
func _sized(from: ArrayMesh, big: float, species: String) -> ArrayMesh:
	var made := ArrayMesh.new()
	for k: int in from.get_surface_count():
		var tool := SurfaceTool.new()
		tool.append_from(from, k, Transform3D(Basis.from_scale(Vector3.ONE * big), Vector3.ZERO))
		tool.index()
		tool.set_material(_matters[("ecorce_" if k == 0 else "feuilles_") + species])
		tool.commit(made)
	return made


## Deux vues de l'arbre côte à côte, sans ombre ni soleil : ses vraies couleurs, sur fond vide.
func _photograph(species: String, mesh: ArrayMesh) -> void:
	var box := mesh.get_aabb()
	var side := maxf(box.end.y, maxf(_half(box) * 2.0, 0.1))
	var sheet := Image.create_empty(1024, 512, false, Image.FORMAT_RGBA8)
	var stage := SubViewport.new()
	stage.size = Vector2i(1024, 1024)
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.WHITE
	stage.add_child(world)
	var model := MeshInstance3D.new()
	model.mesh = mesh
	stage.add_child(model)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = side
	camera.look_at_from_position(Vector3(0, side * 0.5, 0) + Vector3(0, sin(0.2), cos(0.2)) * 40.0, Vector3(0, side * 0.5, 0)) # un peu d'en haut : les étages se recouvrent
	stage.add_child(camera)
	for leaves: int in range(1, mesh.get_surface_count()):
		(mesh.surface_get_material(leaves) as ShaderMaterial).set_shader_parameter("rasant", 0.0) # tous les plans, même par la tranche
	for k: int in 2:
		model.rotation.y = k * PI * 0.5
		for _wait: int in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := stage.get_texture().get_image()
		shot.convert(Image.FORMAT_RGBA8)
		shot.fix_alpha_edges()
		shot.resize(512, 512, Image.INTERPOLATE_TRILINEAR)
		sheet.blit_rect(shot, Rect2i(0, 0, 512, 512), Vector2i(k * 512, 0))
	sheet.fix_alpha_edges()
	sheet.save_png(PAINT + species + "_loin.png")
	stage.queue_free()


static func _half(box: AABB) -> float:
	return maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z))


## Deux plans croisés, chacun avec la vue prise de son côté.
func _silhouette(species: String, box: AABB) -> ArrayMesh:
	var side := maxf(box.end.y, _half(box) * 2.0)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 2:
		var right := Vector3.RIGHT if k == 0 else Vector3.BACK # la deuxième vue a été prise après un quart de tour
		for corner: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]:
			tool.set_color(Color(1, 0, 0, 0))
			tool.set_uv(Vector2((corner.x + k) * 0.5, 1.0 - corner.y))
			tool.set_normal((right * (corner.x - 0.5) * 1.6 + Vector3.UP * (0.4 + corner.y)).normalized())
			tool.add_vertex(right * (corner.x - 0.5) * side + Vector3.UP * (corner.y * side - 0.1))
	tool.set_material(_matters[species + "_loin"])
	return tool.commit()


func _grounds() -> void:
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.noise = FastNoiseLite.new()
	(noise.noise as FastNoiseLite).frequency = 0.012
	noise.generate_mipmaps = true
	ResourceSaver.save(noise, MATTERS + "bruit.tres")
	for row: Array in [["sols", "sol"], ["roche_peinte", "roche"]]:
		var paint := ShaderMaterial.new()
		paint.shader = load("res://decor/flore/%s.gdshader" % row[0])
		paint.set_shader_parameter("sols", load(PAINT + "sols.webp"))
		paint.set_shader_parameter("bruit", load(MATTERS + "bruit.tres"))
		ResourceSaver.save(paint, MATTERS + row[1] + ".tres")
