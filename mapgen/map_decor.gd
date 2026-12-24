class_name MapDecor
extends RefCounted
## Habille la carte : le sous-bois semé par milieu, et de petites scènes composées autour de chaque lieu.
## Tout dépend de la carte : même décor chez tous les joueurs. S'allume avec `decorated` sur le nœud Carte.
## Objets : `decor/objets/`. Plantes : `decor/flore/sous_bois/`. Rien sur les chemins, ni devant les portes.

const OBJECTS: String = "res://decor/objets/"
const PLANTS: String = "res://decor/flore/sous_bois/"
const HOMES: String = "res://decor/batiments/"
const FENCES: Array[String] = ["plessis", "lisses"]
const SPANS: Array[String] = ["fanions", "lampions"] ## tendus entre deux mâts : on passe dessous
const DOOR: Vector2 = Vector2(1.5, 3.0) ## m laissés libres devant une façade : demi-largeur, longueur
const SEEN: float = 48.0 ## m, au-delà les petites plantes disparaissent
const CHUNK: float = 20.0

## Autour de chaque modèle : [objet, côté, m le long du côté, m d'écart au mur, degrés].
## Côtés vus de la façade : F devant, B derrière, L et R. Pris ailleurs, l'objet se décale un peu, ou manque.
const SCENES: Dictionary[String, Array] = {
	"auberge": [["table", "F", -4.2, 1.2, 8], ["table", "F", 4.4, 1.4, -10], ["lampions", "F", -4.5, 3.2, 0], ["bac_3", "F", -2.0, 0.1, 0], ["bac_2", "F", 2.0, 0.1, 40],
		["banc", "F", 5.5, 0.1, 0], ["caisses", "L", 1.5, 0.2, 0], ["tonneaux", "L", -1.2, 0.3, 0], ["sacs", "R", 1.0, 0.2, 0], ["bois", "B", 0.0, 0.3, 0], ["pots", "R", -1.4, 0.2, 0], ["citrouilles", "F", -6.0, 0.4, 20]],
	"chapelle": [["banc", "F", -3.2, 0.6, 20], ["banc", "F", 3.2, 0.6, -20], ["bac_1", "F", -1.9, 0.1, 0], ["bac_1", "F", 1.9, 0.1, 0], ["calvaire", "F", 5.0, 2.5, 0],
		["bougies", "F", -1.7, 1.0, 0], ["plessis", "L", 0.0, 1.8, 0], ["plessis", "L", 2.4, 1.8, 0], ["plessis", "R", 0.0, 1.8, 0], ["plessis", "R", -2.4, 1.8, 0]],
	"forge": [["caisses", "R", 0.5, 0.4, 0], ["outils", "L", 0.0, 0.3, 0], ["abreuvoir", "F", -3.4, 0.6, 0], ["brouette", "F", 3.6, 0.8, 200], ["billot", "L", 2.6, 0.8, 0], ["bois", "B", 0.0, 0.3, 0]],
	"garde_manger": [["caisses", "R", 0.0, 0.3, 0], ["sacs", "L", 0.6, 0.3, 0], ["pots", "F", 2.6, 0.2, 0], ["citrouilles", "F", -2.6, 0.3, 0]],
	"prison": [["affichage", "F", -3.2, 1.0, 10], ["caisses", "L", 0.0, 0.4, 0], ["tonneaux", "R", 0.0, 0.4, 0]],
	"cimetiere": [["calvaire", "B", 0.0, 0.5, 180], ["bougies", "F", -1.8, 0.3, 0], ["bac_1", "F", 1.9, 0.2, 0], ["banc", "L", 0.0, 0.6, 0], ["#arbre_mort_2", "B", 3.6, 0.6, 0], ["#lavande", "F", -2.4, 0.2, 0], ["#lavande", "R", 1.0, 0.3, 0], ["#marguerite", "L", 2.0, 0.3, 0]],
	"ferme": [["potager", "R", 2.0, 0.8, 90], ["courges", "R", -1.6, 0.8, 90], ["brouette", "F", 3.4, 0.8, 150], ["outils", "L", 0.0, 0.2, 0], ["abreuvoir", "F", -3.6, 1.0, 0], ["linge", "B", 0.0, 1.5, 0], ["foin", "L", 3.0, 0.8, 20], ["sacs", "F", -2.2, 0.2, 0], ["charrette", "F", 6.0, 2.0, 60]],
	"champ": [["courges", "L", 1.5, 1.0, 90], ["foin", "R", 1.0, 1.0, 30], ["brouette", "F", -2.6, 0.8, 100], ["outils", "F", 3.0, 0.4, 0], ["foin", "B", 2.0, 1.0, 70]],
	"moulin": [["sacs", "F", -2.6, 0.3, 0], ["sacs", "R", 1.2, 0.4, 40], ["charrette", "F", 4.2, 1.2, 80], ["brouette", "L", 1.0, 0.8, 0], ["tonneaux", "L", -1.4, 0.4, 0], ["banc", "F", 2.8, 0.1, 0]],
	"ponton": [["cannes", "B", -1.8, 0.3, 0], ["tonneaux", "B", 2.2, 0.3, 0], ["~barque", "L", -1.0, 0.5, 90], ["~barque", "R", 1.4, 0.7, 70], ["caisses", "B", 3.8, 0.4, 0], ["feu_de_camp", "B", -4.5, 2.4, 0]],
	"nasses": [["cannes", "F", 2.0, 0.3, 0], ["tonneaux", "F", -2.2, 0.4, 0], ["pots", "L", 0.0, 0.4, 0]],
	"etang": [["cannes", "F", -2.0, 0.4, 0], ["banc", "F", 2.0, 0.4, 0], ["#tronc_3", "L", 0.0, 1.2, 20]],
	"mine": [["caisses", "R", 0.6, 0.5, 0], ["tonneaux", "L", 0.6, 0.5, 0], ["brouette", "F", 2.8, 0.8, 160], ["outils", "F", -3.2, 0.8, 0]],
	"carreau": [["brouette", "F", 2.6, 0.6, 30], ["caisses", "L", 0.0, 0.5, 0], ["outils", "R", 0.0, 0.4, 0]],
	"coupe": [["#souche_1", "L", 0.0, 1.0, 0], ["#souche_2", "R", 1.2, 1.4, 0], ["billot", "F", 2.8, 0.8, 0], ["bois", "B", 0.0, 0.6, 0], ["#tronc_2", "R", -2.0, 1.2, 80], ["#souche_1", "B", -3.2, 1.6, 90], ["feu_de_camp", "F", -4.4, 1.4, 0]],
	"lisiere": [["bois", "L", 0.0, 0.6, 0], ["billot", "R", 0.0, 0.8, 0], ["#souche_2", "F", 2.6, 1.0, 0], ["#tronc_1", "B", 0.0, 1.2, 10]],
	"bucher": [["bois", "L", 0.0, 1.0, 0], ["bois", "R", 0.0, 1.0, 0], ["bougies", "F", 1.7, 0.4, 0]],
	"pieges": [["#tronc_1", "L", 0.0, 1.0, 80], ["#arbre_mort_1", "B", 1.6, 1.0, 0], ["cairn", "F", 2.2, 0.4, 0]],
	"noyeraie": [["banc", "F", -2.4, 0.5, 0], ["caisses", "R", 0.0, 0.6, 0], ["#tronc_2", "L", 0.0, 0.9, 80]],
	"ruine": [["#arbre_mort_1", "L", 0.0, 1.0, 0], ["feu_de_camp", "F", 4.0, 1.2, 0], ["#tronc_1", "B", 0.0, 1.0, 12], ["bougies", "F", -1.8, 0.4, 0]],
	"autel": [["bougies", "F", -1.6, 0.2, 0], ["bougies", "F", 1.6, 0.2, 60], ["bougies", "L", 0.4, 0.2, 0], ["#arbre_mort_2", "B", 1.4, 1.0, 0], ["cairn", "L", -1.0, 1.0, 0], ["cairn", "R", 1.2, 1.0, 50], ["#amanites", "R", -0.8, 0.4, 0]],
	"prairie": [["feu_de_camp", "F", 3.6, 1.5, 0], ["#lavande", "L", 0.0, 0.5, 0], ["#coquelicot", "R", 0.0, 0.6, 0], ["#marguerite", "F", -2.4, 0.4, 0]],
	"guet": [["bois", "R", 0.0, 0.5, 0], ["tonneaux", "L", 0.0, 0.5, 0], ["feu_de_camp", "F", 3.4, 1.2, 0]],
	"maison": [["bac_1", "F", -1.8, 0.1, 0]]}
## Les maisons, chacune son tour. Le potager et le linge vont où il y a de la place.
const YARDS: Array[Array] = [
	[["banc", "F", 2.7, 0.1, 0], ["potager", "R", 1.0, 0.9, 90], ["plessis", "R", 1.0, 3.0, 0], ["plessis", "R", 3.4, 3.0, 0], ["linge", "B", 0.0, 1.6, 0], ["tonneaux", "L", 0.8, 0.3, 0]],
	[["bois", "L", 0.0, 0.3, 0], ["billot", "L", 2.4, 1.0, 0], ["bac_3", "F", 1.9, 0.1, 0], ["linge", "R", 0.0, 1.4, 0], ["pots", "F", 3.0, 0.2, 0]],
	[["courges", "L", 1.0, 0.9, 90], ["plessis", "L", -0.2, 3.0, 0], ["plessis", "L", 2.2, 3.0, 0], ["brouette", "L", 3.8, 0.8, 120], ["banc", "F", -3.0, 0.1, 0], ["bac_2", "F", 2.0, 0.1, 0], ["citrouilles", "R", 1.0, 0.2, 0]],
	[["outils", "R", 0.0, 0.2, 0], ["caisses", "R", 2.0, 0.3, 0], ["potager", "B", 0.0, 1.0, 0], ["plessis", "B", -1.2, 3.0, 0], ["plessis", "B", 1.2, 3.0, 0], ["bac_1", "F", 2.0, 0.1, 0], ["linge", "L", 0.0, 1.4, 0]]]
## La place, en m depuis son milieu : [objet, x, z, degrés].
const SQUARE: Array[Array] = [["affichage", -4.5, 11.0, 155], ["fanions", 1.0, -9.5, 8], ["fanions", -9.5, 1.0, 82], ["lampions", 9.5, 4.5, 100], ["table", -4.0, -8.0, 20], ["table", 8.5, 6.5, 75], ["abreuvoir", 7.0, -2.2, 100],
	["banc", -7.0, 7.5, 135], ["banc", 6.0, 8.0, 220], ["banc", -2.5, -6.8, 0], ["sacs", -9.0, -7.5, 40], ["caisses", -5.0, -5.8, 20], ["citrouilles", 10.5, 2.6, 0], ["sacs", 10.6, -0.6, 90], ["pots", 7.6, 2.8, 30], ["caisses", 11.0, -5.5, 70],
	["bac_1", -5.6, 3.6, 0], ["bac_2", 5.6, 4.6, 0], ["bac_3", 5.0, -7.5, 0], ["bac_2", -6.0, -2.6, 0], ["brouette", -11.0, -4.0, 200], ["panneau_1", 3.5, 14.0, 20],
	["fanions", 11.0, -9.0, 130], ["lampions", 1.0, 13.0, 5], ["fanions", -12.0, -8.0, 50], ["lampions", -11.5, 9.0, 130], ["pots", 5.0, 9.5, 0], ["tonneaux", -9.0, 10.5, 40]]
## Maisons de décor autour de la place, en degrés : personne n'y habite, elles font le village.
const RING: Array[float] = [20.0, 110.0, 200.0, 290.0, 65.0, 155.0, 245.0, 335.0, 0.0, 90.0, 180.0, 270.0]
const RING_R: float = 18.5 ## m
const RING_MOST: int = 6
## Semis par milieu : [plante, nombre par case de 5 m, taille, en plaques]. Les plaques laissent des vides ailleurs.
const SOWN: Dictionary[int, Array] = {
	MapBase.Bio.DEEP: [["fougere_2", 1.9, 1.1, true], ["fougere_1", 0.9, 1.0, true], ["ronce_2", 0.34, 1.0, true], ["feuilles", 0.7, 1.1, false], ["amanites", 0.16, 1.1, false], ["cepes", 0.14, 1.1, false], ["trompettes", 0.14, 1.1, false],
		["souche_1", 0.035, 1.0, false], ["souche_2", 0.03, 1.0, false], ["tronc_1", 0.035, 1.0, false], ["tronc_2", 0.025, 1.0, false], ["arbre_mort_1", 0.035, 1.0, false], ["galets_2", 0.05, 1.0, false]],
	MapBase.Bio.FOREST: [["fougere_1", 1.1, 0.95, true], ["fougere_3", 0.8, 1.0, true], ["ronce_1", 0.3, 1.0, true], ["digitale", 0.16, 1.0, true], ["feuilles", 0.8, 1.0, false], ["cepes", 0.12, 1.0, false], ["trompettes", 0.12, 1.0, false],
		["souche_1", 0.03, 1.0, false], ["tronc_3", 0.04, 1.0, false], ["tronc_2", 0.02, 1.0, false], ["arbre_mort_2", 0.02, 1.0, false]],
	MapBase.Bio.MEADOW: [["marguerite", 1.3, 1.0, true], ["coquelicot", 0.9, 1.0, true], ["lavande", 0.35, 1.0, true], ["galets_2", 0.04, 0.8, false], ["ronce_1", 0.05, 0.9, false]],
	MapBase.Bio.ALPAGE: [["marguerite", 0.9, 0.85, true], ["lavande", 0.6, 0.9, true], ["galets_2", 0.25, 1.0, false], ["galets_1", 0.2, 1.0, false]],
	MapBase.Bio.MARSH: [["fougere_1", 0.4, 0.9, true], ["galets_1", 0.2, 1.0, false], ["arbre_mort_2", 0.07, 1.0, false], ["tronc_3", 0.06, 1.0, false]],
	MapBase.Bio.VILLAGE: [["marguerite", 0.12, 0.8, false]]}

static var _sizes: Dictionary[String, Rect2] = {}
static var _files: Dictionary[String, String] = {}
static var _walls: Dictionary[String, Vector3] = {} ## maison -> où sont ses murs : gauche, droite, derrière

var shape: MapShape
var objects: Array[Array] = [] ## [nom, Transform3D]

var _taken: Array[Array] = [] ## [Transform3D inverse, demi-emprise, rayon] de tout ce qui est posé
var _doors: Array[Array] = []
var _dice := RandomNumberGenerator.new()
var _patches := FastNoiseLite.new()
var _sown: Dictionary[Vector2i, Dictionary] = {}
var _solids: Dictionary[Vector2i, Array] = {} ## [nom, Transform3D] : bois mort, à collisions


## Fil principal, une fois : taille de chaque objet, et place des murs pour le lierre.
static func measure() -> void:
	if not _sizes.is_empty():
		return
	var names: Dictionary[String, bool] = {}
	for table: Array in SCENES.values() + YARDS + [SQUARE]:
		for row: Array in table:
			names[(row[0] as String).trim_prefix("~").trim_prefix("#")] = true
	for title: String in ["panneau_1", "panneau_2", "calvaire", "cairn", "plessis", "lisses", "barque"]:
		names[title] = true
	for table: Array in SOWN.values():
		for row: Array in table:
			names[row[0]] = true
	for title: String in names:
		for path: String in [OBJECTS + title + ".tscn", OBJECTS + title + ".res", PLANTS + title + ".tscn", PLANTS + title + ".res", HOMES + title + ".tscn"]:
			if ResourceLoader.exists(path):
				_files[title] = path
				break
		var model := _model(title)
		var found: Array[AABB] = []
		MapSites._boxes(model, Transform3D.IDENTITY, found)
		var all := found[0]
		for box: AABB in found:
			all = all.merge(box)
		_sizes[title] = Rect2(all.position.x, all.position.z, all.size.x, all.size.z)
		model.free()
	for k: int in MapSites.HOME_COUNT:
		_find_walls(HOMES + "maison_%d.tscn" % (k + 1))
	_find_walls(HOMES + "auberge.tscn")
	_find_walls(HOMES + "chapelle.tscn")


static func _model(title: String) -> Node3D:
	var from := load(_files[title])
	if from is PackedScene:
		return (from as PackedScene).instantiate() as Node3D
	var made := MeshInstance3D.new()
	made.mesh = from
	return made


## Le toit déborde : on cherche le mur à hauteur d'homme.
static func _find_walls(file: String) -> void:
	var model := (load(file) as PackedScene).instantiate()
	var made := Vector3.ZERO
	for node: Node in model.find_children("*", "CollisionShape3D", true, false):
		var solid := node as CollisionShape3D
		var box := solid.transform * solid.shape.get_debug_mesh().get_aabb()
		if box.position.y < 0.9 and box.end.y > 1.6 and box.size.y > 1.2:
			made = Vector3(minf(made.x, box.position.x), maxf(made.y, box.end.x), minf(made.z, box.position.z))
	_walls[file] = made
	model.free()


# --- Où poser, dans un autre fil ----------------------------------------------

func _init(from: MapShape) -> void:
	shape = from
	_dice.seed = hash([shape.map.o.map_seed, "decor"])
	_patches.seed = shape.map.o.map_seed + 7
	_patches.frequency = 0.075
	shape.green_square = true
	_ring()
	for site: Dictionary in shape.sites:
		var half: Vector2 = site.half
		var middle: Transform3D = site.middle
		_taken.append([middle.affine_inverse(), half, half.length()])
		if not (site.key as String).begins_with("lanterne"):
			_doors.append([(middle * Transform3D(Basis.IDENTITY, Vector3(0, 0, half.y + DOOR.y * 0.5))).affine_inverse(), Vector2(DOOR.x, DOOR.y * 0.5), DOOR.length()])
	for row: Array in SQUARE:
		_try(row[0], Transform3D(Basis(Vector3.UP, deg_to_rad(row[3])), Vector3(row[1], 0, row[2])), 3.6)
	var homes := 0
	for site: Dictionary in shape.sites:
		var kind := (site.file as String).get_file().get_basename()
		var rows: Array = []
		if kind.begins_with("maison"):
			rows = SCENES.maison + YARDS[homes % YARDS.size()]
			homes += 1
		else:
			rows = SCENES.get(kind, [])
		for row: Array in rows:
			_around(site, row)
		if kind == "champ" or kind == "ferme" or kind == "prairie":
			_fence(site, 3.6)
		if _walls.has(site.file):
			_climb(site)
	_crossings()


## Ferme la place avec quelques maisons, façade vers le milieu, sans toucher aux chemins ni aux lieux.
func _ring() -> void:
	var maker := MapSites.new()
	var made := 0
	for angle: float in RING:
		if made == RING_MOST:
			break
		var file := HOMES + "maison_%d.tscn" % (1 + (made * 4 + 6) % MapSites.HOME_COUNT)
		var way := Vector3(cos(deg_to_rad(angle)), 0, sin(deg_to_rad(angle)))
		var count := shape.sites.size()
		if not maker._settle(shape, "decor%d" % (made + 1), "", file, way * RING_R, MapSites.ROOM, 11.0):
			continue
		made += int(shape.sites.size() > count)


## Un objet à côté d'un lieu.
func _around(site: Dictionary, row: Array) -> void:
	var half: Vector2 = site.half
	var size := _sizes[(row[0] as String).trim_prefix("~").trim_prefix("#")].size * 0.5
	var turn := deg_to_rad(row[4])
	var deep := absf(size.x * sin(turn)) + absf(size.y * cos(turn))
	var side: float = {"F": 0.0, "R": PI * 0.5, "B": PI, "L": -PI * 0.5}[row[1]]
	var out: float = (half.y if row[1] == "F" or row[1] == "B" else half.x) + row[3] + deep
	var way := Basis(Vector3.UP, side)
	var spot := Transform3D(way * Basis(Vector3.UP, turn), way * Vector3(row[2], 0, out))
	_try(row[0], (site.middle as Transform3D) * spot, 3.2, way)


## Pose au plus près de l'endroit voulu. `~` : sur l'eau. `#` : plante ou bois mort.
func _try(title: String, wanted: Transform3D, reach: float, along: Basis = Basis.IDENTITY) -> bool:
	var on_water := title.begins_with("~")
	title = title.trim_prefix("~").trim_prefix("#")
	var size := _sizes[title]
	for ring: int in 6:
		for k: int in (1 if ring == 0 else 8):
			var shift := along * Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * reach * ring / 5.0
			var form := Transform3D(wanted.basis, wanted.origin + shift)
			var level := _level(title, form, size, on_water)
			if level == INF:
				continue
			form.origin.y = level
			if FENCES.has(title):
				form = _lean(form, size.size.x * 0.5)
			_put(title, form, size)
			return true
	return false


func _put(title: String, form: Transform3D, size: Rect2) -> void:
	objects.append([title, form])
	var middle := form * Transform3D(Basis.IDENTITY, Vector3(size.get_center().x, 0, size.get_center().y))
	_taken.append([middle.affine_inverse(), size.size * 0.5, size.size.length() * 0.5])
	if not FENCES.has(title) and not SPANS.has(title) and size.size.x > 0.9: # l'herbe s'arrête au bord
		MapSites._mark_gap(shape, middle, size.size * 0.5)


## Hauteur où poser, INF si la place est prise ou trop pentue.
func _level(title: String, form: Transform3D, size: Rect2, on_water: bool, rough: float = 0.42) -> float:
	var low := INF
	var high := -INF
	var span := SPANS.has(title)
	var fence := FENCES.has(title)
	var nx := 1 if span else ceili(size.size.x / 0.45)
	var nz := ceili(size.size.y / 0.45)
	for z: int in nz + 1:
		for x: int in nx + 1:
			var spot := form * Vector3(size.position.x + size.size.x * x / nx, 0, size.position.y + size.size.y * z / nz)
			if not shape.is_inside(spot, 1.5):
				return INF
			var i := shape.fine_at(spot.x, spot.z)
			var cell := shape.cell_at(spot.x, spot.z)
			if shape.road_gap[i] < 0.3 or shape.is_massif(cell) or shape.deck_gap[i] < 1.0 or _is_taken(spot, 0.12) or _hits(_doors, spot, 0.0):
				return INF
			if not span and MapSites._is_kept(spot):
				return INF
			var y := shape.ground(spot.x, spot.z)
			if on_water:
				if y > shape.lake_level - 0.12 or shape.map.water[cell] != MapBase.Water.LAKE:
					return INF
			elif shape.river_gap[i] < 0.6 or not _is_dry(spot):
				return INF
			low = minf(low, y)
			high = maxf(high, y)
	if on_water:
		return shape.lake_level + 0.12 # le fond de la barque reste au sec
	if high - low > (1.1 if fence else (0.8 if span else rough)):
		return INF
	return (low + high) * 0.5 if fence else low + (high - low) * 0.3


## Une clôture suit la pente.
func _lean(form: Transform3D, half: float) -> Transform3D:
	var a := form * Vector3(-half, 0, 0)
	var b := form * Vector3(half, 0, 0)
	a.y = shape.ground(a.x, a.z)
	b.y = shape.ground(b.x, b.z)
	return Transform3D(Basis(Vector3.UP, form.basis.get_euler().y) * Basis(Vector3.BACK, atan2(b.y - a.y, half * 2.0)), (a + b) * 0.5)


func _is_taken(spot: Vector3, room: float) -> bool:
	return _hits(_taken, spot, room)


static func _hits(rows: Array[Array], spot: Vector3, room: float) -> bool:
	for row: Array in rows:
		var at: Vector3 = (row[0] as Transform3D) * Vector3(spot.x, 0, spot.z)
		var half: Vector2 = row[1]
		if absf(at.x) < half.x + room and absf(at.z) < half.y + room:
			return true
	return false


## Des lisses autour d'un lieu, avec des trous : on doit pouvoir s'enfuir.
func _fence(site: Dictionary, away: float) -> void:
	var half: Vector2 = (site.half as Vector2) + Vector2(away, away)
	var corners: Array[Vector3] = [Vector3(-half.x, 0, half.y), Vector3(-half.x, 0, -half.y), Vector3(half.x, 0, -half.y), Vector3(half.x, 0, half.y)]
	for k: int in 3: # pas devant
		var way := corners[k + 1] - corners[k]
		var count := roundi(way.length() / 2.4)
		for n: int in count:
			if n % 4 != 3:
				_try("lisses", (site.middle as Transform3D) * Transform3D(Basis(Vector3.UP, atan2(-way.z, way.x)), corners[k] + way * (n + 0.5) / count), 0.0)


## Du lierre sur un ou deux murs, jamais la façade.
func _climb(site: Dictionary) -> void:
	var walls := _walls[site.file]
	var shift: Vector3 = (site.at as Transform3D).origin
	var first := _dice.randi() % 3
	for k: int in (1 + _dice.randi() % 2):
		var side := (first + k) % 3
		var wide := walls.y - walls.x
		var at: Vector3 = [Vector3(walls.x, 0, walls.z * 0.45), Vector3(walls.y, 0, walls.z * 0.45), Vector3(wide * _dice.randf_range(-0.25, 0.25), 0, walls.z)][side]
		var turn: float = [-PI * 0.5, PI * 0.5, PI][side]
		var big := _dice.randf_range(0.8, 1.15)
		objects.append(["lierre_mur", Transform3D((site.at as Transform3D).basis * Basis(Vector3.UP, turn).scaled(Vector3(big, big, 1)), (site.at as Transform3D) * at)])
		objects[-1][1].origin.y = shift.y


## Panneaux aux carrefours, une croix aux plus lointains, des cairns sur les hauteurs.
func _crossings() -> void:
	var map := shape.map
	var done: Array[Vector3] = []
	for i: int in map.n:
		@warning_ignore("integer_division")
		var at := Vector2i(i % map.w, i / map.w)
		if not map.road[i] or at.x < 2 or at.y < 2 or at.x > map.w - 3 or at.y > map.h - 3:
			continue
		var arms := 0
		for step: int in [1, -1, map.w, -map.w]:
			arms += int(map.road[i + step] > 0)
		var spot := Vector3(shape.world_x(at.x), 0, shape.world_z(at.y))
		if arms < 3 or spot.length() < 24.0 or done.any(func(other: Vector3) -> bool: return other.distance_to(spot) < 26.0):
			continue
		var title := "calvaire" if done.size() % 4 == 2 else ("panneau_1" if done.size() % 2 else "panneau_2")
		var turn := Basis(Vector3.UP, _dice.randf() * TAU)
		if _try(title, Transform3D(turn, spot + turn * Vector3(0, 0, 3.0)), 3.5):
			done.append(spot)
	for i: int in map.n:
		if map.bio[i] == MapBase.Bio.ALPAGE and _dice.randf() < 0.02:
			@warning_ignore("integer_division")
			_try("cairn", Transform3D(Basis.IDENTITY, Vector3(shape.world_x(i % map.w), 0, shape.world_z(i / map.w))), 1.0)


# --- Sous-bois ------------------------------------------------------------------

## Après la forêt : retire les arbres plantés sur un objet ou dans l'eau, puis sème entre les troncs.
func sow(plants: Dictionary[Vector2i, Dictionary]) -> void:
	var trunks: Dictionary[Vector2i, Array] = {}
	for home: Vector2i in plants:
		for title: String in plants[home]:
			if title == "epis":
				continue
			var kept: Array = (plants[home][title] as Array).filter(func(row: Array) -> bool: return not _is_taken((row[0] as Transform3D).origin, 0.8) and _is_dry((row[0] as Transform3D).origin))
			plants[home][title] = kept
			for row: Array in kept:
				var at: Vector3 = (row[0] as Transform3D).origin
				if not title.begins_with("buisson"):
					trunks.get_or_add(Vector2i(floori(at.x / 4.0), floori(at.z / 4.0)), []).append(at)
					if title.begins_with("chene") and _dice.randf() < 0.16:
						_add("lierre_tronc", row[0], 0.9)
	var map := shape.map
	for i: int in map.n:
		if map.water[i]:
			_float(i)
		for row: Array in SOWN.get(map.bio[i], []):
			for _k: int in int(row[1] * (2.0 if row[3] else 1.0) + _dice.randf()):
				_plant(i, row, trunks)
	for k: int in shape.river_line.size(): # galets et fougères au bord de l'eau
		for _n: int in 2:
			var a := _dice.randf() * TAU
			var spot := shape.river_line[k] + Vector3(cos(a), 0, sin(a)) * _dice.randf_range(2.6, 5.0)
			var gap := shape.river_gap[shape.fine_at(spot.x, spot.z)]
			if gap > 0.3 and gap < 2.2 and _is_open(spot, 0.6):
				_add("galets_1" if _dice.randf() < 0.6 else "fougere_1", _stand(spot, 1.0, 0.7), 1.0)


func _spot(i: int) -> Vector3:
	@warning_ignore("integer_division")
	return Vector3(shape.world_x(i % shape.map.w + _dice.randf() - 0.5), 0, shape.world_z(i / shape.map.w + _dice.randf() - 0.5))


func _is_open(spot: Vector3, gap: float) -> bool:
	var i := shape.fine_at(spot.x, spot.z)
	return shape.is_inside(spot, 0.6) and shape.road_gap[i] > gap and shape.deck_gap[i] > 1.2 and shape.normal(i).y > 0.8 and _is_dry(spot) and not _is_taken(spot, 0.4) and not _hits(_doors, spot, 0.0)


## Au-dessus de l'eau, rive comprise.
func _is_dry(spot: Vector3) -> bool:
	var map := shape.map
	var i := shape.cell_at(spot.x, spot.z)
	var level := shape.river_top[shape.fine_at(spot.x, spot.z)]
	for row: Array in [[MapBase.Water.LAKE, shape.lake_level], [MapBase.Water.POND, shape.pond_level]]:
		@warning_ignore("integer_division")
		if map.near(i % map.w, i / map.w, 1, func(j: int) -> bool: return map.water[j] == row[0]):
			level = maxf(level, row[1])
	return shape.ground(spot.x, spot.z) > level + 0.05


func _plant(i: int, row: Array, trunks: Dictionary[Vector2i, Array]) -> void:
	var title: String = row[0]
	var spot := _spot(i)
	var luck := _dice.randf()
	if row[3] and _patches.get_noise_2d(spot.x + hash(title) % 900, spot.z) < 0.04 + luck * 0.12:
		return
	var solid := (_files[title]).ends_with(".tscn")
	if not _is_open(spot, 1.6 if solid else 0.35) or shape.river_gap[shape.fine_at(spot.x, spot.z)] < 0.6:
		return
	var room := _sizes[title].size.length() * 0.45 if solid else 0.35
	var home := Vector2i(floori(spot.x / 4.0), floori(spot.z / 4.0))
	for x: int in range(-1, 2):
		for z: int in range(-1, 2):
			for trunk: Vector3 in trunks.get(home + Vector2i(x, z), []):
				if Vector2(trunk.x - spot.x, trunk.z - spot.z).length() < room:
					return
	if solid:
		var form := _stand(spot, 1.0, 0.0 if title.begins_with("arbre") else 1.0)
		if _level(title, form, _sizes[title], false, 1.6) == INF:
			return
		_solids.get_or_add(Vector2i(floori(spot.x / CHUNK), floori(spot.z / CHUNK)), []).append([title, form])
		_taken.append([form.affine_inverse(), _sizes[title].size * 0.5, 0.0])
	else:
		_add(title, _stand(spot, row[2] * lerpf(0.75, 1.2, luck), 0.6), 0.8 if shape.map.bio[i] == MapBase.Bio.DEEP else 1.0)


## Debout, plus ou moins couché sur la pente.
func _stand(spot: Vector3, big: float, lean: float) -> Transform3D:
	var up := Vector3.UP.lerp(shape.normal(shape.fine_at(spot.x, spot.z)), lean).normalized()
	spot.y = shape.ground(spot.x, spot.z)
	return Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, _dice.randf() * TAU) * Basis.from_scale(Vector3.ONE * big), spot)


## Des nénuphars, là où l'eau dort.
func _float(i: int) -> void:
	var pond := shape.map.water[i] == MapBase.Water.POND
	if not pond and shape.map.water[i] != MapBase.Water.LAKE:
		return
	var level := shape.pond_level if pond else shape.lake_level
	for _k: int in 3 if pond else 2:
		var spot := _spot(i)
		var deep := level - shape.ground(spot.x, spot.z)
		if deep > 0.12 and deep < (3.0 if pond else 1.0) and _patches.get_noise_2d(spot.x * 1.5, spot.z * 1.5) > (-0.15 if pond else 0.02) and not _is_taken(spot, 1.2):
			_add("nenuphars_%d" % (1 + _dice.randi() % 2), Transform3D(Basis(Vector3.UP, _dice.randf() * TAU), Vector3(spot.x, level, spot.z)), 1.0)


func _add(title: String, form: Transform3D, tone: float) -> void:
	_sown.get_or_add(Vector2i(floori(form.origin.x / CHUNK), floori(form.origin.z / CHUNK)), {}).get_or_add(title, []).append([form, tone * _dice.randf_range(0.88, 1.08)])


# --- Dans la scène ----------------------------------------------------------------

func build(world: Node3D) -> void:
	var group := Node3D.new()
	group.name = "Decor"
	world.add_child(group)
	_files["lierre_mur"] = PLANTS + "lierre_mur.res"
	_files["paves"] = OBJECTS + "paves.res"
	objects.append(["paves", Transform3D(Basis.IDENTITY, Vector3.UP * shape.ground(0, 0))])
	for row: Array in objects:
		var made := _model(row[0])
		made.name = (row[0] as String).to_pascal_case()
		made.transform = row[1]
		group.add_child(made, true)
		for seen: Node in [made] + made.find_children("*", "MeshInstance3D", true, false):
			if seen is MeshInstance3D:
				(seen as MeshInstance3D).visibility_range_end = 95.0
	var under := Node3D.new()
	under.name = "SousBois"
	world.add_child(under)
	for home: Vector2i in _sown:
		for title: String in _sown[home]:
			var many := MapWorld._crowd(under, title, load(PLANTS + title + ".res"), _sown[home][title])
			many.visibility_range_end = SEEN
			many.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for home: Vector2i in _solids:
		for row: Array in _solids[home]:
			var made := _model(row[0])
			made.transform = row[1]
			under.add_child(made, true)
			for seen: Node in made.find_children("*", "MeshInstance3D", true, false):
				(seen as MeshInstance3D).visibility_range_end = 80.0
	_build_mist(world)


## Une brume basse et légère, dans les creux de la forêt profonde.
func _build_mist(world: Node3D) -> void:
	var rows: Array = []
	var map := shape.map
	for i: int in map.n:
		if map.bio[i] != MapBase.Bio.DEEP and map.bio[i] != MapBase.Bio.MARSH or _dice.randf() > 0.4:
			continue
		var spot := _spot(i)
		spot.y = shape.ground(spot.x, spot.z) + 0.7
		rows.append([Transform3D(Basis.from_scale(Vector3(_dice.randf_range(0.8, 1.5), _dice.randf_range(0.7, 1.3), 1)), spot), 1.0])
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
	soft.gradient.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_color = Color(0.62, 0.68, 0.66, 0.17)
	paint.albedo_texture = soft
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	paint.billboard_keep_scale = true
	paint.proximity_fade_enabled = true
	paint.proximity_fade_distance = 1.6
	paint.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	paint.distance_fade_min_distance = 2.5
	paint.distance_fade_max_distance = 11.0
	var sheet := QuadMesh.new()
	sheet.size = Vector2(9.0, 2.6)
	sheet.material = paint
	var chunks: Dictionary[Vector2i, Array] = {}
	for row: Array in rows:
		var at: Vector3 = (row[0] as Transform3D).origin
		chunks.get_or_add(Vector2i(floori(at.x / CHUNK), floori(at.z / CHUNK)), []).append(row)
	var group := Node3D.new()
	group.name = "Brume"
	world.add_child(group)
	for home: Vector2i in chunks:
		var many := MapWorld._crowd(group, "Brume", sheet, chunks[home])
		many.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		many.visibility_range_end = 60.0
