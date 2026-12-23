class_name MapPanel
extends CanvasLayer
## Panneau de la carte générée (F2) : curseurs, graine, note de chaque critère, vue d'ensemble.
## Au menu ou en solo ; en ligne, chacun doit garder la même carte.

const TRIES: int = 24 ## graines essayées par « Chercher une bonne graine »
const PAUSE: float = 0.5 ## s sans toucher aux curseurs avant de refaire la carte
const BAD := Color(1.0, 0.45, 0.35)
const FAIR := Color(1.0, 0.82, 0.4)
const GOOD := Color(0.6, 0.9, 0.5)
## [propriété, libellé, aide]
const SECTIONS: Dictionary[String, Array] = {
	"Relief": [[&"strata_step", "Hauteur des strates (m)", "Entre deux plateaux."], [&"cliff_width", "Falaises en pente", "Petit : à pic. Grand : talus que l'on peut presque gravir."], [&"strata", "Strates marquées", "0 : pente continue. 1 : plateaux nets, bords à pic."],
		[&"ridges", "Murs de roche", "Crêtes qui traversent la vallée, percées d'un passage."], [&"vertical", "Dénivelé (x)", "Étire toute la carte en hauteur."],
		[&"relief", "Bosses et éperons (x)", ""], [&"cliffs", "Petites falaises (x)", "Mini-falaises, plateaux et creux en plus."],
		[&"mountain", "Montagne", "Ampleur du mont."], [&"terrace", "Terrasse du village (x)", "Zone plate autour de la place."],
		[&"uphill", "Village vers le haut", "Négatif : plutôt vers la vallée."]],
	"Forêt": [[&"forest", "Forêt", "Part visée sur la terre ferme."], [&"deep_forest", "Forêt profonde", "Part visée sur la terre ferme."],
		[&"forest_start", "Premiers arbres (cases)", "Distance de la place, multipliée par l'échelle."], [&"forest_full", "Forêt refermée (cases)", "Distance de la place, multipliée par l'échelle."],
		[&"glades", "Clairière des bâtiments", "En cases."]],
	"Taille et distances": [[&"width", "Largeur (cases de 5 m)", ""], [&"height", "Hauteur (cases de 5 m)", ""],
		[&"scale", "Échelle des distances", "Rapproche ou éloigne tous les lieux."], [&"center", "Centre du village (x)", ""],
		[&"work_min", "Lieux de travail, de", "Cases depuis la place, multipliées par l'échelle."], [&"work_max", "Lieux de travail, à", "Cases depuis la place, multipliées par l'échelle."],
		[&"loops", "Croisements", "Sentiers qui relient les lieux de travail entre eux. 0 : tout part de la place."],
		[&"spread", "Écarter les lieux", "Éloigne les lieux de travail les uns des autres."],
		[&"fields_min", "Champs, de", ""], [&"fields_max", "Champs, à", ""], [&"walnut_min", "Noyeraie, de", ""], [&"walnut_max", "Noyeraie, à", ""],
		[&"far_min", "Prairie reculée, de", ""], [&"far_max", "Prairie reculée, à", ""]],
	"Maisons, lanternes, guets": [[&"house_spacing", "Écart des maisons (x)", ""], [&"homes_center", "Maisons au centre", ""], [&"homes_hamlet", "Maisons du hameau", ""],
		[&"homes_isolated", "Maisons isolées", ""], [&"lanterns", "Lanternes", ""], [&"lantern_gap", "Écart des lanternes", "En cases."],
		[&"natural_posts", "Place des guets", "0 : n'importe où. 1 : au pied d'une falaise. 2 : en haut, au bord."], [&"far_posts", "Guets reculés", ""], [&"post_eye", "Hauteur du guet proche (m)", ""], [&"far_post_eye", "Hauteur des guets reculés (m)", ""]],
}

var _sliders: Dictionary[StringName, HSlider] = {}
var _box := HBoxContainer.new()
var _seed := SpinBox.new()
var _note := Label.new()
var _wrong := Label.new()
var _marks: Dictionary[String, Label] = {}
var _notice := Label.new()
var _auto := CheckBox.new()
var _above := CheckButton.new()
var _view := MapOrbit.new()
var _signs := Node3D.new()
var _search: MapSearch
var _countdown: float = -1.0

@onready var _world: MapWorld = get_parent()
@onready var _session: Session = _world.get_parent()


func _ready() -> void:
	layer = 40
	_view.name = "Vue"
	add_child(_view)
	_signs.visible = false
	add_child(_signs)
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	add_child(_box)
	_add_settings()
	var space := Control.new()
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_child(space)
	_add_result()
	_world.finished.connect(_on_finished)


# --- Construction ----------------------------------------------------------

func _add_column(wide: float) -> VBoxContainer:
	var back := PanelContainer.new()
	back.custom_minimum_size.x = wide
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.09, 0.1, 0.93)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	back.add_theme_stylebox_override(&"panel", style)
	_box.add_child(back)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	back.add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	return column


func _add_settings() -> void:
	var column := _add_column(430)
	for title: String in SECTIONS:
		var fold := FoldableContainer.new()
		fold.title = title
		fold.folded = title != "Relief"
		fold.focus_mode = Control.FOCUS_NONE
		column.add_child(fold)
		var lines := VBoxContainer.new()
		fold.add_child(lines)
		for row: Array in SECTIONS[title]:
			_add_slider(lines, row)
	_auto.text = "Refaire la carte à chaque changement"
	_auto.button_pressed = true
	_auto.focus_mode = Control.FOCUS_NONE
	column.add_child(_auto)
	_add_button(column, "Enregistrer ces réglages", save)
	_add_button(column, "Reprendre les réglages enregistrés", func() -> void:
		_world.settings.take(_world.saved_settings)
		_read()
		_redo())
	_add_button(column, "Revenir aux valeurs de départ", func() -> void:
		_world.settings.take(MapGenSettings.new())
		_read()
		_redo())


func _add_slider(column: Control, row: Array) -> void:
	var line := HBoxContainer.new()
	line.tooltip_text = row[2]
	column.add_child(line)
	var label := Label.new()
	label.text = row[1]
	label.custom_minimum_size.x = 210
	line.add_child(label)
	var slider := HSlider.new()
	var limits := _limits(row[0])
	slider.min_value = limits[0]
	slider.max_value = limits[1]
	slider.step = limits[2]
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.focus_mode = Control.FOCUS_NONE
	slider.scrollable = false # la molette fait défiler le panneau
	line.add_child(slider)
	var number := Label.new()
	number.custom_minimum_size.x = 48
	line.add_child(number)
	slider.value_changed.connect(func(value: float) -> void:
		number.text = str(snappedf(value, 0.01))
		if _world.settings.get(row[0]) != value:
			_world.settings.set(row[0], value)
			if _auto.button_pressed:
				_countdown = PAUSE)
	_sliders[row[0]] = slider


## Les bornes de l'inspecteur : une seule source.
func _limits(property: StringName) -> PackedFloat64Array:
	for info: Dictionary in _world.settings.get_property_list():
		if info.name == property:
			var parts := (info.hint_string as String).split_floats(",")
			return PackedFloat64Array([parts[0], parts[1], parts[2] if parts.size() > 2 else 1.0])
	return PackedFloat64Array([0, 1, 0.01])


func _add_result() -> void:
	var column := _add_column(330)
	var line := HBoxContainer.new()
	column.add_child(line)
	_seed.prefix = "Graine"
	_seed.max_value = 999999999
	_seed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed.value_changed.connect(func(value: float) -> void: _use_seed(int(value)))
	line.add_child(_seed)
	_add_button(line, "Au hasard (R)", _random_seed)
	_add_button(column, "Chercher une bonne graine", _start_search)
	_add_button(column, "Refaire la carte", _redo)
	_above.text = "Vue d'ensemble (V)"
	_above.focus_mode = Control.FOCUS_NONE
	_above.tooltip_text = "Glisser : tourner. Clic droit : déplacer. Molette : zoomer."
	_above.toggled.connect(_show_above)
	column.add_child(_above)
	var names := CheckButton.new()
	names.text = "Nom des lieux"
	names.button_pressed = true
	names.focus_mode = Control.FOCUS_NONE
	names.toggled.connect(func(on: bool) -> void: _world.show_names = on)
	column.add_child(names)
	column.add_child(HSeparator.new())
	_note.add_theme_font_size_override(&"font_size", 26)
	column.add_child(_note)
	for label: Label in [_wrong, _notice]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = 300
	_wrong.modulate = BAD
	column.add_child(_wrong)
	for key: String in MapScore.TITLES:
		var row := HBoxContainer.new()
		column.add_child(row)
		var title := Label.new()
		title.text = MapScore.TITLES[key]
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		_marks[key] = Label.new()
		row.add_child(_marks[key])
	column.add_child(HSeparator.new())
	column.add_child(_notice)


func _add_button(parent: Control, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)


# --- Ouvrir, fermer ----------------------------------------------------------

func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	if key.physical_keycode == KEY_F2 and (_box.visible or _is_allowed()):
		toggle()
	elif _box.visible and not typing and key.physical_keycode == KEY_R:
		_random_seed()
	elif _box.visible and not typing and key.physical_keycode == KEY_V:
		_above.button_pressed = not _above.button_pressed
	else:
		return
	get_viewport().set_input_as_handled()


## Une partie en ligne est ouverte : la carte ne doit pas changer chez un seul joueur.
func _is_allowed() -> bool:
	return _world.is_ready and (_session.solo.active or multiplayer.multiplayer_peer is OfflineMultiplayerPeer)


func toggle() -> void:
	_box.visible = not _box.visible
	var hud := _session.hud
	hud.visible = not _box.visible
	if _box.visible:
		_read()
		_show_result()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_above.button_pressed = _session.me == null # au menu, il n'y a rien d'autre à voir
	else:
		_above.button_pressed = false
		if _session.me != null:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _show_above(on: bool) -> void:
	_view.show_view(on)
	_signs.visible = on
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Réglages ------------------------------------------------------------------

func _read() -> void:
	for property: StringName in _sliders:
		_sliders[property].set_value_no_signal(_world.settings.get(property))
		_sliders[property].value_changed.emit(_sliders[property].value)
	_seed.set_value_no_signal(_world.settings.map_seed)
	_countdown = -1.0


func _process(delta: float) -> void:
	if _box.visible and not _is_allowed() and not _world.is_busy:
		toggle() # une partie en ligne vient de s'ouvrir
	if _countdown > 0.0:
		_countdown -= delta
		if _countdown <= 0.0 and _is_allowed():
			_redo()
	if _search != null:
		_notice.text = "Recherche : %d graines sur %d" % [_search.progress(), TRIES]
		if _search.is_done():
			_end_search()


func _use_seed(value: int) -> void:
	_world.settings.map_seed = value
	_redo()


func _random_seed() -> void:
	_seed.value = randi_range(1, 99999)


func _redo() -> void:
	_countdown = -1.0
	_notice.text = "Calcul de la carte..."
	_world.rebuild()


func save() -> void:
	var file := _world.saved_settings
	file.take(_world.settings)
	var error := ResourceSaver.save(file, file.resource_path)
	_notice.text = "Enregistré dans %s" % file.resource_path.get_file() if error == OK else "Échec de l'enregistrement : %s" % error_string(error)


# --- Chercher une graine ---------------------------------------------------------

func _start_search() -> void:
	if _search != null:
		return
	var seeds := PackedInt32Array()
	for _k: int in TRIES:
		seeds.append(randi_range(1, 99999))
	_search = MapSearch.new()
	_search.start(_world.settings, seeds)


func _end_search() -> void:
	var found := _search.finish()
	_search = null
	if found[0].missing.is_empty() and found[0].broken.is_empty():
		_seed.set_value_no_signal(found[0].seed)
		_use_seed(found[0].seed)
	else:
		_notice.text = "Aucune bonne graine sur %d : ces réglages laissent trop peu de place." % TRIES


func _exit_tree() -> void:
	if _search != null:
		_search.finish()


# --- Résultat ----------------------------------------------------------------------

func _on_finished() -> void:
	_notice.text = ""
	_show_result()
	_place_signs()
	(_session.get_node("YardMap") as MapYard).forget()
	if _session.solo.active:
		await _restart_game()


## La partie solo reprend sur la nouvelle carte, sur le chemin le plus proche : une falaise a pu pousser là où l'on était.
func _restart_game() -> void:
	var at := _session.me.global_position if _session.me != null else Vector3.ZERO
	await (_session.get_node("YardMap") as MapYard).prepare()
	_session.solo.restart()
	if _session.me != null:
		_session.me.place(_world.shape.nearest_road(at) + Vector3.UP * 0.3)
	if _box.visible:
		_session.hud.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if _above.button_pressed:
			_view.camera.make_current()


func _show_result() -> void:
	var map := _world.map
	_note.text = "Note : %s / 100" % snappedf(map.score, 0.1)
	_note.modulate = _shade(map.score / 100.0)
	var lines: Array[String] = []
	if not map.missing.is_empty():
		lines.append("Lieux sans place : " + ", ".join(map.missing.map(func(key: String) -> String: return MapScore.PLACE_NAMES[key])))
	if not _world.shape.homeless.is_empty():
		lines.append("Bâtiments sans terrain : " + ", ".join(_world.shape.homeless))
	if not map.broken.is_empty():
		lines.append("Rondes impossibles : " + ", ".join(map.broken))
	_wrong.text = "\n".join(lines)
	_wrong.visible = not lines.is_empty()
	for key: String in _marks:
		_marks[key].text = "%d %%" % roundi(map.marks[key] * 100.0)
		_marks[key].modulate = _shade(map.marks[key])


static func _shade(mark: float) -> Color:
	return GOOD if mark >= 0.85 else (FAIR if mark >= 0.6 else BAD)


## Le nom de chaque lieu, au-dessus de la carte, pour la vue d'ensemble.
func _place_signs() -> void:
	for old: Node in _signs.get_children():
		old.queue_free()
	var shape := _world.shape
	for key: String in _world.map.places:
		var place := _world.map.places[key]
		if place.get("hidden", false) or place.get("maison", false):
			continue
		var made := Label3D.new()
		made.text = place.nom
		made.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		made.no_depth_test = true
		made.fixed_size = true
		made.pixel_size = 0.0011
		made.font_size = 26
		made.outline_size = 10
		made.modulate = Color(0.5, 0.85, 1.0) if key.begins_with("guet") else Color(1.0, 0.93, 0.8)
		var x := shape.world_x(place.x)
		var z := shape.world_z(place.y)
		made.position = Vector3(x, shape.ground(x, z) + 8.0, z)
		_signs.add_child(made)
