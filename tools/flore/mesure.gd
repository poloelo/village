extends Node
## Mesure les images par seconde de carte.tscn, au cœur de quatre biomes, à hauteur des yeux.
## Ouvrir mesure.tscn et F6. Le résultat s'affiche à la fin et reste dans user://mesure.txt.
## Synchronisation verticale coupée : le chiffre peut dépasser la fréquence de l'écran.

const PLACES: Dictionary[String, int] = {"Forêt profonde": MapBase.Bio.DEEP, "Forêt claire": MapBase.Bio.FOREST, "Prairie": MapBase.Bio.MEADOW, "Marais": MapBase.Bio.MARSH}
const SECONDS: float = 6.0 ## par biome, pendant un tour complet sur soi-même

var _lines: Array[String] = []


func _ready() -> void:
	var world := (load("res://carte.tscn") as PackedScene).instantiate()
	add_child(world)
	var map: MapWorld = world.get_node("Carte")
	while not map.is_ready:
		await get_tree().process_frame
	for title: String in ["Hud", "Carte/Attente"]:
		if world.has_node(title):
			world.get_node(title).set("visible", false)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var camera := Camera3D.new()
	camera.fov = 70.0
	add_child(camera)
	camera.make_current()
	var screen := get_viewport().get_visible_rect().size
	_lines.append("%s, %d x %d" % [RenderingServer.get_video_adapter_name(), get_window().size.x, get_window().size.y])
	for title: String in PLACES:
		await _turn(camera, title, _heart(map.shape, PLACES[title]))
	var file := FileAccess.open("user://mesure.txt", FileAccess.WRITE)
	file.store_string("\n".join(_lines))
	print("\n".join(_lines))
	var label := Label.new()
	label.text = "\n".join(_lines)
	label.position = screen * 0.1
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_constant_override("outline_size", 10)
	label.add_theme_color_override("font_outline_color", Color("1a1410"))
	add_child(label)
	if OS.get_cmdline_user_args().has("--quitter"):
		get_tree().quit()


func _turn(camera: Camera3D, title: String, at: Vector3) -> void:
	camera.position = at + Vector3.UP * 1.7
	await get_tree().create_timer(1.5).timeout # le temps de compiler les effets
	var times := PackedFloat32Array()
	var faces := 0
	var since := Time.get_ticks_usec()
	var last := since
	while last - since < SECONDS * 1e6 or times.size() < 8:
		camera.rotation.y = (last - since) / (SECONDS * 1e6) * TAU
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		faces = maxi(faces, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	times.sort()
	var mean := (last - since) / 1000.0 / times.size()
	_lines.append("%s : %.0f images/s en moyenne, %.0f au pire (1 %%), %.1f million de triangles au plus" % [title, 1000.0 / mean, 1000.0 / times[int(times.size() * 0.99)], faces / 1e6])


## La case la plus entourée de son propre biome.
func _heart(shape: MapShape, bio: int) -> Vector3:
	var map := shape.map
	var best := 0
	var most := -1
	for i: int in map.n:
		if map.bio[i] != bio:
			continue
		var around := 0
		for d: int in 81:
			var x := i % map.w + d % 9 - 4
			@warning_ignore("integer_division")
			var y := i / map.w + d / 9 - 4
			around += int(map.inside(x, y) and map.bio[map.at(x, y)] == bio)
		if around > most:
			most = around
			best = i
	@warning_ignore("integer_division")
	var at := Vector3(shape.world_x(best % map.w), 0, shape.world_z(best / map.w))
	at.y = shape.ground(at.x, at.z)
	return at
