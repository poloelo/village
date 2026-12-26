class_name LookViews
extends Node3D
## La scène de test du rendu : quatre points de vue fixes, des figurants pour juger la lisibilité, et la mesure d'images par seconde.

const LOOKS: Array[String] = ["", "res://rendu/looks/peint.tres", "res://rendu/looks/ps2.tres", "res://rendu/looks/conte.tres", "res://rendu/looks/pixel.tres"] ## vide : la scène d'origine
const MOMENTS: Array[float] = [6.4, 13.0, 19.3, 0.0]
## [nom, œil, cible, champ, figurants]. Hauteurs au-dessus du sol. Figurant : [x, z, degrés].
const VIEWS: Array[Array] = [
	["La place", Vector3(9.5, 1.7, 12.0), Vector3(-1.5, 2.2, -3.0), 66.0, [[1.4, 1.2, 30.0], [4.2, 6.6, 200.0], [-9.0, -14.0, 40.0]]],
	["Forêt profonde", Vector3(-30, 1.7, -88), Vector3(-34, 2.0, -77), 68.0, [[-32.6, -80.5, 200.0], [-36.0, -62.0, 180.0]]],
	["Le lac", Vector3(-38.6, 2.3, 64.5), Vector3(-52, 1.6, 53), 70.0, [[-42.5, 57.9, 60.0]]],
	["La mine", Vector3(35.8, 1.9, -72.2), Vector3(41.6, 2.6, -79.5), 70.0, [[40.2, -76.6, 200.0]]],
]
## Trois lanternes de plus que la carte, pour juger la nuit : au bout du ponton, devant la mine, au bord du chemin en forêt. [x, z, degrés, m sous l'eau]
const LANTERNS: Array[Array] = [[-49.6, 58.0, 90.0, 0.7], [38.9, -77.6, 0.0, 0.0], [-34.4, -76.8, 180.0, 0.0]]
const WARM_UP: int = 40 ## images laissées de côté après chaque changement
const MEASURED: float = 1.5 ## s

var view: int = -1 ## -1 : le jeu

var _camera := Camera3D.new()
var _extras: Array[Node3D] = []

@onready var _session: Session = get_parent()
@onready var _map: MapWorld = $"../Carte"
@onready var light: WorldLight = $"../Lumiere"


func _ready() -> void:
	_camera.far = 1500.0
	add_child(_camera)
	await _map.settle()
	for row: Array in LANTERNS:
		var made := (load("res://decor/lieux/lanterne.tscn") as PackedScene).instantiate() as Node3D
		made.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(row[2])), _above(Vector3(row[0], -float(row[3]), row[1])))
		add_child(made)
	light.find_lamps()
	light.set_look(light.look)
	if view < 0 and not _session.running: # derrière le menu : la place. La caméra du joueur prend la suite
		_aim(0)


## Va à un point de vue ; -1 rend la main au jeu.
func look_from(index: int) -> void:
	view = index
	_session.hud.visible = index < 0
	_map.show_names = index < 0
	for extra: Node3D in _extras:
		extra.queue_free()
	_extras.clear()
	if index < 0:
		if _session.me != null:
			(_session.me.find_children("*", "Camera3D", true, false)[0] as Camera3D).make_current()
		else:
			_aim(0)
		return
	_aim(index)
	for place: Array in VIEWS[index][4]:
		_add_extra(Vector3(place[0], 0, place[1]), deg_to_rad(place[2]))


func _aim(index: int) -> void:
	var row := VIEWS[index]
	_camera.fov = row[3]
	_camera.look_at_from_position(_above(row[1]), _above(row[2]))
	_camera.make_current()


func _above(at: Vector3) -> Vector3:
	var shape := _map.shape
	var low := shape.ground(at.x, at.z)
	if _map.map.water[shape.cell_at(at.x, at.z)] == MapBase.Water.LAKE:
		low = maxf(low, shape.lake_level)
	return Vector3(at.x, low + at.y, at.z)


func _add_extra(at: Vector3, turn: float) -> void:
	var made := (load("res://assets/perso/perso_meshy.glb") as PackedScene).instantiate() as Node3D
	made.transform = Transform3D(Basis(Vector3.UP, turn), _above(at))
	add_child(made)
	_extras.append(made)
	var player := made.find_children("*", "AnimationPlayer")[0] as AnimationPlayer
	if player.has_animation("Idle"):
		player.get_animation("Idle").loop_mode = Animation.LOOP_LINEAR
		player.play("Idle")
	light.outline(made)


## Images par seconde de chaque look, à chaque point de vue, à midi et la nuit. Rend un tableau en texte.
func measure(tell: Callable) -> String:
	var before := [view, light.look, light.hour]
	var sync := DisplayServer.window_get_vsync_mode()
	var most := Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var lines: Array[String] = ["%s, %s" % [RenderingServer.get_video_adapter_name(), get_window().size], "Images par seconde, midi / nuit"]
	for path: String in LOOKS:
		var look: Look = null if path == "" else load(path)
		var cells: Array[String] = []
		for k: int in VIEWS.size():
			var pair: Array[String] = []
			for hour: float in [13.0, 0.0]:
				if look == null and hour == 0.0:
					continue # la scène d'origine n'a pas de nuit
				look_from(k)
				light.set_look(look)
				light.set_hour(hour)
				tell.call("Mesure : %s, %s..." % [VIEWS[k][0], "origine" if look == null else look.title])
				pair.append(str(roundi(await _pace())))
			cells.append("%s %s" % [VIEWS[k][0], " / ".join(pair)])
		lines.append("%s : %s" % ["Avant" if look == null else look.title, ", ".join(cells)])
	DisplayServer.window_set_vsync_mode(sync)
	Engine.max_fps = most
	light.set_look(before[1])
	light.set_hour(before[2])
	look_from(before[0])
	return "\n".join(lines)


func _pace() -> float:
	var grass := _map.get_node("Herbe") as MapGrass
	await get_tree().process_frame
	while not grass.is_grown():
		await get_tree().process_frame
	for _k: int in WARM_UP:
		await get_tree().process_frame
	var from := Time.get_ticks_usec()
	var count := 0
	while Time.get_ticks_usec() - from < MEASURED * 1000000.0:
		await get_tree().process_frame
		count += 1
	return count * 1000000.0 / (Time.get_ticks_usec() - from)
