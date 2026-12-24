extends SceneTree
## Fabrique les maisons, l'église, le mobilier de la place et les passerelles dans `decor/batiments/`, avec cottage_maker.gd.
## godot --headless --path . --script res://tools/village/batiments.gd
## Attention : écrase ces scènes. Les matières se règlent dans `decor/batiments/matieres/`.

const Plan := preload("res://tools/village/layout.gd")
const Maker := preload("res://tools/village/cottage_maker.gd")
const DIR: String = "res://decor/batiments/"
## Relief et présence du dessin
const PAINTS: Dictionary[String, Vector2] = {"enduit": Vector2(0.9, 0.85), "bois": Vector2(1.0, 1.0), "pierre": Vector2(1.0, 0.9), "chaume": Vector2(1.3, 1.25), "tuile": Vector2(1.0, 0.9), "toile": Vector2(0.5, 0.8)}


func _init() -> void:
	for matter: String in PAINTS:
		var paint := ShaderMaterial.new()
		paint.shader = load(DIR + "bati.gdshader")
		paint.set_shader_parameter("dessin", load(DIR + "matieres/%s.png" % matter))
		paint.set_shader_parameter("relief", load(DIR + "matieres/%s_relief.png" % matter))
		paint.set_shader_parameter("bruit", load("res://decor/flore/matieres/bruit.tres"))
		paint.set_shader_parameter("profondeur", PAINTS[matter].x)
		paint.set_shader_parameter("force", PAINTS[matter].y)
		ResourceSaver.save(paint, DIR + "matieres/%s.tres" % matter)
	var glass := ShaderMaterial.new()
	glass.shader = load(DIR + "vitre.gdshader")
	ResourceSaver.save(glass, DIR + "matieres/vitre.tres")
	var maker := Maker.new()
	for row: Array in Plan.HOUSES:
		_save(maker.house(row[0], row[3], row[4], [Maker.PLASTER, Maker.CREAM][row[8]], [Maker.THATCH, Maker.OLD_THATCH][row[9]], row[5], row[6], row[7]))
	_save(maker.chapel("Chapelle"))
	_save(maker.well())
	_save(maker.stall("EtalRouge", Maker.BRICK))
	_save(maker.stall("EtalVert", Color(0.38, 0.46, 0.27)))
	_save(maker.hay("Foin"))
	_save(maker.barrels("Tonneaux"))
	_save(maker.woodpile("Bois"))
	_save(maker.cart("Charrette"))
	_save(maker.bridge())
	quit()


func _save(body: StaticBody3D) -> void:
	var title := (body.name as String).to_snake_case()
	for seen: Node in body.find_children("*", "MeshInstance3D", true, false):
		var file := DIR + title + ("" if seen.name == "Mesh" else "_" + (seen.name as String).to_snake_case()) + ".res"
		var mesh := (seen as MeshInstance3D).mesh
		ResourceSaver.save(mesh, file, ResourceSaver.FLAG_COMPRESS)
		(seen as MeshInstance3D).mesh = load(file)
		@warning_ignore("integer_division")
		print("%s, %s : %d triangles, %s" % [title, seen.name, mesh.get_faces().size() / 3, mesh.get_aabb().size.snappedf(0.1)])
	for child: Node in body.find_children("*", "", true, false):
		child.owner = body
	var packed := PackedScene.new()
	packed.pack(body)
	ResourceSaver.save(packed, DIR + title + ".tscn")
	body.free()
