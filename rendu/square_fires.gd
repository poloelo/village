class_name SquareFires
extends Node3D
## Le feu de la place et ses quatre torchères. `heat` : 0 éteint, 1 en plein feu ; WorldLight le règle selon l'heure.
## Ils s'allument l'un après l'autre, le grand feu d'abord.

const HEARTH: Vector3 = Vector3(0, 0, -1.2)
const TORCHES: Array[Vector3] = [Vector3(3.4, 0, 6.6), Vector3(-3.6, 0, 6.4), Vector3(-7.8, 0, -4.4), Vector3(3.6, 0, -6.4)]
const STARTS: Array[float] = [0.08, 0.2, 0.3, 0.4, 0.5] ## la chaleur à laquelle chacun prend
const IRON: Color = Color(0.24, 0.22, 0.24)
const WOOD: Color = Color(0.42, 0.27, 0.17)
const STONE: Color = Color(0.46, 0.45, 0.43)

var heat: float = 0.0:
	set(value):
		heat = value
		_show()
var power: float = 1.0 ## multiplie la lumière

var _flames: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _embers: Array[CPUParticles3D] = []
var _paint := ShaderMaterial.new()


func _ready() -> void:
	_paint.shader = load("res://rendu/shaders/flamme.gdshader")
	_paint.set_shader_parameter(&"bruit", load("res://decor/flore/matieres/bruit.tres"))
	_build_hearth()
	for at: Vector3 in TORCHES:
		_build_torch(at)
	_show()


func _process(_delta: float) -> void:
	if heat <= 0.0:
		return
	var t := Time.get_ticks_msec() * 0.001
	for k: int in _lights.size():
		var beat := 0.88 + 0.08 * sin(t * 9.0 + k * 2.1) + 0.06 * sin(t * 23.0 + k * 5.3)
		_lights[k].light_energy = _lights[k].get_meta(&"base") * level(k) * power * beat


## 0 éteint, 1 en plein feu : 0 le grand feu, puis les torchères.
func level(k: int) -> float:
	return smoothstep(STARTS[k], STARTS[k] + 0.12, heat)


## Où sont les flammes, pour les halos : [endroit, taille].
func spots() -> Array[Array]:
	var made: Array[Array] = []
	for k: int in _lights.size():
		made.append([_lights[k].global_position, 3.4 if k == 0 else 1.5])
	return made


func _show() -> void:
	for k: int in _flames.size(): # les trois premières sont celles du grand feu
		var lit := level(maxi(k - 2, 0))
		_flames[k].visible = lit > 0.02
		_flames[k].scale = Vector3.ONE * float(_flames[k].get_meta(&"size")) * maxf(lerpf(0.35, 1.0, lit), 0.01)
	for k: int in _lights.size():
		_lights[k].visible = level(k) > 0.02
		_embers[k].emitting = level(k) > 0.5
		_embers[k].visible = level(k) > 0.02
	_paint.set_shader_parameter(&"force", 0.6 + 0.4 * heat)


func _build_hearth() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 10: # un cercle de pierres, un lit de bûches en étoile
		var turn := Basis(Vector3.UP, k * TAU / 10.0 + sin(k * 3.7) * 0.08)
		_block(tool, Transform3D(turn, HEARTH + turn * Vector3(0, 0.16, 0.95)), Vector3(0.52, 0.34 + 0.06 * sin(k * 2.3), 0.3), STONE * (0.9 + 0.12 * sin(k * 5.1)))
	for k: int in 6:
		var turn := Basis(Vector3.UP, k * TAU / 6.0 + 0.2) * Basis(Vector3.RIGHT, -0.75)
		_block(tool, Transform3D(turn, HEARTH + Vector3(0, 0.42, 0) + turn * Vector3(0, 0, 0.32)), Vector3(0.17, 0.17, 0.95), WOOD)
	_finish(tool, "Foyer")
	_solid(CylinderShape3D.new(), HEARTH + Vector3(0, 0.35, 0), 1.05, 0.7)
	for row: Array in [[Vector3(0, 0.3, 0), 1.5], [Vector3(0.28, 0.25, 0.12), 0.95], [Vector3(-0.27, 0.25, -0.1), 1.05]]:
		_flame(HEARTH + row[0], row[1])
	_light(HEARTH + Vector3(0, 1.3, 0), 3.2, 17.0, true)
	_ember(HEARTH + Vector3(0, 0.6, 0), 40)


func _build_torch(at: Vector3) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	_block(tool, Transform3D(Basis.IDENTITY, at + Vector3(0, 1.0, 0)), Vector3(0.12, 2.0, 0.12), WOOD)
	for k: int in 3: # un trépied et une corbeille en fer
		var turn := Basis(Vector3.UP, k * TAU / 3.0)
		_block(tool, Transform3D(turn * Basis(Vector3.RIGHT, 0.55), at + turn * Vector3(0, 0.3, 0.17)), Vector3(0.07, 0.7, 0.07), WOOD)
	for k: int in 6:
		var turn := Basis(Vector3.UP, k * TAU / 6.0)
		_block(tool, Transform3D(turn * Basis(Vector3.RIGHT, 0.3), at + Vector3(0, 2.12, 0) + turn * Vector3(0, 0, 0.17)), Vector3(0.045, 0.36, 0.03), IRON)
	_block(tool, Transform3D(Basis.IDENTITY, at + Vector3(0, 1.97, 0)), Vector3(0.24, 0.05, 0.24), IRON)
	_finish(tool, "Torchere")
	_solid(CylinderShape3D.new(), at + Vector3(0, 1.1, 0), 0.12, 2.2)
	_flame(at + Vector3(0, 1.98, 0), 0.75)
	_light(at + Vector3(0, 2.6, 0), 1.7, 9.0, false)
	_ember(at + Vector3(0, 2.2, 0), 10)


static func _block(tool: SurfaceTool, at: Transform3D, size: Vector3, tint: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	tool.set_color(tint)
	for k: int in arrays[Mesh.ARRAY_INDEX]:
		tool.set_normal(at.basis * normals[k])
		tool.set_uv(Vector2.ZERO)
		tool.add_vertex(at * points[k])


func _finish(tool: SurfaceTool, title: String) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = load("res://rendu/shaders/matiere.gdshader")
	paint.set_shader_parameter(&"sommets", true)
	paint.set_shader_parameter(&"sommets_srgb", true)
	tool.set_material(paint)
	var made := MeshInstance3D.new()
	made.name = title
	made.mesh = tool.commit()
	add_child(made, true)


func _solid(form: CylinderShape3D, at: Vector3, radius: float, height: float) -> void:
	form.radius = radius
	form.height = height
	var body := StaticBody3D.new()
	var solid := CollisionShape3D.new()
	solid.shape = form
	solid.position = at
	body.add_child(solid)
	add_child(body)


func _flame(at: Vector3, size: float) -> void:
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE
	sheet.center_offset = Vector3(0, 0.5, 0)
	sheet.material = _paint
	var made := MeshInstance3D.new()
	made.mesh = sheet
	made.transform = Transform3D(Basis.from_scale(Vector3.ONE * size), at)
	made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	made.extra_cull_margin = 1.0
	made.set_meta(&"size", size)
	add_child(made)
	_flames.append(made)


func _light(at: Vector3, energy: float, reach: float, shadows: bool) -> void:
	var made := OmniLight3D.new()
	made.position = at
	made.light_color = Color(1.0, 0.6, 0.27)
	made.omni_range = reach
	made.shadow_enabled = shadows
	made.light_volumetric_fog_energy = 1.6
	made.set_meta(&"base", energy)
	add_child(made)
	_lights.append(made)


func _ember(at: Vector3, count: int) -> void:
	var made := CPUParticles3D.new()
	made.position = at
	made.amount = count
	made.lifetime = 2.6
	made.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	made.emission_sphere_radius = 0.25
	made.direction = Vector3.UP
	made.spread = 18.0
	made.gravity = Vector3(0.15, 0.5, 0)
	made.initial_velocity_min = 0.6
	made.initial_velocity_max = 1.9
	made.scale_amount_min = 0.5
	made.scale_amount_max = 1.0
	made.emitting = false
	var dot := BoxMesh.new()
	dot.size = Vector3.ONE * 0.028
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(3.0, 1.1, 0.25)
	dot.material = paint
	made.mesh = dot
	add_child(made)
	_embers.append(made)
