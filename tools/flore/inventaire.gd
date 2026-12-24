extends SceneTree
## Mesure chaque plante et chaque roche du projet, et compte celles qui sont posées sur les cartes. Résultat en JSON.
## godot --headless --path . --script res://tools/flore/inventaire.gd -- --out DOSSIER

const FOLDERS: Array[String] = ["res://decor/arbres", "res://decor/carte", "res://decor"]
const SKIP: Array[String] = ["passerelle", "sol"]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := {"plantes": [], "cartes": {}}
	for folder: String in FOLDERS:
		for file: String in ResourceLoader.list_directory(folder):
			var title := file.get_basename()
			if SKIP.has(title) or not (file.ends_with(".res") or (folder.ends_with("carte") and file.ends_with(".tscn"))):
				continue
			var made: Resource = load(folder.path_join(file))
			if made is Mesh:
				out.plantes.append(measure(title, folder.path_join(file), made as Mesh))
			elif made is PackedScene:
				var model := (made as PackedScene).instantiate()
				for node: Node in model.find_children("*", "MeshInstance3D"):
					out.plantes.append(measure(title, folder.path_join(file), (node as MeshInstance3D).mesh))
				model.free()
	for scene: String in ["res://carte.tscn", "res://village.tscn"]:
		var world := (load(scene) as PackedScene).instantiate()
		root.add_child(world)
		var map := world.get_node_or_null("Carte")
		while map != null and not map.is_ready:
			await process_frame
		out.cartes[scene] = count(world)
		world.queue_free()
		await process_frame
	var args := OS.get_cmdline_user_args()
	var file := FileAccess.open(args[args.find("--out") + 1].path_join("inventaire.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(out, "  "))
	quit()


## Triangles, taille, matières, et défauts qui se mesurent : normales nulles, UV absents, triangles plats.
static func measure(title: String, path: String, mesh: Mesh) -> Dictionary:
	var box := mesh.get_aabb()
	var made := {"nom": title, "chemin": path, "triangles": 0, "taille": [box.size.x, box.size.y, box.size.z], "bas": box.position.y,
		"surfaces": [], "uv": true, "plats": 0, "normales_nulles": 0, "pixels_par_metre": 0.0, "lod": 0}
	for s: int in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var index: Variant = arrays[Mesh.ARRAY_INDEX]
		var uvs: Variant = arrays[Mesh.ARRAY_TEX_UV]
		var order: PackedInt32Array = index if index != null and not index.is_empty() else PackedInt32Array(range(points.size()))
		made.lod += (RenderingServer.mesh_get_surface(mesh.get_rid(), s).get("lods", []) as Array).size()
		var paint := mesh.surface_get_material(s)
		var picture := _picture(paint)
		var world := 0.0
		var drawn := 0.0
		for k: int in range(0, order.size(), 3):
			var area := (points[order[k + 1]] - points[order[k]]).cross(points[order[k + 2]] - points[order[k]]).length() * 0.5
			made.plats += int(area < 0.00001)
			world += area
			if uvs != null and not uvs.is_empty():
				drawn += absf((uvs[order[k + 1]] - uvs[order[k]]).cross(uvs[order[k + 2]] - uvs[order[k]])) * 0.5
		for n: Vector3 in normals:
			made.normales_nulles += int(n.length() < 0.5)
		var has_uv := drawn > 0.0
		if picture != null and has_uv and world > 0.0:
			made.pixels_par_metre = sqrt(drawn * picture.get_width() * picture.get_height() / world)
		@warning_ignore("integer_division")
		var faces := order.size() / 3
		made.triangles += faces
		made.surfaces.append({"triangles": faces, "matiere": paint.resource_path if paint != null else "", "texture": picture.resource_path if picture != null else "",
			"pixels": picture.get_width() if picture != null else 0, "uv": has_uv})
	return made


static func _picture(paint: Material) -> Texture2D:
	if paint is ShaderMaterial:
		return (paint as ShaderMaterial).get_shader_parameter("dessin") as Texture2D
	return (paint as BaseMaterial3D).albedo_texture if paint is BaseMaterial3D else null


## Combien de fois chaque modèle est posé, en MultiMesh ou seul.
static func count(world: Node) -> Dictionary:
	var made := {}
	for node: Node in world.find_children("*", "GeometryInstance3D", true, false):
		var many := 1
		var mesh: Mesh = null
		if node is MultiMeshInstance3D:
			mesh = (node as MultiMeshInstance3D).multimesh.mesh
			many = (node as MultiMeshInstance3D).multimesh.instance_count
		elif node is MeshInstance3D:
			mesh = (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		var title := mesh.resource_path if mesh.resource_path != "" else "(sans fichier)"
		if not made.has(title):
			made[title] = {"poses": 0, "lots": 0}
		made[title].poses += many
		made[title].lots += 1
	return made
