extends Node3D
## Planche contact : toute la végétation et les roches du projet, à la même échelle, avec leur nom et leur nombre de triangles.
## F6 pour l'ouvrir. 1 à 6 : passer d'une rangée à l'autre. Flèches : se déplacer. Molette : zoom.
## Captures : godot --path . tools/flore/planche.tscn -- --out=DOSSIER

const TREES := "res://decor/arbres/"
const MAP := "res://decor/carte/"
const SITES := "res://decor/lieux/"
const PAINTS := "res://decor/textures/"
## [titre, écart entre modèles, hauteur du plus grand, modèles]
const ROWS: Array[Array] = [
	["Feuillus", 6.6, 9.0, [TREES + "chene_1.res", TREES + "chene_2.res", TREES + "chene_3.res", TREES + "chene_4.res", TREES + "bouleau_1.res", TREES + "bouleau_2.res", TREES + "bouleau_3.res"]],
	["Sapins, et silhouettes de loin (au-delà de 75 m)", 6.6, 11.0, [TREES + "sapin_1.res", TREES + "sapin_2.res", TREES + "sapin_3.res", TREES + "sapin_4.res", MAP + "sapin_loin.res", MAP + "chene_loin.res", MAP + "bouleau_loin.res"]],
	["Petites plantes et rochers", 2.7, 2.2, [TREES + "buisson_1.res", TREES + "buisson_2.res", "res://decor/touffe.res", "res://decor/epis.res", MAP + "rocher_1.tscn", MAP + "rocher_2.tscn", MAP + "rocher_3.tscn"]],
	["Falaises", 11.0, 5.0, [MAP + "falaise_1.tscn", MAP + "falaise_2.tscn", MAP + "falaise_3.tscn", MAP + "falaise_4.tscn"]],
	["Végétation prise dans les lieux : roseaux, souches, billot, grumes", 5.0, 2.6, [SITES + "etang.tscn", SITES + "lisiere.tscn", SITES + "coupe.tscn"]],
	["Textures (agrandies)", 3.4, 2.8, [PAINTS + "feuilles_chene.png", PAINTS + "feuilles_bouleau.png", PAINTS + "branche_sapin.png", PAINTS + "herbe.png", PAINTS + "ble.png",
		PAINTS + "paille.png", PAINTS + "grain.png", PAINTS + "sol.png"]]]

var _rows: Array[Node3D] = []
var _spans: Array[Vector2] = [] ## bord gauche et bord droit de chaque rangée

@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	for k: int in ROWS.size():
		_line(k)
	look_at_row(0)
	for text: String in OS.get_cmdline_user_args():
		if text.begins_with("--out="):
			_shoot(text.substr(6))


func _line(row: int) -> void:
	var group := Node3D.new()
	add_child(group)
	_rows.append(group)
	var step: float = ROWS[row][1]
	var man := MeshInstance3D.new() # 1,80 m, pour l'échelle
	man.mesh = CapsuleMesh.new()
	(man.mesh as CapsuleMesh).radius = 0.25
	(man.mesh as CapsuleMesh).height = 1.8
	man.position.y = 0.9
	group.add_child(man)
	_label(group, "1,80 m", 0.0)
	var x := 0.6
	for path: String in ROWS[row][3]:
		var made: Node3D
		var note := path.get_file().get_basename()
		var wide := step
		if path.ends_with(".png"):
			made = _picture(load(path))
			note += "\n%d px" % (load(path) as Texture2D).get_width()
			made.position.y = 1.3
		else:
			made = _model(path)
			var faces := 0
			for node: Node in ([made] + made.find_children("*", "MeshInstance3D", true, false)):
				if node is MeshInstance3D:
					var mesh := (node as MeshInstance3D).mesh
					@warning_ignore("integer_division")
					faces += mesh.get_faces().size() / 3
					wide = maxf(wide, mesh.get_aabb().size.x + 0.8)
			note += "\n%d triangles" % faces
		made.position.x = x + wide * 0.5
		group.add_child(made)
		_label(group, note, made.position.x)
		x += wide
	_spans.append(Vector2(-step * 0.3, x))
	var wide_view := x + step * 0.3
	for node: Node in group.get_children():
		if node is Label3D:
			(node as Label3D).pixel_size = wide_view * 0.00017
			(node as Label3D).position.z = wide_view * 0.06
	var title := _label(group, ROWS[row][0], _spans[row].x, float(ROWS[row][2]) + wide_view * 0.055)
	title.pixel_size = wide_view * 0.00022
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(400, 90)
	ground.position.z = -10.0
	ground.material_override = StandardMaterial3D.new()
	(ground.material_override as StandardMaterial3D).albedo_color = Color(0.42, 0.44, 0.4)
	group.add_child(ground)


func _model(path: String) -> Node3D:
	var made: Resource = load(path)
	if made is PackedScene:
		return (made as PackedScene).instantiate() as Node3D
	var seen := MeshInstance3D.new()
	seen.mesh = made as Mesh
	return seen


func _picture(texture: Texture2D) -> MeshInstance3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = texture
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	var made := MeshInstance3D.new()
	made.mesh = QuadMesh.new()
	(made.mesh as QuadMesh).size = Vector2(2.2, 2.2)
	made.material_override = paint
	return made


func _label(group: Node3D, text: String, x: float, y: float = -0.1) -> Label3D:
	var made := Label3D.new()
	made.text = text
	made.font_size = 96
	made.outline_size = 24
	made.modulate = Color.WHITE
	made.outline_modulate = Color(0.1, 0.08, 0.06)
	made.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	made.no_depth_test = true
	made.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	made.position = Vector3(x, y, 9.0)
	group.add_child(made)
	return made


## Toute la rangée dans la largeur de l'écran ; le sol un peu au-dessus du bas pour laisser la place des noms.
func look_at_row(row: int) -> void:
	for k: int in _rows.size():
		_rows[k].visible = k == row
	var screen := get_viewport().get_visible_rect().size
	var wide := _spans[row].y - _spans[row].x
	_camera.size = maxf(wide * screen.y / screen.x, _tall(row))
	_camera.rotation = Vector3(-0.1, 0, 0)
	_camera.position = Vector3((_spans[row].x + _spans[row].y) * 0.5, 0, 0) - _camera.basis.z * -40.0 + _camera.basis.y * (_camera.size * 0.5 - wide * 0.09)


## Hauteur utile d'une rangée, titre et noms compris.
func _tall(row: int) -> float:
	return float(ROWS[row][2]) + (_spans[row].y - _spans[row].x) * 0.165


func _process(delta: float) -> void:
	var way := Input.get_vector("ui_left", "ui_right", "ui_down", "ui_up")
	_camera.position += Vector3(way.x, way.y, 0) * _camera.size * delta


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.physical_keycode >= KEY_1 and key.physical_keycode < KEY_1 + ROWS.size():
		look_at_row(key.physical_keycode - KEY_1)
	var wheel := event as InputEventMouseButton
	if wheel != null and wheel.pressed and wheel.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_camera.size *= 0.9 if wheel.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1


## Toutes les rangées, l'une sous l'autre, dans une seule image.
func _shoot(folder: String) -> void:
	var strips: Array[Image] = []
	for row: int in ROWS.size():
		look_at_row(row)
		for _k: int in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var useful := mini(int(image.get_height() * _tall(row) / _camera.size), image.get_height())
		strips.append(image.get_region(Rect2i(0, image.get_height() - useful, image.get_width(), useful)))
	var high: int = strips.reduce(func(sum: int, strip: Image) -> int: return sum + strip.get_height() + 6, 0)
	var sheet := Image.create_empty(strips[0].get_width(), high, false, strips[0].get_format())
	var y := 0
	for strip: Image in strips:
		sheet.blit_rect(strip, Rect2i(Vector2i.ZERO, strip.get_size()), Vector2i(0, y))
		y += strip.get_height() + 6
	sheet.save_png(folder.path_join("planche.png"))
	get_tree().quit()
