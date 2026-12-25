class_name Hud
extends CanvasLayer
## Menu de connexion et aides à l'écran, au strict minimum.

signal host_pressed(lag: float)
signal join_pressed(address: String)
signal solo_pressed(kind: Solo.Kind, level: int, crowd: int)

const HELP := "ZQSD : marcher   Maj : courir   Z deux fois : sprinter   Espace : sauter, grimper   Ctrl : s'accroupir, glisser en courant   E : prendre / lâcher   Clic droit : lancer   F : corde, capture, travail   Échap : souris"

var crowd := SpinBox.new() ## joueurs en solo, loup compris

var _menu := VBoxContainer.new()
var _notice := Label.new()
var _status := Label.new()
var _hint := Label.new()
var _charge := ProgressBar.new()
var _stamina := ProgressBar.new()
var _flash_until: int = 0
var _flash_text: String = ""


func _ready() -> void:
	_menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_menu.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_menu.grow_vertical = Control.GROW_DIRECTION_BOTH
	_menu.custom_minimum_size.x = 320
	add_child(_menu)
	_add_solo_menu()
	var online := Label.new()
	online.text = "En ligne"
	_menu.add_child(online)
	var lag := SpinBox.new()
	lag.max_value = 500
	lag.step = 10
	lag.value = float(Session.arg("lag", "0"))
	lag.prefix = "Latence simulée"
	lag.suffix = "ms"
	_menu.add_child(lag)
	var host := Button.new()
	host.text = "Héberger"
	host.pressed.connect(func() -> void: host_pressed.emit(lag.value))
	_menu.add_child(host)
	var address := LineEdit.new()
	address.text = "127.0.0.1"
	address.placeholder_text = "Adresse IP de l'hôte"
	_menu.add_child(address)
	var join := Button.new()
	join.text = "Rejoindre"
	join.pressed.connect(func() -> void: join_pressed.emit(address.text.strip_edges()))
	_menu.add_child(join)
	_menu.add_child(_notice)
	_status.position = Vector2(12, 8)
	add_child(_status)
	for label: Label in [_status, _hint]:
		label.add_theme_constant_override("outline_size", 6)
		label.add_theme_color_override("font_outline_color", Color("1a1410"))
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 60)
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_hint)
	_charge.max_value = 1.0
	_charge.step = 0.01
	_charge.show_percentage = false
	_charge.custom_minimum_size = Vector2(220, 14)
	_charge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 36)
	_charge.visible = false
	add_child(_charge)
	_stamina.max_value = 1.0
	_stamina.step = 0.005
	_stamina.show_percentage = false
	_stamina.custom_minimum_size = Vector2(220, 8)
	_stamina.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 20)
	_stamina.visible = false
	add_child(_stamina)


func _add_solo_menu() -> void:
	var title := Label.new()
	title.text = "Test solo"
	_menu.add_child(title)
	var level := OptionButton.new()
	for text: String in Solo.LEVELS:
		level.add_item("Bots : " + text)
	level.select(1)
	_menu.add_child(level)
	crowd.min_value = 3
	crowd.max_value = Session.MAX_PLAYERS
	crowd.prefix = "Avec"
	crowd.suffix = "joueurs"
	_menu.add_child(crowd)
	for kind: int in Solo.TITLES.size():
		var button := Button.new()
		button.text = Solo.TITLES[kind]
		button.pressed.connect(func() -> void: solo_pressed.emit(kind, level.selected, int(crowd.value)))
		_menu.add_child(button)


func show_menu(text: String) -> void:
	_menu.visible = true
	_notice.text = text
	_status.text = ""
	_hint.text = ""
	_charge.visible = false
	_stamina.visible = false


func show_game() -> void:
	_menu.visible = false


func flash(text: String) -> void:
	_flash_text = text
	_flash_until = Time.get_ticks_msec() + 1500


func refresh(session: Session) -> void:
	var me := session.me
	var role := "Hôte" if session.is_host() else "Invité, aller-retour %d ms" % session.ping_ms
	if session.solo.active:
		_status.text = "%s   F1 : panneau de test   F3 : voler\n%s" % [session.solo.title(), HELP if me != null else "Clic : changer de bot"]
	else:
		_status.text = "%s   %d/%d joueurs   latence simulée %d ms\n%s" % [role, session.players.size(), Session.MAX_PLAYERS, session.lag_ms, HELP]
	_charge.visible = me != null and me.charge >= 0.0
	_stamina.visible = me != null and me.stamina < 1.0 # pleine, elle ne sert à rien
	if me == null:
		_hint.text = ""
		return
	var held := session.held_by(me)
	_charge.value = me.charge
	_stamina.value = me.stamina
	_stamina.modulate = Color(1.0, 0.45, 0.35) if me.is_winded() else Color.WHITE
	if Time.get_ticks_msec() < _flash_until:
		_hint.text = _flash_text
	elif me.flying:
		_hint.text = "Vol   Espace : monter   Ctrl : descendre   Maj : vite   F3 : arrêter"
	elif held != null and held.est_corde and me.target != null:
		_hint.text = "F : attacher à %s" % me.target.title
	elif held != null:
		_hint.text = held.title + (" (lourd)" if held.lourd else "")
	elif me.target != null:
		_hint.text = "E : prendre %s" % me.target.title
	else:
		_hint.text = ""


## F11 : plein écran ou fenêtre.
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode == KEY_F11:
		var full := get_window().mode == Window.MODE_FULLSCREEN
		get_window().mode = Window.MODE_MAXIMIZED if full else Window.MODE_FULLSCREEN
