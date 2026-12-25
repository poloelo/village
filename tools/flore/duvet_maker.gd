extends SceneTree
## Fabrique les touffes d'herbe duveteuses (mesh et matière) dans `decor/flore/duvet/`, d'après les dessins de duvet.py.
## godot --headless --path . --script res://tools/flore/duvet_maker.gd

const DIR: String = "res://decor/flore/duvet/duvet_%d"
const REACH: Array[float] = [40.0, 40.0, 46.0, 46.0, 46.0, 34.0, 30.0, 27.0] ## m, distance où chacune a disparu
## Largeur et hauteur (m), puis couleurs : pied (celle du sol), cœur, pointes, fleurs
const HERBS: Array[Array] = [
	[0.8, 0.8, "50492f", "47502f", "727a48", "a3945a", "a3945a"],
	[0.85, 0.78, "50492f", "434f33", "69744a", "a3945a", "a3945a"],
	[0.95, 1.2, "57572f", "535f33", "858650", "b89a58", "94714a"],
	[0.95, 1.12, "57572f", "5f6338", "95885a", "bfa673", "a5855a"],
	[0.85, 1.4, "403e2a", "435834", "6d7c48", "6b432b", "6b432b"],
	[0.95, 0.68, "363f2a", "364a3b", "586d52", "a3945a", "a3945a"],
	[0.95, 0.42, "57572f", "535f33", "7d8449", "c9a54c", "a898b8"],
	[0.95, 0.28, "443f2c", "414f30", "626f46", "a3945a", "a3945a"]]

var _tool: SurfaceTool


func _init() -> void:
	for n: int in HERBS.size():
		var row: Array = HERBS[n]
		var paint := ShaderMaterial.new()
		paint.shader = load("res://rendu/shaders/duvet.gdshader")
		paint.set_shader_parameter(&"dessin", load(DIR % n + ".png"))
		for k: int in 5:
			paint.set_shader_parameter([&"pied", &"coeur", &"pointe", &"fleur_a", &"fleur_b"][k], Color(row[k + 2]))
		paint.set_shader_parameter(&"portee", REACH[n])
		ResourceSaver.save(paint, DIR % n + ".tres")
		var made := _tuft(n, row[0], row[1])
		made.surface_set_material(0, load(DIR % n + ".tres"))
		ResourceSaver.save(made, DIR % n + ".res", ResourceSaver.FLAG_COMPRESS)
		@warning_ignore("integer_division")
		print("duvet_%d : %d triangles" % [n, made.get_faces().size() / 3])
	quit()


## Deux plans croisés au milieu, et trois plus courts autour qui penchent vers dehors : une boule, pas des feuilles de papier.
func _tuft(n: int, wide: float, high: float) -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 90 + n
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 2 if high > 0.6 else 1
	for k: int in 2:
		var out := Vector3.BACK.rotated(Vector3.UP, k * PI / 2.0 + dice.randf_range(-0.2, 0.2))
		_card(Vector3.ZERO, out, wide, high, high * dice.randf_range(-0.12, 0.12), k % 2, steps)
	for k: int in 3:
		var out := Vector3.BACK.rotated(Vector3.UP, 0.7 + k * TAU / 3.0 + dice.randf_range(-0.25, 0.25))
		_card(out * wide * 0.27, out, wide * 0.92, high * dice.randf_range(0.66, 0.8), minf(high, 0.8) * 0.36, (k + 1) % 2, steps)
	return _tool.commit()


func _card(from: Vector3, out: Vector3, wide: float, high: float, lean: float, drawing: int, steps: int) -> void:
	var side := out.cross(Vector3.UP)
	for step: int in steps:
		for corner: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(1, 0)]:
			var up := (corner.y + step) / steps
			var across := (corner.x - 0.5) * wide * lerpf(0.78, 1.0, minf(up * 2.0, 1.0)) # le pied est plus étroit
			_tool.set_color(Color(up, 0, 0, up * up))
			_tool.set_uv(Vector2((corner.x + drawing) * 0.5, 1.0 - up))
			_tool.set_normal((Vector3.UP + (from + side * across) * 0.9).normalized()) # la lumière du sol, un peu bombée
			_tool.add_vertex(from + side * across + Vector3.UP * (high * up) + out * lean * up * up)
