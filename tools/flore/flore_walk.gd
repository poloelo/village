class_name FloreWalk
extends Node3D
## Base des promenades d'essai : marcher (ZQSD, souris), changer la lumière (1, 2, 3), prendre des vues.
## `-- --out=DOSSIER [--vue=nom,nom]` enregistre les vues et quitte.

const PAINT: String = "res://decor/flore/ambiance/"
## Lumière : énergie et couleur du soleil, haut du ciel, horizon et brume, énergie ambiante
const MOODS: Array[Array] = [
	[1.05, Color(1.0, 0.93, 0.8), Color(0.42, 0.5, 0.56), Color(0.66, 0.7, 0.67), 0.85],
	[0.95, Color(1.0, 0.66, 0.38), Color(0.3, 0.36, 0.46), Color(0.68, 0.56, 0.45), 0.6],
	[0.28, Color(0.6, 0.74, 1.0), Color(0.05, 0.08, 0.13), Color(0.12, 0.17, 0.21), 1.0]]

@onready var _camera: Camera3D = $Camera
@onready var _sun: DirectionalLight3D = $Soleil

var views: Dictionary[String, Array] = {} ## position, cible, lumière ; y compté depuis le sol pour la position
var _dice := RandomNumberGenerator.new()
var _look := Vector2.ZERO
var _limits := Rect2()


## Hauteur du sol, à redéfinir.
func height(_x: float, _z: float) -> float:
	return 0.0


## À appeler quand le décor est posé.
func start(at: Vector3, limits: Rect2) -> void:
	get_viewport().msaa_3d = Viewport.MSAA_4X
	_limits = limits
	set_mood(0)
	_camera.position = at + Vector3.UP * (height(at.x, at.z) + 1.7)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			set_process(false)
			_shoot(arg.trim_prefix("--out="))
			return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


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
	_camera.position.x = clampf(_camera.position.x, _limits.position.x, _limits.end.x)
	_camera.position.z = clampf(_camera.position.z, _limits.position.y, _limits.end.y)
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
	for title: String in views:
		if only != "" and not only.split(",").has(title):
			continue
		set_mood(views[title][2])
		var at: Vector3 = views[title][0]
		_camera.look_at_from_position(at + Vector3.UP * height(at.x, at.z), views[title][1])
		for _k: int in 2:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(folder.path_join("%s_%s.png" % [name.to_lower(), title]))
	get_tree().quit()
