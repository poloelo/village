class_name RoundHud
extends CanvasLayer
## Salon, chrono, points de vie, jauge de capture et fin de manche.

signal start_pressed(wolf: int)
signal replay_pressed
signal quit_pressed

var _top := Label.new()
var _people := Label.new()
var _alert := Label.new()
var _gauge := ProgressBar.new()
var _panel := PanelContainer.new()
var _patrol := PatrolHud.new()
var _title := Label.new()
var _pick := OptionButton.new()
var _start := Button.new()
var _replay := Button.new()
var _quit := Button.new()
var _listed: Array[int] = []


func _ready() -> void:
	visible = false
	add_child(_patrol)
	for label: Label in [_top, _people, _alert]:
		label.add_theme_constant_override("outline_size", 8)
		label.add_theme_color_override("font_outline_color", Color("1a1410"))
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.grow_horizontal = Control.GROW_DIRECTION_BOTH
		add_child(label)
	_top.add_theme_font_size_override("font_size", 24)
	_top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 64)
	_people.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 100)
	_alert.add_theme_font_size_override("font_size", 22)
	_alert.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 152)
	_gauge.max_value = 1.0
	_gauge.step = 0.01
	_gauge.show_percentage = false
	_gauge.custom_minimum_size = Vector2(320, 18)
	_gauge.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 190)
	_gauge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_gauge)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 340
	_panel.add_child(column)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)
	_pick.focus_mode = Control.FOCUS_NONE
	column.add_child(_pick)
	_start.text = "Lancer la manche"
	_start.focus_mode = Control.FOCUS_NONE
	_start.pressed.connect(func() -> void: start_pressed.emit(_pick.get_selected_id()))
	column.add_child(_start)
	_replay.text = "Rejouer"
	_replay.focus_mode = Control.FOCUS_NONE
	_replay.pressed.connect(replay_pressed.emit)
	column.add_child(_replay)
	_quit.text = "Retour au menu"
	_quit.focus_mode = Control.FOCUS_NONE
	_quit.pressed.connect(quit_pressed.emit)
	column.add_child(_quit)


static func player_name(round_state: Round, id: int) -> String:
	if round_state.session.players.has(id) and round_state.session.players[id].controller is Bot:
		return "Bot %d" % (round_state.order.find(id) + 1)
	if round_state.session.solo.active:
		return "Moi"
	return "Joueur %d%s" % [round_state.order.find(id) + 1, " (hôte)" if id == 1 else ""]


func refresh(state: Round) -> void:
	visible = true
	var host := state.session.is_host()
	var me := state.session.me
	var lobby := state.phase == Round.Phase.LOBBY
	var over := state.phase == Round.Phase.OVER
	_panel.visible = lobby or over
	_pick.visible = lobby and host
	_start.visible = lobby and host
	var late := state.session.loading.size()
	_start.disabled = state.order.size() < 2 or late > 0
	_replay.visible = over and host
	_quit.visible = over and state.session.solo.active
	_patrol.refresh(state)
	var work := 0.0
	if me != null and state.can_work(me):
		work = state.patrol.trips[me.peer].progress
	_gauge.value = maxf(state.capture, work)
	_gauge.visible = _gauge.value > 0.0
	if lobby:
		_title.text = "%d joueur%s sur %d\n%s" % [state.order.size(), "s" if state.order.size() > 1 else "", Session.MAX_PLAYERS,
			"L'hôte choisit le loup..." if not host else ("Qui est le loup ?" if late == 0 else "%d en train de charger la partie..." % late)]
		if _listed != state.order:
			_list_players(state)
	elif over:
		_title.text = state.result + ("" if host else "\nL'hôte peut relancer.")
	_top.text = "" if lobby else _clock(state)
	_people.text = "" if lobby else _scoreboard(state)
	_people.add_theme_font_size_override("font_size", 24 if state.order.size() <= 3 else 17)
	_alert.text = _advice(state, me) if state.phase == Round.Phase.PLAY else ""


func _list_players(state: Round) -> void:
	var before := _pick.get_selected_id()
	_pick.clear()
	for id: int in state.order:
		_pick.add_item(player_name(state, id), id)
	_pick.select(maxi(_pick.get_item_index(before), 0) if before > 0 else 0)
	_listed = state.order.duplicate()


func _clock(state: Round) -> String:
	var seconds := ceili(state.time_left)
	@warning_ignore("integer_division")
	var clock := "Bac à sable" if state.endless else "%d:%02d" % [seconds / 60, seconds % 60]
	if state.patrol != null:
		clock += "     Rondes : %d/%d" % [state.patrol.done, state.patrol.total]
	return clock


## Quatre noms par ligne au plus.
func _scoreboard(state: Round) -> String:
	var parts: Array[String] = []
	for id: int in state.order:
		if id == state.wolf:
			parts.append("%s : LOUP" % player_name(state, id))
		else:
			parts.append("%s : %d PV" % [player_name(state, id), state.hp[id]] if state.hp[id] > 0 else "%s : éliminé" % player_name(state, id))
	var lines: Array[String] = []
	for k: int in range(0, parts.size(), 4):
		lines.append("     ".join(parts.slice(k, k + 4)))
	return "\n".join(lines)


func _advice(state: Round, me: Player) -> String:
	if me == null:
		return "Le loup est assommé ! %.1f s" % state.stun_left if state.stun_left > 0.0 else ""
	if state.is_dead(me):
		return "Éliminé. Tu observes la partie."
	if state.is_wolf(me):
		return "Assommé ! %.1f s" % state.stun_left if state.stun_left > 0.0 else "Tu es le loup : clic gauche pour frapper"
	if state.capture > 0.0:
		return "Capture en cours..."
	if state.can_capture(me):
		return "Maintenez F à deux, dont un avec la corde (%.1f s)" % state.stun_left
	if state.stun_left > 0.0:
		return "Le loup est assommé ! %.1f s" % state.stun_left
	if state.in_respite(me.peer):
		return "Touché ! File, le loup ne peut pas te frapper : %.1f s" % state.respite[me.peer]
	if state.patrol != null and state.patrol.is_there(me.peer, me.global_position):
		if me.carrying:
			return "E : pose d'abord ce que tu tiens"
		var trip := state.patrol.trips[me.peer]
		return "Maintiens F : %s" % (state.patrol.deed(trip, trip.step)[0] as String).to_lower()
	return ""
