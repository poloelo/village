extends SceneTree
## Fabrique le sous-bois dans `decor/flore/sous_bois/` : un maillage par plante, et une scène pour ce qui est solide.
## godot --headless --path . --script res://tools/flore/sous_bois.gd    (images : python3 tools/flore/sous_bois.py)

const Maker := preload("res://tools/flore/sous_bois_maker.gd")
const DIR: String = "res://decor/flore/sous_bois/"


func _init() -> void:
	for row: Array in [["fougere", 34.0, Color(1.0, 0.98, 0.84)], ["ronce", 34.0, Color(1.0, 0.98, 0.88)], ["lierre", 0.0, Color(1.0, 0.99, 0.88)], ["fleurs", 34.0, Color(1.0, 0.98, 0.9)]]:
		var paint := ShaderMaterial.new()
		paint.shader = load("res://decor/flore/feuillage_peint.gdshader")
		paint.set_shader_parameter("dessin", load(DIR + row[0] + ".png"))
		paint.set_shader_parameter("portee", row[1])
		paint.set_shader_parameter("soleil", row[2])
		paint.set_shader_parameter("vent", 0.02 if row[0] == "lierre" else 0.06)
		paint.set_shader_parameter("rasant", 0.35)
		paint.set_shader_parameter("jaunissement", 0.0 if row[0] == "fleurs" else 0.2)
		ResourceSaver.save(paint, "res://decor/flore/matieres/%s.tres" % row[0])
	var maker := Maker.new()
	for made: StaticBody3D in [maker.fern("Fougere1", 11, 0.95), maker.fern("Fougere2", 14, 1.25), maker.fern("Fougere3", 8, 0.65),
			maker.bramble("Ronce1", 12, 0.95), maker.bramble("Ronce2", 17, 1.25),
			maker.flowers("Digitale", 0, 1.15, 4), maker.flowers("Marguerite", 1, 0.62, 7), maker.flowers("Lavande", 2, 0.6, 8), maker.flowers("Coquelicot", 3, 0.62, 7),
			maker.ivy_wall("LierreMur", 2.4, 2.6), maker.ivy_trunk("LierreTronc", 0.3, 3.2),
			maker.stump("Souche1", 0.34, 0.5, "ecorce_chene"), maker.stump("Souche2", 0.24, 0.85, "ecorce_sapin"),
			maker.log_down("Tronc1", 4.6, 0.34, "ecorce_chene", false), maker.log_down("Tronc2", 3.4, 0.26, "ecorce_sapin", true), maker.log_down("Tronc3", 3.8, 0.2, "ecorce_bouleau", false),
			maker.dead_tree("ArbreMort1", 7.5, 0.24), maker.dead_tree("ArbreMort2", 5.2, 0.2),
			maker.mushrooms("Amanites", 0, 6), maker.mushrooms("Cepes", 1, 5), maker.mushrooms("Trompettes", 2, 9),
			maker.lilies("Nenuphars1", 11), maker.lilies("Nenuphars2", 6), maker.pebbles("Galets1", 16, 0.3), maker.pebbles("Galets2", 9, 0.5), maker.litter("Feuilles")]:
		save(made, DIR)
	quit()


## Une scène, ou juste le maillage si rien n'est solide.
static func save(body: StaticBody3D, dir: String) -> void:
	var title := (body.name as String).to_snake_case()
	var solid := not body.find_children("*", "CollisionShape3D", true, false).is_empty()
	for node: Node in body.find_children("*", "MeshInstance3D", true, false):
		var seen := node as MeshInstance3D
		var file := dir + title + ("" if seen.name == "Mesh" else "_" + (seen.name as String).to_snake_case()) + ".res"
		ResourceSaver.save(seen.mesh, file, ResourceSaver.FLAG_COMPRESS)
		@warning_ignore("integer_division")
		print("%s : %d triangles, %s" % [title, seen.mesh.get_faces().size() / 3, seen.mesh.get_aabb().size.snappedf(0.1)])
		seen.mesh = load(file)
	if solid:
		for child: Node in body.find_children("*", "", true, false):
			child.owner = body
		var packed := PackedScene.new()
		packed.pack(body)
		ResourceSaver.save(packed, dir + title + ".tscn")
	body.free()
