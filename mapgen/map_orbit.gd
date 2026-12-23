class_name MapOrbit
extends Control
## Vue d'ensemble : une caméra qui tourne autour de la carte. Glisser pour tourner, clic droit pour déplacer, molette pour zoomer.

const FAR: float = 1500.0

var camera := Camera3D.new()

var _turn: float = 0.35
var _tilt: float = 0.75
var _back: float = 260.0
var _middle := Vector3.ZERO
var _before: Camera3D
var _fog: Environment


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	camera.far = FAR
	add_child(camera)


func show_view(on: bool) -> void:
	if on == visible:
		return
	visible = on
	if on:
		_before = get_viewport().get_camera_3d()
		_fog = get_viewport().world_3d.environment
		if _fog == null:
			var world := get_tree().root.find_children("*", "WorldEnvironment", true, false)
			_fog = (world[0] as WorldEnvironment).environment if not world.is_empty() else null
		camera.make_current()
		_aim()
	elif is_instance_valid(_before) and _before != camera:
		_before.make_current()
	else:
		camera.clear_current()
	if _fog != null:
		_fog.fog_enabled = not on # vue d'aussi haut, la brume cacherait tout


func _aim() -> void:
	var out := Vector3(sin(_turn) * cos(_tilt), sin(_tilt), cos(_turn) * cos(_tilt))
	camera.look_at_from_position(_middle + out * _back, _middle)
	camera.reset_physics_interpolation()


func _gui_input(event: InputEvent) -> void:
	var move := event as InputEventMouseMotion
	var click := event as InputEventMouseButton
	if move != null and move.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_turn -= move.relative.x * 0.006
		_tilt = clampf(_tilt + move.relative.y * 0.006, 0.12, 1.5)
	elif move != null and move.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		var step := Vector3(-move.relative.x, 0, -move.relative.y).rotated(Vector3.UP, _turn) * _back * 0.0016
		_middle = (_middle + step).clamp(Vector3(-400, -100, -400), Vector3(400, 100, 400))
	elif click != null and click.pressed and click.button_index == MOUSE_BUTTON_WHEEL_UP:
		_back = maxf(_back / 1.12, 25.0)
	elif click != null and click.pressed and click.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		_back = minf(_back * 1.12, 700.0)
	else:
		return
	accept_event()
	_aim()
