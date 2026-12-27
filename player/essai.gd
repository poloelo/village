extends Node3D
## Terrain d'essai du personnage seul : ni réseau, ni manche, ni objets. Ouvrir essai.tscn puis F6.
## F1 : réglages en direct. Test automatique : godot --headless --fixed-fps 60 --path . res://player/essai.tscn -- --check

const RAMPS: Array[float] = [15.0, 25.0, 35.0] ## degrés
const RAMP_LONG: float = 7.0 ## m
const STAIRS_AT := Vector3(-3, 0, -6)
const STEP := Vector2(0.17, 0.3) ## m, hauteur et profondeur d'une marche
const STEPS: int = 10
const GROUND := Color(0.42, 0.5, 0.33)
const STONE := Color(0.6, 0.56, 0.5)

var _panel := PanelContainer.new()

@onready var player: Player = $Player


func _ready() -> void:
	add_child(Course.new())
	var body := StaticBody3D.new()
	add_child(body)
	_box(body, Transform3D(Basis.IDENTITY, Vector3(0, -0.25, 1)), Vector3(44, 0.5, 42), GROUND)
	for k: int in RAMPS.size():
		var tilt := deg_to_rad(RAMPS[k])
		var x := 4.0 + k * 4.0
		var rise := sin(tilt) * RAMP_LONG
		var run := cos(tilt) * RAMP_LONG
		var turned := Basis(Vector3.RIGHT, tilt)
		_box(body, Transform3D(turned, Vector3(x, rise * 0.5, -6 - run * 0.5) - turned.y * 0.25), Vector3(3, 0.5, RAMP_LONG), STONE)
		_box(body, Transform3D(Basis.IDENTITY, Vector3(x, rise * 0.5, -6 - run - 1.5)), Vector3(3, rise, 3), STONE)
	for k: int in STEPS:
		_box(body, Transform3D(Basis.IDENTITY, STAIRS_AT + Vector3(0, STEP.x * (k + 1) * 0.5, -STEP.y * (k + 0.5))), Vector3(3, STEP.x * (k + 1), STEP.y), STONE)
	_box(body, Transform3D(Basis.IDENTITY, STAIRS_AT + Vector3(0, STEP.x * STEPS * 0.5, -STEP.y * STEPS - 1.5)), Vector3(3, STEP.x * STEPS, 3), STONE)
	for k: int in 14: # pierres plates : chaque pied trouve sa hauteur
		_box(body, Transform3D(Basis(Vector3.UP, k * 1.3), Vector3(-9 + (k % 4) * 0.8, 0.03 + (k * 7 % 5) * 0.025, -6 - (k / 4) * 0.9)), Vector3(0.75, 0.06 + (k * 7 % 5) * 0.05, 0.75), STONE)
	_build_panel()
	if OS.get_cmdline_user_args().has("--check") and ResourceLoader.exists("res://tools/perso_check.gd"):
		add_child((load("res://tools/perso_check.gd") as GDScript).new())
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _box(body: StaticBody3D, where: Transform3D, size: Vector3, color: Color) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size
	shape.transform = where
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	(mesh.mesh as BoxMesh).size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = 0.9
	mesh.material_override = paint
	mesh.transform = where
	body.add_child(mesh)


# --- Réglages ------------------------------------------------------------

func _build_panel() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var help := Label.new()
	help.text = "ZQSD marcher · Maj courir · Z deux fois sprinter · Espace sauter (bref : petit saut) · Ctrl s'accroupir ou glisser · F1 réglages · R recommencer · Échap souris"
	help.position = Vector2(12, 8)
	help.add_theme_constant_override(&"outline_size", 6)
	layer.add_child(help)
	_panel.visible = false
	_panel.position = Vector2(12, 40)
	layer.add_child(_panel)
	var column := VBoxContainer.new()
	_panel.add_child(column)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 24)
	column.add_child(grid)
	for setting: Array in Settings.SLIDERS + Settings.SPRINGS:
		_add_slider(grid, setting)
	var save := Button.new()
	save.text = "Enregistrer dans reglages.tres"
	save.focus_mode = Control.FOCUS_NONE
	save.pressed.connect(func() -> void:
		save.text = "Enregistré" if ResourceSaver.save(player.settings, "res://reglages.tres") == OK else "Échec de l'enregistrement")
	column.add_child(save)


func _add_slider(grid: GridContainer, setting: Array) -> void:
	var line := HBoxContainer.new()
	var label := Label.new()
	label.custom_minimum_size.x = 330
	var slider := HSlider.new()
	slider.custom_minimum_size = Vector2(130, 20)
	slider.focus_mode = Control.FOCUS_NONE
	slider.min_value = setting[2]
	slider.max_value = setting[3]
	slider.step = setting[4]
	var show := func(value: float) -> void: label.text = "%s : %s" % [setting[1], String.num(value, 2)]
	slider.value = player.settings.get(setting[0])
	show.call(slider.value)
	slider.value_changed.connect(func(value: float) -> void:
		player.settings.set(setting[0], value)
		show.call(value))
	line.add_child(label)
	line.add_child(slider)
	grid.add_child(line)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match (event as InputEventKey).physical_keycode:
		KEY_F1:
			_panel.visible = not _panel.visible
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if _panel.visible else Input.MOUSE_MODE_CAPTURED
		KEY_R:
			player.place(Vector3(0, 0.05, 2))
