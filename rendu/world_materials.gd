class_name WorldMaterials
extends RefCounted
## Donne aux matières du décor les shaders du rendu, le temps de la partie : aucun fichier n'est modifié, `restore` remet tout.

const DIR: String = "res://rendu/shaders/"
const SHADERS: Dictionary[String, String] = {
	"res://decor/flore/sols.gdshader": "sol",
	"res://decor/flore/roche_peinte.gdshader": "roche",
	"res://decor/flore/feuillage_peint.gdshader": "feuillage",
	"res://decor/batiments/bati.gdshader": "bati",
	"res://decor/batiments/vitre.gdshader": "vitre"}

var _shaders: Dictionary[ShaderMaterial, Shader] = {} ## matière -> son shader d'origine
var _surfaces: Array[Array] = [] ## [mesh, surface, matière d'origine]
var _made: Dictionary[StandardMaterial3D, ShaderMaterial] = {}


## Toutes les matières portées sous `root`. Ce qui est déjà changé est passé.
func dress(root: Node) -> void:
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		var mesh: Mesh = null
		if node is MeshInstance3D:
			mesh = (node as MeshInstance3D).mesh
		elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
			mesh = (node as MultiMeshInstance3D).multimesh.mesh
		_change((node as GeometryInstance3D).material_override)
		if mesh == null:
			continue
		for k: int in mesh.get_surface_count():
			var worn := mesh.surface_get_material(k)
			_change(worn)
			var plain := worn as StandardMaterial3D
			if plain != null and plain.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and not plain.uv1_triplanar and mesh is ArrayMesh:
				_surfaces.append([mesh, k, plain])
				(mesh as ArrayMesh).surface_set_material(k, _twin(plain))


func restore() -> void:
	for paint: ShaderMaterial in _shaders:
		paint.shader = _shaders[paint]
	_shaders.clear()
	for row: Array in _surfaces:
		(row[0] as ArrayMesh).surface_set_material(row[1], row[2])
	_surfaces.clear()


func _change(worn: Material) -> void:
	var paint := worn as ShaderMaterial
	if paint != null and paint.shader != null and SHADERS.has(paint.shader.resource_path):
		_shaders[paint] = paint.shader
		paint.shader = load(DIR + SHADERS[paint.shader.resource_path] + ".gdshader")


func _twin(plain: StandardMaterial3D) -> ShaderMaterial:
	if not _made.has(plain):
		var made := ShaderMaterial.new()
		made.shader = load(DIR + "matiere.gdshader")
		made.set_shader_parameter(&"couleur", plain.albedo_color)
		made.set_shader_parameter(&"dessin", plain.albedo_texture)
		made.set_shader_parameter(&"echelle", plain.uv1_scale)
		made.set_shader_parameter(&"decalage", plain.uv1_offset)
		made.set_shader_parameter(&"sommets", plain.vertex_color_use_as_albedo)
		made.set_shader_parameter(&"sommets_srgb", plain.vertex_color_is_srgb)
		if plain.emission_enabled:
			var glow := plain.emission.srgb_to_linear() * plain.emission_energy_multiplier
			made.set_shader_parameter(&"lueur", Vector4(glow.r, glow.g, glow.b, 1.0))
		_made[plain] = made
	return _made[plain]
