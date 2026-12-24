class_name MapSites
extends RefCounted
## Où poser bâtiments, lieux de travail, guets et lanternes : au bord du chemin, la façade (+z) tournée vers lui, le sol aplani dessous.
## L'emprise vient des modèles eux-mêmes : en remplacer un par un plus grand suffit.

const HOMES: String = "res://decor/batiments/"
const DIR: String = "res://decor/batiments/lieux/"
const HOME_COUNT: int = 9
const ROOM: float = 2.0 ## m entre un bâtiment et le bord du chemin
const FADE: float = 4.0 ## m, talus autour du sol aplani
const MODELS: Dictionary[String, String] = {
	"taverne": HOMES + "auberge.tscn", "eglise": HOMES + "chapelle.tscn", "pecheurM": HOMES + "maison_6.tscn",
	"bucher": DIR + "bucher.tscn", "forge": DIR + "forge.tscn", "garde": DIR + "garde_manger.tscn", "prison": DIR + "prison.tscn",
	"cimetiere": DIR + "cimetiere.tscn", "lisiere": DIR + "lisiere.tscn", "mine": DIR + "mine.tscn", "galerie": DIR + "mine.tscn",
	"carreau": DIR + "carreau.tscn", "coupeA": DIR + "coupe.tscn", "coupeB": DIR + "coupe.tscn", "piegesA": DIR + "pieges.tscn",
	"piegesB": DIR + "pieges.tscn", "noyeraie": DIR + "noyeraie.tscn", "noyers": DIR + "noyeraie.tscn", "ruine": DIR + "ruine.tscn",
	"moulin": DIR + "moulin.tscn", "nassesHaut": DIR + "nasses.tscn", "nassesBas": DIR + "nasses.tscn", "lac": DIR + "ponton.tscn",
	"etang": DIR + "etang.tscn", "champA": DIR + "champ.tscn", "champB": DIR + "champ.tscn", "ferme": DIR + "ferme.tscn",
	"autel": DIR + "autel.tscn", "prairie": DIR + "prairie.tscn", "guetProche": DIR + "guet.tscn", "guetLoin": DIR + "guet.tscn", "guetLoin2": DIR + "guet.tscn"}
const LANTERN: String = DIR + "lanterne.tscn"
## Le décor de la place, et où il va si rien ne gêne.
const SQUARE: Dictionary[String, Vector2] = {HOMES + "puits.tscn": Vector2(6, -5), HOMES + "etal_rouge.tscn": Vector2(-7, -6),
	HOMES + "etal_vert.tscn": Vector2(9, 1), HOMES + "charrette.tscn": Vector2(-9, 5), HOMES + "tonneaux.tscn": Vector2(8, -9), HOMES + "bois.tscn": Vector2(-10, -1)}
## Départs et objets de la partie : rien dessus.
const KEEP: Array[Vector2] = [Vector2(-1, 12), Vector2(3, 12), Vector2(-7.5, 9.6), Vector2(2, 11), Vector2(1, -3), Vector2(14.5, 10.5), Vector2(-13, -10), Vector2(15, -9)]
const MIN_DROP: float = 5.0 ## m de vide voulu à côté d'un guet
const MIDDLE: float = 5.5 ## m, le milieu de la place reste libre
const WATER_SIDE: Array[String] = ["moulin", "nassesHaut", "nassesBas", "etang"] ## le dos à l'eau

static var _sizes: Dictionary[String, Rect2] = {}
static var _tops: Dictionary[String, float] = {} ## hauteur, pour le nom

var _fronts: Dictionary[int, bool] = {} ## devant chaque façade, on ne pose rien


## L'emprise au sol de chaque modèle. À appeler une fois, avant le calcul dans un autre fil.
static func measure() -> void:
	if not _sizes.is_empty():
		return
	var files: Array[String] = []
	files.assign(MODELS.values() + SQUARE.keys() + [LANTERN])
	for k: int in HOME_COUNT:
		files.append(HOMES + "maison_%d.tscn" % (k + 1))
	for file: String in files:
		if _sizes.has(file):
			continue
		var model := (load(file) as PackedScene).instantiate() as Node3D
		var found: Array[AABB] = []
		_boxes(model, Transform3D.IDENTITY, found)
		var all := found[0]
		for box: AABB in found:
			all = all.merge(box)
		_tops[file] = all.end.y
		_sizes[file] = Rect2(all.position.x, all.position.z, all.size.x, all.size.z)
		model.free()


## Ce qui déborde s'appelle « Deborde... » : une roue ne compte pas, un arbre ne compte que son tronc.
static func _boxes(node: Node, at: Transform3D, found: Array[AABB]) -> void:
	var seen := node as MeshInstance3D
	if node.name.begins_with("Deborde"):
		if node is StaticBody3D:
			found.append(at * AABB(Vector3(-0.6, 0, -0.6), Vector3(1.2, 1, 1.2)))
		return
	if seen != null and seen.mesh != null:
		found.append(at * seen.mesh.get_aabb())
	for child: Node in node.get_children():
		_boxes(child, at * (child as Node3D).transform if child is Node3D else at, found)


## Remplit `shape.sites` et aplanit le sol. Rien n'est laissé de côté en silence : voir `shape.homeless`.
static func place(shape: MapShape) -> void:
	MapSites.new()._place_all(shape)


func _place_all(shape: MapShape) -> void:
	var map := shape.map
	shape.site_gap.resize(shape.heights.size())
	shape.site_gap.fill(INF)
	var homes := 0
	for key: String in map.places:
		var place := map.places[key]
		var file: String = MODELS.get(key, "")
		if place.get("maison", false):
			file = HOMES + "maison_%d.tscn" % (1 + homes % HOME_COUNT)
			homes += 1
		if file == "":
			continue
		var anchor := Vector3(shape.world_x(place.x), 0, shape.world_z(place.y))
		if key == "lac":
			_add_pier(shape, place.nom, file, anchor)
		elif not _settle(shape, key, place.nom, file, anchor, ROOM):
			shape.homeless.append(key)
	for file: String in SQUARE:
		_settle(shape, file.get_file().get_basename(), "", file, Vector3(SQUARE[file].x, 0, SQUARE[file].y), 0.6)
	for k: int in map.lanterns.size():
		var spot := map.lanterns[k]
		if not _settle(shape, "lanterne%d" % (k + 1), "", LANTERN, Vector3(shape.world_x(spot.x), 0, shape.world_z(spot.y)), 0.3):
			shape.homeless.append("lanterne%d" % (k + 1))


## Essaie de plus en plus loin du lieu ; le moins de terrassement gagne, puis le plus près.
func _settle(shape: MapShape, key: String, title: String, file: String, anchor: Vector3, margin: float, reach: float = INF) -> bool:
	var size := _sizes[file]
	var level := shape.ground(anchor.x, anchor.z)
	var water := _water_near(shape, key, anchor)
	var levelled := margin >= ROOM
	var on_edge := key.begins_with("guet") and shape.map.o.natural_posts == 2
	var map_up := Vector2(shape.map.ux, shape.map.uy)
	var best := INF
	var chosen: Transform3D
	for ring: int in 32:
		var away := ring * 1.25
		if away * 0.15 >= best or away > reach:
			break
		for k: int in (24 if ring else 1):
			var middle := anchor + Vector3(cos(k * TAU / 24.0), 0, sin(k * TAU / 24.0)) * away
			var front := anchor - middle if ring else -anchor
			if water != Vector3.INF:
				front = middle - water
			elif key == "mine" or key == "galerie": # l'entrée s'enfonce dans la montagne
				front = Vector3(-map_up.x, 0, -map_up.y)
			elif anchor.length() < MapShape.SQUARE_R: # sur la place, tout regarde le milieu
				front = -middle
			front.y = 0.0
			var turn := Basis.looking_at(-front.normalized()) if front.length() > 0.1 else Basis.IDENTITY
			var play := _play(away, size.size.y)
			var cost := _cost(shape, Transform3D(turn, middle), size.size * 0.5, level, play, margin)
			if levelled and cost < best:
				cost += _climb(shape, middle + turn.z * (size.size.y * 0.5 + 1.0), anchor)
			cost += away * 0.15
			if water != Vector3.INF:
				cost += absf(Vector2(middle.x - water.x, middle.z - water.z).length() - size.size.y * 0.5 - 2.6) * 0.4
			if cost < best and on_edge:
				cost += maxf(0.0, MIN_DROP - _drop(shape, middle, size.size.length() * 0.5)) * 2.0
			if cost < best:
				best = cost
				chosen = Transform3D(turn, middle)
	if best == INF:
		return false
	var made := chosen
	if levelled:
		made.origin.y = _fair_level(shape, chosen, size.size * 0.5, level, _play(Vector2(chosen.origin.x - anchor.x, chosen.origin.z - anchor.z).length(), size.size.y))
		_flatten(shape, made, size.size * 0.5)
	else:
		made.origin.y = shape.ground(chosen.origin.x, chosen.origin.z)
		_mark_gap(shape, made, size.size * 0.5)
	_keep_front(shape, made, size.size * 0.5)
	_note(shape, key, title, file, made, size, anchor)
	return true


func _keep_front(shape: MapShape, middle: Transform3D, half: Vector2) -> void:
	for z: int in 4:
		for x: int in range(-1, 2):
			var spot := middle * Vector3(x * 1.2, 0, half.y + 0.6 + z * 0.8)
			_fronts[shape.fine_at(spot.x, spot.z)] = true


func _note(shape: MapShape, key: String, title: String, file: String, middle: Transform3D, size: Rect2, anchor: Vector3) -> void:
	var centre := size.get_center()
	shape.sites.append({"key": key, "nom": title, "file": file, "middle": middle, "anchor": anchor, "top": _tops[file], "half": size.size * 0.5,
		"at": middle * Transform3D(Basis.IDENTITY, Vector3(-centre.x, 0, -centre.y))})


## Terrassement nécessaire, ou INF si quelque chose gêne.
func _cost(shape: MapShape, form: Transform3D, half: Vector2, level: float, play: float, margin: float) -> float:
	var low := INF
	var high := -INF
	var nx := ceili(half.x / 0.7)
	var nz := ceili(half.y / 0.7)
	for z: int in nz + 1:
		for x: int in nx + 1:
			var spot := form * Vector3(lerpf(-half.x, half.x, float(x) / nx), 0, lerpf(-half.y, half.y, float(z) / nz))
			var i := shape.fine_at(spot.x, spot.z)
			var c := shape.cell_at(spot.x, spot.z)
			if not shape.is_inside(spot, 2.5):
				return INF
			if shape.road_gap[i] < margin or shape.deck_gap[i] < 1.5 or shape.river_gap[i] < 0.5 or shape.site_gap[i] < margin + 0.7 \
					or shape.map.water[c] == MapBase.Water.LAKE or shape.map.water[c] == MapBase.Water.POND or shape.is_massif(c) or _is_kept(spot) or _fronts.has(i):
				return INF
			low = minf(low, shape.heights[i])
			high = maxf(high, shape.heights[i])
	for k: int in 3: # la porte doit rester libre
		var step := form * Vector3((k - 1) * 0.8, 0, half.y + 1.4)
		if shape.site_gap[shape.fine_at(step.x, step.z)] < 0.9:
			return INF
	if margin < ROOM:
		return (high - low) * 2.0
	var flat := clampf((low + high) * 0.5, level - play, level + play)
	var dig := maxf(high - flat, flat - low)
	return dig * 0.7 if dig < 8.0 else INF


## De combien le sol du bâtiment peut s'écarter de la hauteur du chemin : plus il est loin, plus il est libre.
static func _play(away: float, long: float) -> float:
	return 0.6 + maxf(0.0, away - long * 0.5 - ROOM) * 0.35


## Une marche entre la façade et le chemin : on cherchera ailleurs.
static func _climb(shape: MapShape, from: Vector3, to: Vector3) -> float:
	var long := Vector2(to.x - from.x, to.z - from.z).length()
	var last := shape.ground(from.x, from.z)
	var cost := 0.0
	for n: int in range(1, int(long / 1.25) + 1):
		var spot := from.lerp(to, n * 1.25 / long)
		var high := shape.ground(spot.x, spot.z)
		cost += maxf(0.0, absf(high - last) - 0.7) * 8.0
		if shape.site_gap[shape.fine_at(spot.x, spot.z)] < 0.0:
			cost += 2.0
		last = high
	return cost


## Le vide juste à côté : de combien le sol tombe à quelques pas.
static func _drop(shape: MapShape, middle: Vector3, half: float) -> float:
	var low := INF
	for k: int in 16:
		var way := Vector3(cos(k * TAU / 16.0), 0, sin(k * TAU / 16.0)) * (half + 4.0)
		low = minf(low, shape.ground(middle.x + way.x, middle.z + way.z))
	return shape.ground(middle.x, middle.z) - low


static func _is_kept(spot: Vector3) -> bool:
	var flat := Vector2(spot.x, spot.z)
	return flat.length() < 17.0 and (flat.length() < MIDDLE or KEEP.any(func(at: Vector2) -> bool: return at.distance_to(flat) < 1.6))


## À peu près la hauteur du chemin : on doit pouvoir entrer.
static func _fair_level(shape: MapShape, form: Transform3D, half: Vector2, level: float, play: float) -> float:
	var sum := 0.0
	for k: int in 25:
		@warning_ignore("integer_division")
		var spot := form * Vector3((k % 5 - 2) * 0.5 * half.x, 0, (k / 5 - 2) * 0.5 * half.y)
		sum += shape.ground(spot.x, spot.z)
	return clampf(sum / 25.0, level - play, level + play)


## Écart de chaque point fin au bord de l'emprise, négatif dedans.
static func _around(shape: MapShape, form: Transform3D, half: Vector2, reach: float) -> Dictionary[int, float]:
	var made: Dictionary[int, float] = {}
	var back := form.affine_inverse()
	var count := ceili((half.length() + reach) / MapShape.STEP)
	for z: int in range(-count, count + 1):
		for x: int in range(-count, count + 1):
			var i := shape.fine_at(form.origin.x + x * MapShape.STEP, form.origin.z + z * MapShape.STEP)
			var spot := back * shape.fine_point(i)
			var out := Vector2(absf(spot.x), absf(spot.z)) - half
			made[i] = out.max(Vector2.ZERO).length() + minf(maxf(out.x, out.y), 0.0)
	return made


static func _mark_gap(shape: MapShape, form: Transform3D, half: Vector2) -> void:
	var around := _around(shape, form, half, FADE)
	for i: int in around:
		shape.site_gap[i] = minf(shape.site_gap[i], around[i])


## Le chemin, la rivière et les voisins déjà posés gardent leur sol.
static func _flatten(shape: MapShape, form: Transform3D, half: Vector2) -> void:
	var around := _around(shape, form, half, FADE + 1.0)
	for i: int in around:
		var hold := 1.0 - smoothstep(1.3, FADE + 1.0, around[i])
		hold *= smoothstep(0.0, 1.4, shape.road_gap[i]) * smoothstep(0.0, 0.5, shape.river_gap[i]) * smoothstep(1.3, 2.2, shape.site_gap[i])
		var made := lerpf(shape.heights[i], form.origin.y, hold)
		if shape.deck_gap[i] < 3.0:
			made = minf(made, maxf(shape.heights[i], shape.deck_y[i] - 0.5))
		shape.heights[i] = made
	for i: int in around:
		shape.site_gap[i] = minf(shape.site_gap[i], around[i])


## Le point d'eau auquel le lieu tourne le dos, INF s'il n'en veut pas.
static func _water_near(shape: MapShape, key: String, from: Vector3) -> Vector3:
	var best := Vector3.INF
	if not WATER_SIDE.has(key):
		return best
	var spots: Array[Vector3] = shape.river_line
	if key == "etang":
		spots = []
		for i: int in shape.map.n:
			if shape.map.water[i] == MapBase.Water.POND:
				@warning_ignore("integer_division")
				spots.append(Vector3(shape.world_x(i % shape.map.w), 0, shape.world_z(i / shape.map.w)))
	for spot: Vector3 in spots:
		var flat := spot * Vector3(1, 0, 1)
		if best == Vector3.INF or flat.distance_squared_to(from) < best.distance_squared_to(from):
			best = flat
	return best


## Le ponton part de la rive et avance sur le lac.
func _add_pier(shape: MapShape, title: String, file: String, anchor: Vector3) -> void:
	var map := shape.map
	var way := Vector3.ZERO
	var home := shape.cell_at(anchor.x, anchor.z)
	for i: int in map.n:
		if map.water[i] == MapBase.Water.LAKE:
			@warning_ignore("integer_division")
			var gap := Vector3(i % map.w - home % map.w, 0, i / map.w - home / map.w)
			if gap.length() < 5.0:
				way += gap.normalized()
	way = way.normalized() if way.length() > 0.01 else Vector3.BACK
	var shore := anchor
	for _k: int in 40:
		if shape.ground(shore.x, shore.z) < shape.lake_level + 0.35:
			break
		shore += way * 0.5
	var size := _sizes[file]
	var middle := Transform3D(Basis.looking_at(way), shore + way * (size.size.y * 0.5 - 1.2))
	middle.origin.y = shape.lake_level + 0.55
	_mark_gap(shape, middle, size.size * 0.5)
	_note(shape, "lac", title, file, middle, size, anchor)
