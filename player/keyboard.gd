class_name Keyboard
extends Controller
## Clavier et souris. Touches physiques : ZQSD / WASD, Maj, Espace, Ctrl (glisser en courant, sinon s'accroupir), E (prendre / lâcher),
## F (corde ou capture), clic droit maintenu (lancer), clic gauche (frapper), molette, Échap.

@export var mouse_sensitivity: float = 0.0025

# Un appui plus court qu'un pas physique compte quand même.
var _use_tap: bool = false
var _charge_tap: bool = false
var _charging: bool = false


func think(intent: Intent, _delta: float) -> void:
	var keys := Vector3(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), 0,
		int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
	intent.direction = keys.normalized().rotated(Vector3.UP, intent.yaw)
	intent.run = Input.is_physical_key_pressed(KEY_SHIFT)
	intent.use = _use_tap or Input.is_physical_key_pressed(KEY_F)
	intent.crouch = Input.is_physical_key_pressed(KEY_CTRL)
	_charging = _charging and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	intent.charge = _charge_tap or _charging
	_use_tap = false
	_charge_tap = false


func _unhandled_input(event: InputEvent) -> void:
	var intent := player.intent
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_E: intent.grab = true
			KEY_F: _use_tap = true
			KEY_SPACE: intent.jump = true
			KEY_CTRL: intent.slide = true
	elif event is InputEventMouseMotion and captured:
		intent.yaw = wrapf(intent.yaw - event.relative.x * mouse_sensitivity, -PI, PI)
		intent.pitch = clampf(intent.pitch - event.relative.y * mouse_sensitivity, -1.4, 0.9)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_charging = event.pressed
			_charge_tap = _charge_tap or event.pressed
		elif event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP: player.zoom(1.0 / 1.12)
				MOUSE_BUTTON_WHEEL_DOWN: player.zoom(1.12)
				MOUSE_BUTTON_LEFT:
					if captured:
						intent.strike = true
					else:
						Input.mouse_mode = Input.MOUSE_MODE_CAPTURED # premier clic : reprendre la souris
