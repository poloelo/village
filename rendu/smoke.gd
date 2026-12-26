class_name Smoke
extends MeshInstance3D
## La fumée du charbonnier, au-dessus de la forge : un repère qu'on voit par-dessus la forêt, de jour comme de nuit.

const CHIMNEY: Vector3 = Vector3(-1.6, 5.1, -1.7) ## dans la forge
const SIZE: Vector2 = Vector2(48.0, 52.0) ## m

var _paint := ShaderMaterial.new()

@onready var _map: MapWorld = $"../Carte"
@onready var _light: WorldLight = $"../Lumiere"


func _ready() -> void:
	_paint.shader = load("res://rendu/shaders/fumee.gdshader")
	_paint.set_shader_parameter(&"bruit", load("res://decor/flore/matieres/bruit.tres"))
	_paint.render_priority = 1 # après le voile de brume
	var sheet := QuadMesh.new()
	sheet.size = SIZE
	sheet.center_offset = Vector3(0, SIZE.y * 0.5, 0)
	sheet.material = _paint
	mesh = sheet
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = SIZE.x
	_map.finished.connect(_settle)
	_light.refreshed.connect(_tint)
	_light.look_changed.connect(_tint)
	if _map.is_ready:
		_settle()


func _settle() -> void:
	var forge := _map.get_node_or_null("Lieux/Forge") as Node3D
	visible = forge != null and _light.look != null
	if forge != null:
		global_position = forge.global_transform * CHIMNEY


func _tint() -> void:
	visible = _light.look != null and _map.get_node_or_null("Lieux/Forge") != null
	if visible:
		var mood := _light.mood
		var by_night := clampf(mood.stars, 0.0, 1.0)
		var gray := mood.cloud_light.lerp(mood.cloud_shade.darkened(0.25), 0.6) # plus sombre que les nuages : elle s'y détache
		_paint.set_shader_parameter(&"clair", gray.lerp(mood.moon_color.darkened(0.25), by_night * 0.8))
		_paint.set_shader_parameter(&"sombre", mood.cloud_shade.darkened(0.55).lerp(mood.moon_color.darkened(0.62), by_night * 0.8))
		_paint.set_shader_parameter(&"braise", clampf(mood.halo, 0.0, 1.0))
