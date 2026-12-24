extends Node3D
## Les deux essais de style côte à côte : même arbre, mêmes touffes, même palette. Ouvrir essais.tscn et F6.
## 1 à 5 : le milieu. Flèches gauche et droite : tourner. Molette : approcher. V : à hauteur des yeux.
## `-- --out=DOSSIER` enregistre les vues et quitte.

const FOLDER: String = "res://decor/flore/essais/"
const STYLES: Array[String] = ["photo", "peint"]
const TITLES: Array[String] = ["1. Vraies photos, pixelisées", "2. Peint à la main"]
const BIOMES: Array[String] = ["prairie", "foret_claire", "foret_profonde", "alpage", "marais"]
const NAMES: Array[String] = ["Prairie", "Forêt claire", "Forêt profonde", "Alpage", "Marais"]
const GROUNDS: Array[Color] = [Color("4c7320"), Color("22562f"), Color("18334a"), Color("5b8650"), Color("3f4a25")] ## la couleur du pied de l'herbe
const SHADES: Array[Color] = [Color(0.7, 0.72, 0.78), Color(0.55, 0.66, 0.78), Color(0.58, 0.5, 0.9), Color(0.72, 0.76, 0.88), Color(0.66, 0.66, 0.68)]
const HALF: float = 7.5 ## m, du milieu au centre de chaque essai

@onready var _camera: Camera3D = $Camera

var _paints: Dictionary[String, ShaderMaterial] = {} ## "feuilles_photo"…
var _barks: Array[StandardMaterial3D] = []
var _grounds: Array[StandardMaterial3D] = []
var _turn: float = 0.0
var _far: float = 40.0
var _low: bool = false


func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	for k: int in 2:
		_plot(k, (k * 2 - 1) * HALF)
	show_biome(1)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_shoot(arg.trim_prefix("--out="))


func _plot(k: int, x: float) -> void:
	var plot := Node3D.new()
	plot.position.x = x
	add_child(plot)
	for title: String in ["feuilles", "herbe"]:
		var paint := ShaderMaterial.new()
		paint.shader = load("res://decor/flore/plante.gdshader")
		_paints[title + "_" + STYLES[k]] = paint
	_paints["herbe_" + STYLES[k]].set_shader_parameter("rasant", 0.4)
	_paints["herbe_" + STYLES[k]].set_shader_parameter("vent", 0.16)
	var bark := StandardMaterial3D.new()
	bark.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	bark.roughness = 1.0
	bark.metallic_specular = 0.0
	_barks.append(bark)
	var ground := StandardMaterial3D.new()
	ground.roughness = 1.0
	ground.metallic_specular = 0.0
	_grounds.append(ground)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = PlaneMesh.new()
	(floor_mesh.mesh as PlaneMesh).size = Vector2(40.0, 70.0)
	floor_mesh.position = Vector3((k * 2 - 1) * (20.1 - HALF), 0, -14.0)
	floor_mesh.material_override = ground
	plot.add_child(floor_mesh)

	var tree := MeshInstance3D.new()
	tree.mesh = FloreMaker.new(7).oak(10.0) # même graine des deux côtés : le même arbre
	tree.set_surface_override_material(0, bark)
	tree.set_surface_override_material(1, _paints["feuilles_" + STYLES[k]])
	tree.position = Vector3(0, 0, -2.5)
	plot.add_child(tree)

	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var places: Array[Array] = [[], []]
	for _n: int in 420:
		var at := Vector3(dice.randf_range(-7.0, 7.0), 0, dice.randf_range(-7.0, 6.6))
		var size := dice.randf_range(0.55, 1.0)
		var turn := dice.randf() * TAU
		var kind := int(dice.randf() < 0.22)
		if at.distance_to(tree.position) < 0.9 or (at.z > 1.6 and absf(at.x) < 2.4):
			continue # un creux devant, pour la touffe seule
		places[kind].append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(size, size * dice.randf_range(0.85, 1.1), size)), at))
	places[0].append(Transform3D(Basis(Vector3.UP, 0.3), Vector3(-0.9, 0, 4.2)))
	places[1].append(Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.5, 0, 4.2)))
	for kind: int in 2:
		var crowd := MultiMeshInstance3D.new()
		crowd.multimesh = MultiMesh.new()
		crowd.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		crowd.multimesh.mesh = FloreMaker.new(3 + kind).tuft(kind == 1)
		crowd.multimesh.instance_count = places[kind].size()
		for n: int in places[kind].size():
			crowd.multimesh.set_instance_transform(n, places[kind][n])
		crowd.material_override = _paints["herbe_" + STYLES[k]]
		crowd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plot.add_child(crowd)

	var man := MeshInstance3D.new() # 1,80 m, pour l'échelle
	man.mesh = CapsuleMesh.new()
	(man.mesh as CapsuleMesh).radius = 0.25
	(man.mesh as CapsuleMesh).height = 1.8
	man.position = Vector3(2.6, 0.9, 3.0)
	plot.add_child(man)
	var label := Label3D.new()
	label.text = TITLES[k]
	label.font_size = 96
	label.outline_size = 26
	label.outline_modulate = Color("1a1410")
	label.pixel_size = 0.0075
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0, 11.0, -2.5)
	plot.add_child(label)


func show_biome(index: int) -> void:
	for k: int in 2:
		for title: String in ["feuilles", "herbe"]:
			var paint := _paints[title + "_" + STYLES[k]]
			paint.set_shader_parameter("dessin", load(FOLDER + "%s_%s_%s.png" % [title, STYLES[k], BIOMES[index]]))
			paint.set_shader_parameter("ombre", SHADES[index])
		_barks[k].albedo_texture = load(FOLDER + "ecorce_%s_%s.png" % [STYLES[k], BIOMES[index]])
		_grounds[k].albedo_color = GROUNDS[index]
	var deep := index == 2 # la forêt profonde laisse passer moins de soleil
	($Soleil as DirectionalLight3D).light_energy = 0.75 if deep else 1.25
	($Hud/Milieu as Label).text = NAMES[index]


func _process(delta: float) -> void:
	_turn += Input.get_axis("ui_left", "ui_right") * delta
	if _low:
		_camera.position = Vector3(sin(_turn) * 9.0, 1.65, 9.5)
		_camera.rotation = Vector3(0.04, _turn * 0.6, 0)
	else:
		_camera.position = Vector3(sin(_turn), 0, cos(_turn)) * _far + Vector3(0, 1.0 + _far * 0.17, 0)
		_camera.look_at(Vector3(0, 4.2, 0))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed():
		var key := (event as InputEventKey).physical_keycode
		if key >= KEY_1 and key <= KEY_5:
			show_biome(key - KEY_1)
		elif key == KEY_V:
			_low = not _low
			_camera.fov = 60.0 if _low else 25.0
	elif event is InputEventMouseButton and event.is_pressed():
		var button := (event as InputEventMouseButton).button_index
		if button == MOUSE_BUTTON_WHEEL_UP:
			_far = maxf(_far - 2.0, 10.0)
		elif button == MOUSE_BUTTON_WHEEL_DOWN:
			_far = minf(_far + 2.0, 60.0)


func _shoot(folder: String) -> void:
	for k: int in BIOMES.size():
		show_biome(k)
		await _picture(folder.path_join("essai_%s.png" % BIOMES[k]))
	set_process(false)
	show_biome(1)
	_camera.fov = 60.0
	_camera.look_at_from_position(Vector3(0, 1.6, 9.2), Vector3(0, 1.3, 0)) # à hauteur des yeux
	await _picture(folder.path_join("essai_yeux.png"))
	($Hud as CanvasLayer).visible = false
	for k: int in 2: # de près : la touffe seule, puis le tronc et le dessous des branches
		var x := (k * 2 - 1) * HALF
		_camera.look_at_from_position(Vector3(x - 0.2, 1.1, 6.8), Vector3(x - 0.2, 0.7, 4.0))
		await _picture(folder.path_join("essai_touffe_%s.png" % STYLES[k]))
		_camera.look_at_from_position(Vector3(x + 1.6, 1.7, 2.4), Vector3(x, 3.4, -2.5))
		await _picture(folder.path_join("essai_tronc_%s.png" % STYLES[k]))
	get_tree().quit()


func _picture(path: String) -> void:
	for _k: int in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
