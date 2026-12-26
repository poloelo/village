class_name Belfry
extends Node3D
## Le clocher : la cloche sonne le soir, on l'entend de toute la carte, et les corbeaux s'envolent, pour qui la voit sans l'entendre.

const ROOM: Vector3 = Vector3(-4.6, 7.4, -2.6) ## la chambre des cloches, dans la chapelle
const STROKES: int = 6
const PACE: float = 2.3 ## s entre deux coups

var _voice := AudioStreamPlayer3D.new()
var _crows := CPUParticles3D.new()
var _ringing: int = 0

@onready var _map: MapWorld = $"../Carte"


func _ready() -> void:
	_voice.stream = load("res://rendu/sons/cloche.ogg")
	_voice.max_polyphony = 5
	_voice.unit_size = 55.0 # porte loin : c'est un signal pour tout le village
	_voice.volume_db = -4.0
	_voice.attenuation_filter_cutoff_hz = 6000.0
	add_child(_voice)
	_build_crows()
	($"../Horloge" as DayClock).bell_rang.connect(ring)
	_map.finished.connect(_settle)
	if _map.is_ready:
		_settle()


func ring() -> void:
	if _ringing > 0 or not visible:
		return
	_ringing = STROKES
	_crows.restart()
	while _ringing > 0 and is_inside_tree():
		_ringing -= 1
		_voice.play()
		await get_tree().create_timer(PACE).timeout


func _settle() -> void:
	var church := _map.get_node_or_null("Lieux/Eglise") as Node3D
	visible = church != null
	if visible:
		global_position = church.global_transform * ROOM


func _build_crows() -> void:
	var wing := QuadMesh.new()
	wing.size = Vector2(1.4, 0.84)
	var paint := ShaderMaterial.new()
	paint.shader = load("res://rendu/shaders/corbeau.gdshader")
	paint.render_priority = 1 # après le voile de brume
	wing.material = paint
	_crows.mesh = wing
	_crows.amount = 22
	_crows.lifetime = 11.0
	_crows.one_shot = true
	_crows.emitting = false
	_crows.explosiveness = 0.86
	_crows.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_crows.emission_sphere_radius = 1.8
	_crows.direction = Vector3(0.45, 1.0, 0.3)
	_crows.spread = 50.0
	_crows.gravity = Vector3(0.25, 0.12, 0.1)
	_crows.initial_velocity_min = 3.0
	_crows.initial_velocity_max = 6.0
	_crows.tangential_accel_min = -0.9
	_crows.tangential_accel_max = 0.9
	_crows.scale_amount_min = 0.7
	_crows.scale_amount_max = 1.15
	_crows.visibility_aabb = AABB(Vector3.ONE * -90.0, Vector3.ONE * 180.0)
	add_child(_crows)
