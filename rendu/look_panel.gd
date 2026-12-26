class_name LookPanel
extends CanvasLayer
## Panneau du rendu (F4) : look, heure, points de vue, curseurs, enregistrement, avant / après, images par seconde.

const NAMES: Array[String] = ["Avant", "A, peint", "B, PS2", "C, conte", "D, pixel"]
const SPEED: float = 2.0 ## minutes pour un jour entier, quand le temps passe

var _box := PanelContainer.new()
var _looks: Array[Button] = []
var _phases: Array[Button] = []
var _hour := HSlider.new()
var _clock := Label.new()
var _tuning := VBoxContainer.new() ## les curseurs, refaits à chaque look et à chaque moment
var _follow := CheckButton.new()
var _notice := Label.new()
var _shown: Array = [] ## look et moment que les curseurs montrent
var _last: Look ## pour revenir de « Avant »

@onready var _light: WorldLight = $"../Lumiere"
@onready var _views: LookViews = $"../Vues"
@onready var _clockwork: DayClock = $"../Horloge"


func _ready() -> void:
	layer = 20
	visible = false
	_box.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_box.custom_minimum_size.x = 400
	add_child(_box)
	var column := VBoxContainer.new()
	_box.add_child(column)
	_add_line(column, "Rendu (F4 pour cacher)")
	_looks = _add_row(column, NAMES, _choose)
	_add_button(column, "Comparer avant / après", _compare)
	_phases = _add_row(column, Look.PHASES, func(k: int) -> void: _set_hour(LookViews.MOMENTS[k]))
	var time := HBoxContainer.new()
	column.add_child(time)
	_clock.custom_minimum_size.x = 60
	time.add_child(_clock)
	_hour.max_value = 24.0
	_hour.step = 0.05
	_hour.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hour.focus_mode = Control.FOCUS_NONE
	_hour.value_changed.connect(_set_hour)
	time.add_child(_hour)
	var runs := CheckButton.new()
	runs.text = "Le temps passe"
	runs.focus_mode = Control.FOCUS_NONE
	runs.toggled.connect(func(on: bool) -> void:
		_light.day_minutes = SPEED if on else 0.0
		if on:
			_clockwork.follows = false)
	time.add_child(runs)
	_follow.text = "L'heure suit la partie"
	_follow.focus_mode = Control.FOCUS_NONE
	_follow.button_pressed = true
	_follow.toggled.connect(func(on: bool) -> void: _clockwork.follows = on)
	column.add_child(_follow)
	_add_button(column, "Sonner la cloche", ($"../Clocher" as Belfry).ring)
	var dark := HBoxContainer.new()
	column.add_child(dark)
	_add_line(dark, "Nuit, réserve vide")
	var gloom := HSlider.new()
	gloom.max_value = 1.0
	gloom.step = 0.01
	gloom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gloom.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gloom.focus_mode = Control.FOCUS_NONE
	gloom.value_changed.connect(func(value: float) -> void:
		_light.gloom = value
		_light.refresh())
	dark.add_child(gloom)
	var places: Array[String] = []
	for row: Array in LookViews.VIEWS:
		places.append((row[0] as String).get_slice(" ", 0) if row[0] == "Forêt profonde" else (row[0] as String).trim_prefix("La ").trim_prefix("Le ").capitalize())
	places.append("Jouer")
	_add_row(column, places, func(k: int) -> void: _views.look_from(k if k < LookViews.VIEWS.size() else -1))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_tuning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_tuning)
	_add_button(column, "Enregistrer ce look", _save)
	_add_button(column, "Reprendre le look enregistré", _reload)
	_add_button(column, "Mesurer les images par seconde (1 min)", _measure)
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_notice)
	_light.look_changed.connect(_read)
	_read()


func _process(_delta: float) -> void:
	_hour.set_value_no_signal(_light.hour)
	_follow.set_pressed_no_signal(_clockwork.follows)
	_clock.text = "%02d h %02d" % [int(_light.hour), int(fmod(_light.hour, 1.0) * 60.0)]
	if _shown != [_light.look, Look.phase_at(_light.hour)]:
		_read()


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F4:
		visible = not visible
		if visible:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()


## Une heure choisie à la main tient bon : elle ne suit plus la partie.
func _set_hour(value: float) -> void:
	_clockwork.follows = false
	_light.set_hour(value)


func _add_line(column: Control, text: String) -> void:
	var made := Label.new()
	made.text = text
	column.add_child(made)


func _add_button(column: Control, text: String, action: Callable) -> Button:
	var made := Button.new()
	made.text = text
	made.focus_mode = Control.FOCUS_NONE
	made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	made.pressed.connect(action)
	column.add_child(made)
	return made


func _add_row(column: Control, texts: Array[String], action: Callable) -> Array[Button]:
	var row := HBoxContainer.new()
	column.add_child(row)
	var made: Array[Button] = []
	for k: int in texts.size():
		made.append(_add_button(row, texts[k], action.bind(k)))
	return made


func _choose(index: int) -> void:
	_light.set_look(null if index == 0 else load(LookViews.LOOKS[index]))


func _compare() -> void:
	if _light.look != null:
		_last = _light.look
		_light.set_look(null)
	else:
		_light.set_look(_last if _last != null else load(LookViews.LOOKS[4]))


## Refait les curseurs pour le look et le moment en cours.
func _read() -> void:
	var look := _light.look
	var phase := Look.phase_at(_light.hour)
	_shown = [look, phase]
	for k: int in _looks.size():
		_looks[k].disabled = ("" if look == null else look.resource_path) == LookViews.LOOKS[k]
	for k: int in _phases.size():
		_phases[k].disabled = k == phase
	for child: Node in _tuning.get_children():
		child.queue_free()
	if look == null:
		_add_line(_tuning, "La scène d'origine : rien à régler.")
		return
	_add_line(_tuning, "Moment : %s" % Look.PHASES[phase])
	_add_settings(look.mood(phase), Mood.SLIDERS, Mood.COLORS)
	_add_line(_tuning, "Peinture, à toute heure")
	_add_settings(look, Look.SLIDERS, Look.COLORS)
	for row: Array in [[&"volumetric", "Brouillard en volume, rayons"], [&"contact_shadows", "Ombres de contact"], [&"smooth_edges", "Bords lissés"]]:
		var made := CheckBox.new()
		made.text = row[1]
		made.button_pressed = look.get(row[0])
		made.focus_mode = Control.FOCUS_NONE
		made.toggled.connect(_change.bind(look, row[0]))
		_tuning.add_child(made)


func _add_settings(from: Resource, sliders: Array[Array], colors: Array[Array]) -> void:
	for row: Array in sliders:
		var line := _add_setting(row[1])
		var slider := HSlider.new()
		slider.min_value = row[2]
		slider.max_value = row[3]
		slider.step = row[4]
		slider.value = from.get(row[0])
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.focus_mode = Control.FOCUS_NONE
		slider.scrollable = false
		var number := Label.new()
		number.custom_minimum_size.x = 48
		number.text = str(snappedf(slider.value, 0.001))
		slider.value_changed.connect(func(value: float) -> void:
			number.text = str(snappedf(value, 0.001))
			_change(value, from, row[0]))
		line.add_child(slider)
		line.add_child(number)
	for row: Array in colors:
		var line := _add_setting(row[1])
		var pick := ColorPickerButton.new()
		pick.color = from.get(row[0])
		pick.edit_alpha = false
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.focus_mode = Control.FOCUS_NONE
		pick.color_changed.connect(_change.bind(from, row[0]))
		line.add_child(pick)


func _add_setting(text: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 190
	line.add_child(label)
	_tuning.add_child(line)
	return line


func _change(value: Variant, on: Resource, property: StringName) -> void:
	on.set(property, value)
	_light.refresh()


func _save() -> void:
	if _light.look == null:
		return
	var error := ResourceSaver.save(_light.look, _light.look.resource_path)
	_notice.text = "Enregistré : %s" % _light.look.resource_path if error == OK else "Échec : %s" % error_string(error)


func _reload() -> void:
	if _light.look != null:
		_light.set_look(ResourceLoader.load(_light.look.resource_path, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP))
		_notice.text = "Look enregistré repris."


func _measure() -> void:
	var followed := _clockwork.follows
	_clockwork.follows = false # sinon l'heure de la partie reviendrait pendant la mesure
	var table := await _views.measure(func(text: String) -> void: _notice.text = text)
	_clockwork.follows = followed
	_notice.text = table + "\n(copié : colle-le dans la conversation)"
	DisplayServer.clipboard_set(table)
