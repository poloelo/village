class_name PatrolHud
extends Control
## La ronde du joueur : la liste des étapes à gauche, et un repère qui montre où aller.

const MARGIN: float = 70.0 ## px entre le repère et le bord de l'écran

var _list := Label.new()
var _mark := Label.new()


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for label: Label in [_list, _mark]:
		label.add_theme_constant_override("outline_size", 8)
		label.add_theme_color_override("font_outline_color", Color("1a1410"))
		add_child(label)
	_list.position = Vector2(16, 150)
	_list.add_theme_font_size_override("font_size", 18)
	_mark.add_theme_font_size_override("font_size", 18)
	_mark.add_theme_color_override("font_color", Color("ffd27a"))
	_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func refresh(state: Round) -> void:
	var me := state.session.me
	visible = state.patrol != null and state.phase == Round.Phase.PLAY and me != null and not me.is_wolf and not me.dead
	if not visible:
		return
	var trip: Patrol.Trip = state.patrol.trips.get(me.peer)
	_mark.visible = trip != null
	if trip == null:
		_list.text = "Plus de ronde à prendre.\nVa aider l'autre villageois !"
		return
	var lines: Array[String] = ["Ta ronde : %s" % state.patrol.job_name(trip)]
	for step: int in state.patrol.stops(trip).size():
		var sign := "   fait" if step < trip.step else ""
		lines.append("%s %s (%s)%s" % [">" if step == trip.step else "   ", state.patrol.deed(trip, step)[0], state.patrol.place_name(trip, step), sign])
	_list.text = "\n".join(lines)
	_point_at(state.patrol.middle(trip), me.global_position, state.patrol.place_name(trip, trip.step))


## Hors de l'écran ou dans le dos, le repère reste au bord, du bon côté.
func _point_at(at: Vector3, from: Vector3, title: String) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var local := camera.global_transform.affine_inverse() * (at + Vector3.UP * 3.0)
	var spot := camera.unproject_position(at + Vector3.UP * 3.0)
	if local.z > -0.1:
		spot = Vector2(size.x if local.x > 0.0 else 0.0, size.y * 0.5)
	_mark.text = "%s\n%d m" % [title, roundi(from.distance_to(at))]
	_mark.reset_size()
	spot = spot.clamp(Vector2(MARGIN + _mark.size.x * 0.5, 230.0), size - Vector2(MARGIN + _mark.size.x * 0.5, 150.0))
	_mark.position = (spot - _mark.size * 0.5).round()
