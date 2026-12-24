extends Node3D
## Un coin de forêt pour juger l'ambiance « Valve » : végétation peinte, gris-vert, avec le vrai personnage. Ouvrir ambiance.tscn et F6.
## Z Q S D ou flèches : marcher. Souris : regarder. Échap : libérer la souris. 1, 2, 3 : temps couvert, soir, nuit.
## `-- --out=DOSSIER` enregistre les vues et quitte.

const PAINT: String = "res://decor/flore/ambiance/"
const SIZE: float = 90.0 ## m
## Lumière : énergie et couleur du soleil, haut du ciel, horizon et brume, énergie ambiante
const MOODS: Array[Array] = [
	[1.05, Color(1.0, 0.93, 0.8), Color(0.42, 0.5, 0.56), Color(0.66, 0.7, 0.67), 0.85],
	[0.95, Color(1.0, 0.66, 0.38), Color(0.3, 0.36, 0.46), Color(0.68, 0.56, 0.45), 0.6],
	[0.28, Color(0.6, 0.74, 1.0), Color(0.05, 0.08, 0.13), Color(0.12, 0.17, 0.21), 1.0]]

@onready var _camera: Camera3D = $Camera
@onready var _sun: DirectionalLight3D = $Soleil

var _dice := RandomNumberGenerator.new()
var _bumps := FastNoiseLite.new()
var _look := Vector2(0.0, 0.0)


func _ready() -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_dice.seed = 12
	_bumps.seed = 4
	_bumps.frequency = 0.03
	_ground()
	_forest()
	_people()
	set_mood(0)
	_camera.position = Vector3(road(9.0), height(road(9.0), 9.0) + 1.7, 9.0)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			set_process(false)
			_shoot(arg.trim_prefix("--out="))
			return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Milieu du chemin à cette profondeur.
func road(z: float) -> float:
	return sin(z * 0.09) * 3.2


func height(x: float, z: float) -> float:
	var away := smoothstep(1.5, 9.0, absf(x - road(z)))
	return _bumps.get_noise_2d(x, z) * 2.4 * away + away * 0.5 + _bumps.get_noise_2d(x * 4.0, z * 4.0) * 0.12


func _ground() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 120
	var step := SIZE / count
	for j: int in count + 1:
		for i: int in count + 1:
			var x := i * step - SIZE * 0.5
			var z := j * step - SIZE * 0.5
			var gap := absf(x - road(z))
			tool.set_color(Color(smoothstep(4.0, 11.0, gap) * 0.75, 1.0 - smoothstep(0.7, 2.0, gap), 0))
			tool.add_vertex(Vector3(x, height(x, z), z))
	for j: int in count:
		for i: int in count:
			var a := j * (count + 1) + i
			for index: int in [a, a + 1, a + count + 1, a + 1, a + count + 2, a + count + 1]:
				tool.add_index(index)
	tool.generate_normals()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://decor/flore/sol_peint.gdshader")
	paint.set_shader_parameter("mousse", load(PAINT + "sol_mousse.png"))
	paint.set_shader_parameter("feuilles", load(PAINT + "sol_feuilles.png"))
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.noise = FastNoiseLite.new()
	(noise.noise as FastNoiseLite).frequency = 0.012
	noise.generate_mipmaps = true
	paint.set_shader_parameter("bruit", noise)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = tool.commit()
	floor_mesh.material_override = paint
	add_child(floor_mesh)


func _forest() -> void:
	var oaks: Array[Array] = [[], []]
	var firs: Array[Array] = [[], [], []]
	var taken: Array[Vector2] = []
	for at: Vector2 in [Vector2(-5.2, -1.5), Vector2(6.4, -9.0), Vector2(-8.5, -19.0)]: # les chênes du bord du chemin
		taken.append(at)
		oaks[taken.size() % 2].append(_place(at.x, at.y, _dice.randf_range(0.95, 1.15)))
	for _try: int in 900:
		var at := Vector2(_dice.randf_range(-42, 42), _dice.randf_range(-42, 20))
		if absf(at.x - road(at.y)) < 5.0 or taken.any(func(p: Vector2) -> bool: return p.distance_to(at) < 4.6):
			continue
		taken.append(at)
		firs[taken.size() % 3].append(_place(at.x, at.y, _dice.randf_range(0.8, 1.2)))
	for k: int in 2:
		_crowd(FloreMaker.new(31 + k * 5).old_oak(10.5), oaks[k], [_bark("ecorce_chene"), _leaves("feuilles_chene", 0.1, 1.0)], true)
	for k: int in 3:
		_crowd(FloreMaker.new(40 + k).fir([13.0, 16.0, 11.0][k]), firs[k], [_bark("ecorce_sapin"), _leaves("branche_sapin", 0.14, 0.5)], true)
	var tufts: Array[Array] = [[], []]
	for _try: int in 9000:
		var x := _dice.randf_range(-24, 24)
		var z := _dice.randf_range(-30, 14)
		var gap := absf(x - road(z))
		var lush := _bumps.get_noise_2d(x * 2.2 + 90.0, z * 2.2) # des plaques, et des vides entre elles
		if gap < 1.5 or lush < -0.05 + smoothstep(6.0, 14.0, gap) * 0.25:
			continue
		var size := _dice.randf_range(0.45, 0.8) * clampf(0.7 + lush * 1.3 + (gap - 1.5) * 0.12, 0.5, 1.25)
		tufts[int(_dice.randf() < 0.3)].append(_place(x, z, size))
	for k: int in 2:
		_crowd(FloreMaker.new(60 + k).fan(k), tufts[k], [_leaves("herbe", 0.09, 0.5, 0.12)], false)


func _place(x: float, z: float, size: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _dice.randf() * TAU).scaled(Vector3.ONE * size), Vector3(x, height(x, z) - 0.03, z))


func _crowd(mesh: ArrayMesh, places: Array, paints: Array, shadow: bool) -> void:
	for k: int in paints.size():
		mesh.surface_set_material(k, paints[k])
	var made := MultiMeshInstance3D.new()
	made.multimesh = MultiMesh.new()
	made.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	made.multimesh.mesh = mesh
	made.multimesh.instance_count = places.size()
	for k: int in places.size():
		made.multimesh.set_instance_transform(k, places[k])
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(made)


func _leaves(title: String, wind: float, edge: float, yellow: float = 0.25) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://decor/flore/feuillage_peint.gdshader")
	paint.set_shader_parameter("dessin", load(PAINT + title + ".png"))
	paint.set_shader_parameter("vent", wind)
	paint.set_shader_parameter("rasant", edge)
	paint.set_shader_parameter("jaunissement", yellow)
	return paint


func _bark(title: String) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = load(PAINT + title + ".png")
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	paint.roughness = 1.0
	paint.metallic_specular = 0.1
	return paint


func _people() -> void:
	for spot: Array in [[0.9, 3.4, -0.35], [-1.0, -7.5, 0.5]]: # écart au chemin, profondeur, orientation
		var man: Node3D = (load("res://assets/perso/perso_meshy.glb") as PackedScene).instantiate()
		var x: float = road(spot[1]) + spot[0]
		man.position = Vector3(x, height(x, spot[1]), spot[1])
		man.rotation.y = spot[2]
		add_child(man)
		var player: AnimationPlayer = man.find_children("*", "AnimationPlayer", true, false).front()
		if player != null and player.has_animation("Idle"):
			player.play("Idle")


func set_mood(index: int) -> void:
	var mood := MOODS[index]
	_sun.light_energy = mood[0]
	_sun.light_color = mood[1]
	_sun.rotation_degrees = [Vector3(-48, 38, 0), Vector3(-17, 60, 0), Vector3(-42, -40, 0)][index]
	var world: Environment = ($Ambiance as WorldEnvironment).environment
	var sky: ProceduralSkyMaterial = world.sky.sky_material
	sky.sky_top_color = mood[2]
	sky.sky_horizon_color = mood[3]
	sky.ground_horizon_color = mood[3]
	sky.ground_bottom_color = (mood[3] as Color).darkened(0.5)
	world.fog_light_color = mood[3]
	world.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR # celle du ciel met trop de temps à suivre
	world.ambient_light_color = (mood[2] as Color).lerp(mood[3], 0.6)
	world.ambient_light_energy = mood[4]


func _process(delta: float) -> void:
	var way := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	way += Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var move := Vector3(way.x, 0, way.y).limit_length(1.0).rotated(Vector3.UP, _look.x) * delta * 4.0
	_camera.position += move
	_camera.position.x = clampf(_camera.position.x, -30, 30)
	_camera.position.z = clampf(_camera.position.z, -36, 18)
	_camera.position.y = height(_camera.position.x, _camera.position.z) + 1.7
	_camera.rotation = Vector3(_look.y, _look.x, 0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var slide := (event as InputEventMouseMotion).relative * 0.0025
		_look = Vector2(_look.x - slide.x, clampf(_look.y - slide.y, -1.4, 1.4))
	elif event is InputEventMouseButton and event.is_pressed():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventKey and event.is_pressed():
		var key := (event as InputEventKey).physical_keycode
		if key >= KEY_1 and key <= KEY_3:
			set_mood(key - KEY_1)
		elif key == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _shoot(folder: String) -> void:
	var only := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--vue="):
			only = arg.trim_prefix("--vue=")
	var views: Dictionary[String, Array] = { # position, cible, lumière
		"chemin": [Vector3(road(8.0), 1.75, 8.0), Vector3(road(-6.0), 2.4, -6.0), 0],
		"herbe": [Vector3(road(4.5) - 2.2, 1.1, 5.0), Vector3(-5.0, 1.0, -1.0), 0],
		"arbre": [Vector3(-0.5, 1.8, 6.5), Vector3(-5.2, 5.0, -1.5), 0],
		"soir": [Vector3(road(8.0), 1.75, 8.0), Vector3(road(-6.0), 2.4, -6.0), 1],
		"nuit": [Vector3(road(8.0), 1.75, 8.0), Vector3(road(-6.0), 2.4, -6.0), 2]}
	for title: String in views:
		if only != "" and not only.split(",").has(title):
			continue
		set_mood(views[title][2])
		var at: Vector3 = views[title][0]
		_camera.look_at_from_position(at + Vector3.UP * height(at.x, at.z), views[title][1])
		for _k: int in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join("ambiance_%s.png" % title))
	get_tree().quit()
