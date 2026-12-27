class_name StepDust
extends Node3D
## Petits nuages de poussière quand un pied frappe le sol en courant, et à la réception.
## Écoute BodyMotion : les autres joueurs en font donc aussi.

const COUNT: int = 6 ## nuages prêts à servir, à tour de rôle
const FROM_SPEED: float = 2.8 ## m/s ; en marchant, aucune poussière
const COLOR := Color(0.62, 0.55, 0.45, 0.75)

var amount: float = 1.0

var _puffs: Array[CPUParticles3D] = []
var _next: int = 0

static var _mesh: QuadMesh


static func make(model: Node3D, motion: BodyMotion) -> StepDust:
	var made := StepDust.new()
	made.name = "Poussiere"
	made.top_level = true
	made.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	model.add_child(made)
	for k: int in COUNT:
		made._puffs.append(_puff())
		made.add_child(made._puffs[k])
	motion.stepped.connect(made._on_step)
	motion.landed.connect(made._on_land)
	return made


func _on_step(at: Vector3, speed: float) -> void:
	if speed >= FROM_SPEED:
		_blow(at, 5, 0.7 + speed * 0.12, 0.8)


func _on_land(at: Vector3, speed: float) -> void:
	_blow(at, 10, 0.5 + speed * 0.12, 1.1 + speed * 0.15)


func _blow(at: Vector3, grains: int, size: float, spread: float) -> void:
	if amount <= 0.0:
		return
	var puff := _puffs[_next]
	_next = (_next + 1) % COUNT
	puff.global_position = at + Vector3.UP * 0.04
	puff.amount = grains
	puff.scale_amount_min = size * 0.7 * amount
	puff.scale_amount_max = size * 1.2 * amount
	puff.initial_velocity_min = spread * 0.4
	puff.initial_velocity_max = spread
	puff.restart()


static func _puff() -> CPUParticles3D:
	if _mesh == null:
		_mesh = _soft_quad()
	var puff := CPUParticles3D.new()
	puff.emitting = false
	puff.one_shot = true
	puff.local_coords = true # le nuage ne bouge pas ; en coordonnées du monde, il partait de l'origine
	puff.explosiveness = 1.0
	puff.lifetime = 0.55
	puff.mesh = _mesh
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puff.emission_sphere_radius = 0.06
	puff.direction = Vector3.UP
	puff.spread = 85.0
	puff.gravity = Vector3(0, 0.3, 0)
	puff.damping_min = 1.5
	puff.damping_max = 2.5
	puff.scale_amount_curve = Curve.new()
	puff.scale_amount_curve.add_point(Vector2(0.0, 0.35))
	puff.scale_amount_curve.add_point(Vector2(1.0, 1.0))
	puff.color_ramp = Gradient.new()
	puff.color_ramp.set_color(0, COLOR)
	puff.color_ramp.set_color(1, Color(COLOR, 0.0))
	return puff


static func _soft_quad() -> QuadMesh:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://player/poussiere.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.3)
	quad.material = paint
	return quad
