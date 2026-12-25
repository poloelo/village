class_name TestPanel
extends CanvasLayer
## Panneau de test (F1), en solo seulement : réglages en direct, ralenti, bots figés, vol (aussi F3).

const SLOW: float = 0.25

var _box := PanelContainer.new()
var _sliders: Array[HSlider] = []
var _slow := CheckButton.new()
var _freeze := CheckButton.new()
var _fly := CheckButton.new()
var _springs := CheckBox.new()
var _notice := Label.new()

@onready var _solo: Solo = get_parent()
@onready var _session: Session = _solo.get_parent()


func _ready() -> void:
	_box.visible = false
	_box.position = Vector2(12, 100)
	add_child(_box)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 380
	_box.add_child(column)
	_add_grid(column, Settings.SLIDERS)
	var title := Label.new()
	title.text = "Mouvement secondaire"
	column.add_child(title)
	_springs.text = "Ressorts de la tête et des mains"
	_springs.focus_mode = Control.FOCUS_NONE
	_springs.toggled.connect(func(on: bool) -> void: _session.settings.secondary_motion = on)
	column.add_child(_springs)
	_add_grid(column, Settings.SPRINGS)
	column.add_child(HSeparator.new())
	_slow.text = "Ralenti x0,25"
	_slow.toggled.connect(set_slow)
	_freeze.text = "Figer les bots"
	_freeze.toggled.connect(func(on: bool) -> void: Bot.frozen = on)
	_fly.text = "Voler (F3)"
	_fly.toggled.connect(set_fly)
	var toggles := HBoxContainer.new()
	column.add_child(toggles)
	for toggle: CheckButton in [_slow, _freeze, _fly]:
		toggle.focus_mode = Control.FOCUS_NONE
		toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		toggles.add_child(toggle)
	var buttons := GridContainer.new()
	buttons.columns = 2
	column.add_child(buttons)
	_add_works(buttons)
	_add_button(buttons, "Remettre à zéro (joueurs et objets)", func() -> void:
		_solo.restart()
		_show_mouse())
	_add_button(buttons, "Enregistrer mes réglages", save)
	_add_button(buttons, "Reprendre les réglages enregistrés", func() -> void:
		_session.settings.apply(_session.saved_settings.values())
		_read())
	_add_button(buttons, "Retour au menu", _solo.quit)
	column.add_child(_notice)


## Liste des gestes de travail ; bouger ou agir les arrête.
func _add_works(column: Control) -> void:
	var menu := MenuButton.new()
	menu.text = "Jouer un geste…"
	menu.flat = false
	menu.focus_mode = Control.FOCUS_NONE
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for work: Array in PlayerAnim.WORKS:
		menu.get_popup().add_item(work[1])
	menu.get_popup().index_pressed.connect(func(k: int) -> void:
		if _session.me != null:
			_session.me.start_work(PlayerAnim.WORKS[k][0]))
	column.add_child(menu)


func _add_grid(column: Control, settings: Array[Array]) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 24)
	column.add_child(grid)
	for setting: Array in settings:
		_add_slider(grid, setting)


func _add_slider(column: Control, setting: Array) -> void:
	var line := HBoxContainer.new()
	line.custom_minimum_size.x = 380
	var label := Label.new()
	label.text = setting[1]
	label.custom_minimum_size.x = 180
	var slider := HSlider.new()
	slider.min_value = setting[2]
	slider.max_value = setting[3]
	slider.step = setting[4]
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	var number := Label.new()
	number.custom_minimum_size.x = 48
	slider.value_changed.connect(func(value: float) -> void:
		number.text = str(snappedf(value, 0.01))
		_session.settings.set(setting[0], value))
	for part: Control in [label, slider, number]:
		line.add_child(part)
	column.add_child(line)
	_sliders.append(slider)


func _add_button(column: Control, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(button)


func _process(_delta: float) -> void:
	_fly.disabled = _session.me == null # spectateur : personne à faire voler
	_fly.set_pressed_no_signal(_session.me != null and _session.me.flying)
	if not _solo.active and (_box.visible or _slow.button_pressed or _freeze.button_pressed): # partie quittée
		_box.visible = false
		_slow.button_pressed = false
		_freeze.button_pressed = false


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F1 and _solo.active:
		toggle()
		get_viewport().set_input_as_handled()
	elif key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F3 and _solo.active and _session.me != null:
		set_fly(not _session.me.flying)
		get_viewport().set_input_as_handled()


func toggle() -> void:
	_box.visible = not _box.visible
	_notice.text = ""
	if _box.visible:
		_read()
		_show_mouse()
	elif _session.me != null and _session.game.phase == Round.Phase.PLAY:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _show_mouse() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _read() -> void:
	var values := _session.settings.values()
	for k: int in _sliders.size():
		_sliders[k].set_value_no_signal(values[k])
		_sliders[k].value_changed.emit(_sliders[k].value)
	_springs.button_pressed = _session.settings.secondary_motion


## Seulement en solo : en ligne, ce serait tricher.
func set_fly(on: bool) -> void:
	if _solo.active and _session.me != null:
		_session.me.fly(on)


## Moins de pas par seconde plutôt que des pas plus courts : la physique reste la même.
func set_slow(on: bool) -> void:
	Engine.time_scale = SLOW if on else 1.0
	Engine.physics_ticks_per_second = 15 if on else 60


func save() -> void:
	var file := _session.saved_settings
	file.apply(_session.settings.values())
	var error := ResourceSaver.save(file, file.resource_path)
	_notice.text = "Enregistré dans %s" % file.resource_path.get_file() if error == OK \
		else "Échec de l'enregistrement : %s" % error_string(error)
