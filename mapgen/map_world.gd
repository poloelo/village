class_name MapWorld
extends Node3D
## La carte générée, posée dans la scène : sol, roches, forêt, eau, ponts. Le calcul tourne dans un autre fil,
## derrière un écran d'attente. L'herbe pousse autour du joueur (MapGrass). Les roches viennent des scènes de `decor/carte/` : les remplacer suffit.

signal finished

const DIR: String = "res://decor/carte/"
const TREES: String = "res://decor/flore/arbres/"
const MATTERS: String = "res://decor/flore/matieres/"
const NEAR: float = 34.0 ## m, au-delà les arbres sont allégés
const SHADE: float = 55.0 ## m, au-delà un arbre ne fait plus d'ombre
const FAR: float = 78.0 ## m, au-delà ce sont des silhouettes : une photo sur deux plans croisés
const EDGE: float = 1.0 ## cases entre le mur invisible et le bord

@export var saved_settings: MapGenSettings ## le fichier ; le panneau F2 y enregistre
@export var decorated: bool = false ## sous-bois, objets et brume : voir MapDecor
## Le mesh de roche du mont, origine au milieu de la place. Vide : une masse provisoire.
@export var massif_scene: PackedScene

var settings: MapGenSettings ## valeurs en cours
var show_names: bool = true: ## le nom de chaque lieu, au-dessus de lui
	set(value):
		show_names = value
		if has_node("Noms"):
			(get_node("Noms") as Node3D).visible = value
var map: MapGenerator
var shape: MapShape
var is_ready: bool = false ## une carte est posée
var is_busy: bool = false ## une autre se calcule

var _ground: MapGround
var _decor: MapDecor
var _parts: Dictionary[Vector2i, Dictionary] = {}
var _rocks: Array[Array] = []
var _plants: Dictionary[Vector2i, Dictionary] = {}
var _far_plants: Dictionary[Vector2i, Dictionary] = {}
var _massif := PackedVector3Array()
var _horizon := PackedVector3Array()
var _trunks: Dictionary[int, CylinderShape3D] = {}
var _again: bool = false


func _ready() -> void:
	if settings == null:
		settings = saved_settings.copy() if saved_settings != null else MapGenSettings.new()
		settings.map_seed = int(Session.arg("graine", str(settings.map_seed)))
	if get_parent() is Session:
		var panel := MapPanel.new()
		panel.name = "Reglages"
		add_child(panel, false, INTERNAL_MODE_BACK)
	rebuild()


## Hauteur du sol, chemins et talus compris.
func ground_at(x: float, z: float) -> float:
	return shape.ground(x, z)


## Attend que la carte soit posée.
func settle() -> void:
	while is_busy or not is_ready:
		await get_tree().process_frame


## Passe à la carte de l'hôte, sauf si c'est déjà la même.
func use(wanted: MapGenSettings) -> void:
	if is_busy or not is_ready or map.o.pack() != wanted.pack():
		settings.take(wanted)
		rebuild(true)
	await settle()


## De quoi vérifier que deux PC ont la même carte : le calcul au bit près, puis la place de chaque bâtiment.
func proof() -> Array:
	var spots := PackedVector3Array()
	for site: Dictionary in shape.sites:
		spots.append((site.at as Transform3D).origin)
	return [hash([map.hm, map.bio, map.water, map.road]), spots]


func agrees(other: Array) -> bool:
	var mine := proof()
	if other.size() != 2 or mine[0] != other[0] or mine[1].size() != other[1].size():
		return false
	for k: int in mine[1].size():
		if mine[1][k].distance_to(other[1][k]) > 0.3:
			return false
	return true


## Fabrique la carte des réglages en cours. L'ancienne reste en place pendant le calcul, cachée si `hidden`.
func rebuild(hidden: bool = false) -> void:
	if is_busy:
		_again = true # les réglages ont encore changé : on recommencera
		return
	is_busy = true
	MapSites.measure()
	if decorated:
		MapDecor.measure()
	var wait: CanvasLayer = null if is_ready and not hidden else _show_wait()
	while true:
		_again = false
		var made: Array = []
		var task := WorkerThreadPool.add_task(_compute.bind(settings.copy(), made))
		while not WorkerThreadPool.is_task_completed(task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(task)
		if _again:
			continue
		map = made[0]
		shape = made[1]
		break
	is_ready = false
	for child: Node in get_children():
		if child != wait:
			remove_child(child)
			child.queue_free()
	_build_ground()
	_build_rocks()
	_build_plants(_plants, true)
	_build_plants(_far_plants, false)
	_build_water()
	_build_decks()
	_build_sites()
	_build_edge()
	_build_grass()
	if _decor != null:
		_decor.build(self)
	_set_starts()
	if wait != null:
		wait.queue_free()
	is_ready = true
	is_busy = false
	finished.emit()


func _show_wait() -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "Attente"
	layer.layer = 50
	var back := ColorRect.new()
	back.color = Color(0.1, 0.12, 0.1)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(back)
	var text := Label.new()
	text.text = "Fabrication de la carte..."
	text.set_anchors_preset(Control.PRESET_FULL_RECT)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	layer.add_child(text)
	add_child(layer)
	return layer


# --- Calcul, dans un autre fil --------------------------------------------

## Ne touche ni à `map` ni à `shape`, que le jeu lit encore.
func _compute(from: MapGenSettings, made: Array) -> void:
	var new_map := MapGenerator.make(from)
	var new_shape := MapShape.new(new_map)
	made.append_array([new_map, new_shape])
	_decor = MapDecor.new(new_shape) if decorated else null # avant le sol : la terre est tassée autour des objets
	_ground = MapGround.new(new_shape)
	var dice := MapNoise.Dice.new(from.map_seed + 1)
	_rocks = MapRocks.place(new_shape, dice)
	_plants = MapForest.plant(new_shape, dice)
	_far_plants = MapForest.plant_beyond(_ground, dice)
	if _decor != null:
		_decor.sow(_plants)
	_massif = _ground.massif()
	_horizon = _ground.horizon()
	_parts.clear()
	var count := _ground.chunks()
	for z: int in count.y:
		for x: int in count.x:
			_parts[Vector2i(x, z)] = _ground.chunk(x, z)


# --- Sol -------------------------------------------------------------------

func _group(title: String) -> Node3D:
	var made := Node3D.new()
	made.name = title
	add_child(made)
	return made


func _build_ground() -> void:
	var group := _group("Terrain")
	for home: Vector2i in _parts:
		var part := _parts[home]
		if part.is_empty():
			continue
		var body := StaticBody3D.new()
		body.name = "Sol_%d_%d" % [home.x, home.y]
		group.add_child(body)
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, part.arrays)
		mesh.surface_set_material(0, load(MATTERS + "sol.tres"))
		var seen := MeshInstance3D.new()
		seen.name = "Mesh"
		seen.mesh = mesh
		body.add_child(seen)
		var solid := CollisionShape3D.new()
		solid.name = "Forme"
		var field := HeightMapShape3D.new()
		field.map_width = MapGround.CHUNK + 1
		field.map_depth = MapGround.CHUNK + 1
		field.map_data = part.solid
		solid.shape = field
		solid.position = part.at
		solid.scale = Vector3.ONE * MapShape.STEP
		body.add_child(solid)
	_parts.clear()
	if massif_scene != null:
		add_child(massif_scene.instantiate())
	elif not _massif.is_empty():
		var body := StaticBody3D.new()
		body.name = "Massif"
		body.add_to_group("infranchissable")
		add_child(body)
		body.add_child(_faceted(_massif, load(MATTERS + "roche.tres")))
		var solid := CollisionShape3D.new()
		solid.name = "Forme"
		solid.shape = ConcavePolygonShape3D.new()
		(solid.shape as ConcavePolygonShape3D).set_faces(_massif)
		body.add_child(solid)
	var far := _faceted(_horizon, load(MATTERS + "sol.tres"), Color(0, 1, 0, 0)) # de la forêt profonde
	far.name = "Horizon"
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(far)


func _faceted(faces: PackedVector3Array, material: Material, tint: Color = Color.WHITE) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	tool.set_color(tint)
	for at: Vector3 in faces:
		tool.add_vertex(at)
	tool.generate_normals()
	tool.set_material(material)
	var made := MeshInstance3D.new()
	made.name = "Mesh"
	made.mesh = tool.commit()
	return made


## Un mur invisible tout autour ; personne ne l'escalade.
func _build_edge() -> void:
	var wall := StaticBody3D.new()
	wall.name = "Bord"
	wall.add_to_group("infranchissable")
	add_child(wall)
	var low := Vector3(shape.world_x(EDGE), 0, shape.world_z(EDGE))
	var top := Vector3(shape.world_x(map.w - 1 - EDGE), 0, shape.world_z(map.h - 1 - EDGE))
	var middle := (low + top) * 0.5
	for row: Array in [[Vector3(low.x, 0, middle.z), Vector3(1, 400, top.z - low.z)], [Vector3(top.x, 0, middle.z), Vector3(1, 400, top.z - low.z)],
			[Vector3(middle.x, 0, low.z), Vector3(top.x - low.x, 400, 1)], [Vector3(middle.x, 0, top.z), Vector3(top.x - low.x, 400, 1)]]:
		var solid := CollisionShape3D.new()
		solid.shape = BoxShape3D.new()
		(solid.shape as BoxShape3D).size = row[1]
		solid.position = row[0]
		wall.add_child(solid)


# --- Roches ----------------------------------------------------------------

func _build_rocks() -> void:
	var group := _group("Roches")
	var places: Dictionary[Vector2i, Dictionary] = {}
	for rock: Array in _rocks:
		var at: Vector3 = (rock[1] as Transform3D).origin
		places.get_or_add(Vector2i(floori(at.x / 40.0), floori(at.z / 40.0)), {}).get_or_add(rock[0], []).append([rock[1], 1.0])
	var models: Dictionary[String, Node] = {}
	for home: Vector2i in places:
		var body := StaticBody3D.new()
		body.name = "Roches_%d_%d" % [home.x, home.y]
		group.add_child(body)
		for title: String in places[home]:
			if not models.has(title):
				models[title] = (load(DIR + title + ".tscn") as PackedScene).instantiate()
			for node: Node in models[title].find_children("*", "MeshInstance3D"):
				_crowd(body, title, (node as MeshInstance3D).mesh, places[home][title]).material_override = load(MATTERS + "roche.tres")
			for node: Node in models[title].find_children("*", "CollisionShape3D"):
				for row: Array in places[home][title]:
					_add_shape(body, (node as CollisionShape3D).shape, row[0] * (node as CollisionShape3D).transform)
	for title: String in models:
		models[title].free()


static func _add_shape(body: StaticBody3D, form: Shape3D, at: Transform3D) -> void:
	var owner := body.create_shape_owner(body)
	body.shape_owner_set_transform(owner, at)
	body.shape_owner_add_shape(owner, form)


static func _crowd(parent: Node3D, title: String, mesh: Mesh, places: Array) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh
	many.instance_count = places.size()
	for k: int in places.size():
		many.set_instance_transform(k, places[k][0])
		var tone: float = places[k][1]
		many.set_instance_color(k, Color(tone, tone, tone))
	var made := MultiMeshInstance3D.new()
	made.name = title
	made.multimesh = many
	parent.add_child(made)
	return made


# --- Forêt -----------------------------------------------------------------

func _build_plants(plants: Dictionary[Vector2i, Dictionary], solid: bool) -> void:
	var group := _group("Foret" if solid else "ForetLointaine")
	for home: Vector2i in plants:
		var body: Node3D = StaticBody3D.new() if solid else Node3D.new()
		body.name = "Bois_%d_%d" % [home.x, home.y]
		group.add_child(body)
		var far: Dictionary[String, Array] = {}
		for title: String in plants[home]:
			var places: Array = plants[home][title]
			var species := title.get_slice("_", 0)
			if title == "epis":
				var made := _crowd(body, title, load("res://decor/flore/herbes/ble.res"), places)
				made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				made.visibility_range_end = 110.0
				continue
			if species == "buisson":
				_crowd(body, title, load(TREES + title + ".res"), places).visibility_range_end = FAR
				continue
			if solid:
				var near := _crowd(body, title, load(TREES + title + ".res"), places)
				near.visibility_range_end = NEAR
				near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var light := _crowd(body, title + "_moyen", load(TREES + title + "_moyen.res"), places)
				light.visibility_range_begin = NEAR
				light.visibility_range_end = FAR
				light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var shade := _crowd(body, title + "_ombre", light.multimesh.mesh, places) # l'arbre allégé suffit pour l'ombre
				shade.visibility_range_end = SHADE
				shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				for place: Array in places:
					_add_shape(body as StaticBody3D, _trunk(place[0].basis.x.length()), Transform3D(Basis.IDENTITY, place[0].origin + Vector3.UP * 2.0))
			far.get_or_add(species, []).append_array(places)
		for species: String in far:
			var made := _crowd(body, species + "_loin", load(TREES + species + "_loin.res"), far[species])
			made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if solid:
				made.visibility_range_begin = FAR


func _build_grass() -> void:
	var grass := MapGrass.new(shape)
	grass.name = "Herbe"
	add_child(grass)


## Un corps physique ne se met pas à l'échelle : quelques grosseurs de tronc, partagées.
func _trunk(big: float) -> CylinderShape3D:
	var step := roundi(big * 5.0)
	if not _trunks.has(step):
		var made := CylinderShape3D.new()
		made.height = 5.0
		made.radius = 0.22 * step / 5.0
		_trunks[step] = made
	return _trunks[step]


# --- Eau et ponts ------------------------------------------------------------

func _build_water() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ends: Array[Array] = [[MapBase.Water.LAKE, shape.lake_level], [MapBase.Water.POND, shape.pond_level]]
	for row: Array in ends:
		for i: int in map.n: # une case d'eau, et sa voisine : la rive cache le bord
			@warning_ignore("integer_division")
			var y := i / map.w
			if map.near(i % map.w, y, 1, func(j: int) -> bool: return map.water[j] == row[0]):
				var at := Vector3(shape.world_x(i % map.w), row[1], shape.world_z(y))
				for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					tool.set_normal(Vector3.UP)
					tool.add_vertex(at + Vector3(corner.x, 0, corner.y) * MapBase.CELL_M * 0.5)
	var line := shape.river_line
	for k: int in line.size() - 1:
		if maxf(line[k].y, line[k + 1].y) < shape.lake_level: # le lac la recouvre déjà : pas deux nappes
			continue
		var sides: Array[Vector3] = []
		for n: int in [k, k + 1]:
			var way := (line[mini(n + 1, line.size() - 1)] - line[maxi(n - 1, 0)]) * Vector3(1, 0, 1)
			var out := way.normalized().cross(Vector3.UP) * 3.2
			sides.append(line[n] - out)
			sides.append(line[n] + out)
		for n: int in [0, 1, 2, 1, 3, 2]:
			tool.set_normal(Vector3.UP)
			tool.add_vertex(sides[n])
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.13, 0.18, 0.17, 0.86)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.roughness = 0.22 # le soleil brille sans éblouir
	paint.metallic_specular = 0.35
	tool.set_material(paint)
	var seen := MeshInstance3D.new()
	seen.name = "Eau"
	seen.mesh = tool.commit()
	seen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(seen)


## Des tronçons de `passerelle.tscn`, étirés pour tomber juste entre les deux bords.
func _build_decks() -> void:
	var group := _group("Passerelles")
	var model := load("res://decor/batiments/passerelle.tscn") as PackedScene
	for deck: Array in shape.decks:
		var from: Vector3 = deck[0] + Vector3.UP * 0.1
		var to: Vector3 = deck[1] + Vector3.UP * 0.1
		var way := (to - from).normalized()
		from -= way * 0.8
		to += way * 0.8
		var count := maxi(1, roundi(from.distance_to(to) / 2.0))
		var turn := Basis.looking_at(-way) * Basis.from_scale(Vector3(1, 1, from.distance_to(to) / count / 2.0))
		for k: int in count:
			var part := model.instantiate() as Node3D
			part.transform = Transform3D(turn, from.lerp(to, (k + 0.5) / count))
			var at := part.position
			if k == 0 or k == count - 1 or at.y - shape.ground(at.x, at.z) < 1.2 or _crosses(deck, at): # près du sol, on entre et on sort de biais
				for title: String in ["GardeCorps", "Gauche", "Droite"]:
					part.get_node(title).free()
			group.add_child(part, true)


## Une autre passerelle passe ici.
func _crosses(deck: Array, at: Vector3) -> bool:
	return shape.decks.any(func(other: Array) -> bool:
		return other != deck and Geometry3D.get_closest_point_to_segment(at, other[0], other[1]).distance_to(at) < 2.6)


# --- Bâtiments, guets, lanternes ---------------------------------------------

func _build_sites() -> void:
	var group := _group("Lieux")
	var names := _group("Noms")
	names.visible = show_names
	for site: Dictionary in shape.sites:
		var made := (load(site.file) as PackedScene).instantiate() as Node3D
		made.name = (site.key as String).to_pascal_case()
		made.transform = site.at
		group.add_child(made, true)
		if site.nom != "":
			var text := Label3D.new()
			text.name = made.name
			text.text = site.nom
			text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			text.font_size = 64
			text.outline_size = 16
			text.pixel_size = 0.008
			text.visibility_range_end = 45.0
			text.position = (site.middle as Transform3D).origin + Vector3.UP * (maxf(site.top, 1.8) + 0.8)
			names.add_child(text, true)


# --- Partie ------------------------------------------------------------------

## Départs : les villageois sur la place, le loup au bord de la carrière de pièges la plus proche.
func _set_starts() -> void:
	var game := get_parent().get_node_or_null("Round")
	if game == null:
		return
	var den := map.places.get("piegesA", map.places["place"]) as Dictionary
	var at := Vector3(shape.world_x(den.x), 0, shape.world_z(den.y))
	game.set("wolf_start", Vector3(at.x, shape.ground(at.x, at.z) + 0.2, at.z))
