extends SceneTree
## Fabrique les lieux de la carte dans `decor/batiments/lieux/`. Façade vers +z, sol à y = 0.
## Mêmes pièces et mêmes matières que les maisons : tools/village/cottage_maker.gd.
## godot --headless --path . --script res://tools/mapgen_sites.gd [-- --only forge,prison]
## Attention : écrase ces scènes. Un lieu remplacé par un vrai modèle serait perdu, d'où --only.

const Maker := preload("res://tools/village/cottage_maker.gd")
const HOMES: String = "res://decor/batiments/"
const DIR: String = "res://decor/batiments/lieux/"
const WOOD: String = "bois"
const PALE: String = "bois_clair"
const DARK: String = "noir"
const STONE: String = "pierre"
const SHADE: String = "roche"
const STRAW: String = "chaume"
const CLOTH: String = "toile"
const EARTH: String = "terre"
const CLAY: String = "torchis"
const REED: String = "roseau"
const EMBER: String = "braise"
## nom -> matière, couleur
const LOOKS: Dictionary[String, Array] = {
	WOOD: ["bois", Color(0.40, 0.32, 0.24)], PALE: ["bois", Color(0.51, 0.42, 0.31)], DARK: ["bois", Color(0.17, 0.16, 0.15)],
	STONE: ["pierre", Color(0.60, 0.58, 0.53)], SHADE: ["enduit", Color(0.47, 0.46, 0.42)], STRAW: ["chaume", Color(0.56, 0.50, 0.39)],
	CLOTH: ["toile", Color(0.48, 0.30, 0.26)], EARTH: ["enduit", Color(0.33, 0.27, 0.20)], CLAY: ["enduit", Color(0.52, 0.45, 0.35)],
	REED: ["toile", Color(0.36, 0.42, 0.25)], EMBER: ["vitre", Color(1.0, 0.42, 0.16)]}

var _maker := Maker.new()
var _body: StaticBody3D


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var only := args[args.find("--only") + 1].split(",") if args.has("--only") else PackedStringArray()
	var makers: Dictionary[String, Callable] = {"bucher": _pyre, "forge": _forge, "garde_manger": _granary, "prison": _prison, "cimetiere": _graves,
		"lisiere": _edge, "mine": _mine, "carreau": _pithead, "coupe": _logging, "pieges": _traps, "noyeraie": _walnuts, "ruine": _ruin, "moulin": _mill,
		"nasses": _fish_traps, "ponton": _pier, "etang": _pond, "champ": _scarecrow, "ferme": _farm, "autel": _stones, "prairie": _hives,
		"guet": _lookout, "lanterne": _lantern}
	for title: String in makers:
		if only.is_empty() or only.has(title):
			_maker.begin(title.to_pascal_case())
			_body = _maker._body
			makers[title].call()
			_save(title)
	quit()


func _save(title: String) -> void:
	_commit("Mesh")
	for node: Node in _body.get_children():
		node.owner = _body
	var packed := PackedScene.new()
	packed.pack(_body)
	ResourceSaver.save(packed, DIR + title + ".tscn")
	print(title)
	_body.free()


## Le maillage va dans son fichier : la scène reste courte.
func _commit(title: String) -> void:
	_maker.commit(title)
	var seen := _body.get_node_or_null(title) as MeshInstance3D
	if seen != null:
		var file := DIR + (_body.name as String).to_snake_case() + ("" if title == "Mesh" else "_" + title.to_snake_case()) + ".res"
		ResourceSaver.save(seen.mesh, file, ResourceSaver.FLAG_COMPRESS)
		seen.mesh = load(file)


func _solid(form: Shape3D, at: Transform3D) -> void:
	var made := CollisionShape3D.new()
	made.name = "Forme%d" % (_body.get_child_count() + 1)
	made.shape = form
	made.transform = at
	_body.add_child(made)


static func _at(place: Vector3, turn: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(turn * PI / 180.0), place)


## `place` : milieu de la boîte ; `turn` en degrés.
func _box(place: Vector3, size: Vector3, paint: String, turn: Vector3 = Vector3.ZERO, solid: bool = true) -> void:
	var look := LOOKS[paint]
	var at := _at(place, turn)
	var least := size[size.min_axis_index()]
	var middle := size.x + size.y + size.z - least - size[size.max_axis_index()]
	if paint in [WOOD, PALE] and least < 0.25 and middle > 0.5:
		_maker.planks(at, size, look[1])
	elif paint in [WOOD, PALE] and least > 0.6: # un coffre
		_maker.piece(at, size - Vector3.ONE * 0.05, "bois", look[1] * 0.5, 0.0)
		for up: float in [-0.5, 0.0, 0.5]:
			_maker.piece(at * Transform3D(Basis.IDENTITY, Vector3(0, up * (size.y - 0.1), 0)), Vector3(size.x, size.y * 0.3, size.z), "bois", look[1], 0.015, 0.006)
	elif paint == SHADE and least < 0.4 and size[size.max_axis_index()] > 2.0: # dalles, murets
		_maker.stones(at, size, look[1] * 1.12, 0.6 if size.y < 0.4 else 0.27)
	elif paint == SHADE and least > 0.6: # la même roche que les falaises
		_maker.piece(at, size, "roche", look[1], minf(least * 0.3, 0.4), 0.14)
	elif paint in [STONE, CLAY] and size.y > 1.2 and least < 0.45 and middle > 1.0:
		_maker._wall(at, size, look[0], look[1])
	else: # la roche et la paille sont des masses rondes, le reste est taillé
		var soft := 0.3 if paint in [SHADE, STRAW, EARTH] and least > 0.3 else 0.14
		_maker.piece(at, size, "enduit" if paint == STONE and size.length() < 3.0 else look[0], look[1], minf(least * soft, 0.35), minf(least * (0.1 if soft > 0.2 else 0.04), 0.12))
	if solid:
		var form := BoxShape3D.new()
		form.size = size
		_solid(form, _at(place, turn))


func _pole(place: Vector3, radius: float, height: float, paint: String, turn: Vector3 = Vector3.ZERO, solid: bool = true, top: float = -1.0) -> void:
	_maker.tube(_at(place, turn), radius, height, "enduit" if paint == STONE else LOOKS[paint][0], LOOKS[paint][1], top)
	if solid:
		var form := CylinderShape3D.new()
		form.radius = radius
		form.height = height
		_solid(form, _at(place, turn))


## Toit à deux pans ; `size` : largeur, hauteur, longueur. Le faîte suit z.
func _roof(place: Vector3, size: Vector3, paint: String, turn: Vector3 = Vector3.ZERO) -> void:
	_maker.gable(_at(place, turn), size, LOOKS[paint][1])
	var form := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for z: float in [-0.5, 0.5]:
		for corner: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0, 0.5)]:
			points.append(Vector3(corner.x, corner.y, z) * size)
	form.points = points
	_solid(form, _at(place, turn))


func _instance(file: String, place: Vector3, turn: float = 0.0, big: float = 1.0) -> void:
	var made := (load(file) as PackedScene).instantiate() as Node3D
	made.transform = Transform3D(Basis(Vector3.UP, turn * PI / 180.0).scaled(Vector3.ONE * big), place)
	_body.add_child(made, true)


# --- Village -------------------------------------------------------------

func _pyre() -> void:
	_pole(Vector3(0, 1.7, 0), 0.14, 3.4, DARK)
	for layer: int in 3:
		for k: int in 4 - layer:
			var out := (k - (3 - layer) * 0.5) * 0.5
			_pole(Vector3(out, 0.2 + layer * 0.34, 0) if layer % 2 == 0 else Vector3(0, 0.2 + layer * 0.34, out), 0.17, 2.4 - layer * 0.3,
				PALE if k % 2 else WOOD, Vector3(90, 0, 0) if layer % 2 == 0 else Vector3(0, 0, 90))


func _forge() -> void:
	_box(Vector3(0, 0.08, 0), Vector3(6.4, 0.16, 5.0), SHADE)
	_box(Vector3(0, 1.4, -2.3), Vector3(6.2, 2.6, 0.3), STONE)
	_box(Vector3(-2.95, 1.4, -0.6), Vector3(0.3, 2.6, 3.3), STONE)
	for x: float in [-2.9, 0.0, 2.9]:
		_box(Vector3(x, 1.4, 2.2), Vector3(0.24, 2.6, 0.24), WOOD)
	_box(Vector3(2.9, 1.4, -0.2), Vector3(0.24, 2.6, 0.24), WOOD)
	_roof(Vector3(0, 3.5, 0), Vector3(5.8, 1.7, 7.2), STRAW, Vector3(0, 90, 0))
	_box(Vector3(-1.6, 0.6, -1.5), Vector3(1.7, 1.0, 1.3), STONE) # le foyer et sa cheminée
	_box(Vector3(-1.6, 3.2, -1.7), Vector3(0.9, 4.2, 0.8), STONE)
	_box(Vector3(-1.6, 1.13, -1.3), Vector3(1.1, 0.08, 0.7), EMBER, Vector3.ZERO, false)
	_pole(Vector3(0.8, 0.45, 0.2), 0.3, 0.6, WOOD) # l'enclume
	_box(Vector3(0.8, 0.9, 0.2), Vector3(0.8, 0.3, 0.3), DARK)
	for k: int in 3: # le charbon
		_box(Vector3(2.0 + k % 2 * 0.5, 0.35 + k * 0.12, -1.5 + k * 0.4), Vector3(0.7, 0.45, 0.7), DARK, Vector3(10, k * 35, 8))


func _granary() -> void:
	for x: float in [-1.6, 1.6]:
		for z: float in [-1.6, 1.6]:
			_pole(Vector3(x, 0.5, z), 0.25, 1.0, STONE, Vector3.ZERO, true, 0.18)
			_pole(Vector3(x, 1.02, z), 0.4, 0.1, STONE, Vector3.ZERO, false)
	_box(Vector3(0, 1.17, 0), Vector3(4.2, 0.2, 4.2), WOOD)
	for side: int in [-1, 1]:
		_box(Vector3(side * 1.95, 2.4, 0), Vector3(0.16, 2.3, 4.0), PALE)
		_box(Vector3(side * 1.25, 2.4, 1.92), Vector3(1.4, 2.3, 0.16), PALE)
	_box(Vector3(0, 2.4, -1.92), Vector3(4.0, 2.3, 0.16), PALE)
	_box(Vector3(0, 3.4, 1.92), Vector3(1.1, 0.3, 0.16), WOOD)
	_roof(Vector3(0, 4.4, 0), Vector3(5.0, 1.8, 5.0), STRAW)
	for z: float in [-1.85, 1.85]: # les pignons
		for k: int in 13:
			var x := (k - 6) * 0.31
			var tall := 1.5 * (1.0 - absf(x) / 2.45)
			_box(Vector3(x, 3.45 + tall * 0.5, z), Vector3(0.3, tall, 0.09), PALE, Vector3.ZERO, false)
	_box(Vector3(0, 0.6, 2.95), Vector3(1.1, 0.12, 2.2), WOOD, Vector3(33, 0, 0))
	_box(Vector3(-1.2, 1.6, -1.2), Vector3(0.8, 0.7, 0.8), WOOD)
	_pole(Vector3(1.2, 1.65, -1.1), 0.35, 0.8, PALE)


func _prison() -> void:
	_box(Vector3(0, 0.08, 0), Vector3(5.0, 0.16, 4.2), SHADE)
	_box(Vector3(0, 1.5, -1.9), Vector3(5.0, 2.8, 0.4), STONE)
	for side: int in [-1, 1]:
		_box(Vector3(side * 2.3, 1.5, 0), Vector3(0.4, 2.8, 4.2), STONE)
	_box(Vector3(0, 3.0, 0), Vector3(5.4, 0.3, 4.6), SHADE)
	_box(Vector3(0, 2.7, 1.9), Vector3(4.2, 0.4, 0.4), STONE)
	for k: int in 8: # on voit le prisonnier de la place
		_pole(Vector3(-1.9 + k * 0.54, 1.35, 1.9), 0.05, 2.4, DARK, Vector3.ZERO, false)
	var bars := BoxShape3D.new()
	bars.size = Vector3(4.2, 2.6, 0.2)
	_solid(bars, _at(Vector3(0, 1.4, 1.9), Vector3.ZERO))
	_box(Vector3(0, 1.3, 1.9), Vector3(4.2, 0.1, 0.1), DARK, Vector3.ZERO, false)
	_box(Vector3(-1.4, 0.4, -1.3), Vector3(1.6, 0.3, 0.7), WOOD)


func _graves() -> void:
	for k: int in 8:
		@warning_ignore("integer_division")
		var spot := Vector3(-3.0 + (k % 4) * 2.0, 0, -1.6 + (k / 4) * 2.6)
		if k == 6:
			_box(spot + Vector3(0, 0.02, 0.6), Vector3(0.9, 0.06, 1.7), DARK, Vector3.ZERO, false) # une tombe ouverte
			continue
		_box(spot + Vector3(0, 0.45, -0.4), Vector3(0.7, 0.95, 0.16), STONE if k % 3 else SHADE, Vector3((k * 37) % 11 - 5, (k * 53) % 17 - 8, (k * 29) % 9 - 4))
		_box(spot + Vector3(0, 0.08, 0.6), Vector3(0.8, 0.18, 1.6), EARTH)
	_box(Vector3(0, 1.3, -2.9), Vector3(0.22, 2.6, 0.22), STONE)
	_box(Vector3(0, 1.9, -2.9), Vector3(1.3, 0.22, 0.22), STONE)
	for side: int in [-1, 1]:
		_box(Vector3(side * 4.2, 0.35, 0), Vector3(0.35, 0.7, 6.4), SHADE)
		_box(Vector3(side * 2.6, 0.35, 3.05), Vector3(2.9, 0.7, 0.35), SHADE)
	_box(Vector3(0, 0.35, -3.2), Vector3(8.7, 0.7, 0.35), SHADE)


# --- Lieux de travail ----------------------------------------------------

func _edge() -> void:
	_pole(Vector3(0, 0.3, 0.3), 0.4, 0.6, PALE) # le billot et sa hache
	_box(Vector3(0.15, 0.85, 0.3), Vector3(0.06, 0.8, 0.06), WOOD, Vector3(0, 0, -30), false)
	_box(Vector3(-0.02, 0.62, 0.3), Vector3(0.3, 0.16, 0.05), SHADE, Vector3(0, 0, -30), false)
	_instance(HOMES + "bois.tscn", Vector3(-1.7, 0, -0.6), 15)
	for x: float in [1.0, 2.6]: # le séchoir à gibier
		_pole(Vector3(x, 0.9, -0.9), 0.07, 1.8, WOOD)
	_pole(Vector3(1.8, 1.75, -0.9), 0.05, 1.9, WOOD, Vector3(0, 0, 90), false)
	for k: int in 3:
		_box(Vector3(1.35 + k * 0.45, 1.35, -0.9), Vector3(0.24, 0.7, 0.08), CLOTH, Vector3(0, k * 9, 0), false)


func _mine() -> void:
	_box(Vector3(0, 1.5, -1.4), Vector3(4.6, 3.4, 1.6), SHADE)
	for side: int in [-1, 1]:
		_box(Vector3(side * 1.9, 1.3, 0.2), Vector3(1.2, 2.8, 2.4), SHADE, Vector3(0, side * 6, side * -4))
		_box(Vector3(side * 1.1, 1.15, 0.9), Vector3(0.28, 2.3, 0.28), WOOD)
		_box(Vector3(side * 0.35, 0.05, 1.2), Vector3(0.08, 0.08, 3.4), DARK, Vector3.ZERO, false)
	_box(Vector3(0, 2.75, 0.2), Vector3(4.4, 0.9, 2.3), SHADE, Vector3(5, 0, 3))
	_box(Vector3(0, 2.4, 0.95), Vector3(2.9, 0.3, 0.34), WOOD)
	_box(Vector3(0, 1.15, -0.57), Vector3(2.0, 2.3, 0.08), DARK)
	for k: int in 4:
		_box(Vector3(0, 0.02, 0.0 + k * 0.8), Vector3(1.1, 0.06, 0.2), WOOD, Vector3.ZERO, false)
	_commit("Mesh")
	for k: int in 9: # des blocs éboulés, pour casser la masse
		var out := Vector3((k % 5 - 2) * 1.05, 3.0 + (k % 3) * 0.12, -0.3) if k < 5 else Vector3(2.35 if k % 2 else -2.35, 0.4 + (k % 3) * 0.6, (k % 4) * 0.4 - 0.6)
		_box(out, Vector3(1.1, 0.8, 1.0) * (0.8 + (k * 3 % 5) * 0.08), SHADE, Vector3(k * 23 % 40 - 20, k * 47, k * 31 % 30 - 15), false)
	_commit("DebordeBlocs")


func _pithead() -> void:
	for k: int in 6: # les tas de charbon
		var out := Vector3(cos(k * 1.05), 0, sin(k * 1.05)) * 0.8
		_box(Vector3(-1.6, 0.35, -0.6) + out, Vector3(1.0, 0.8, 1.0), DARK, Vector3(k * 13, k * 31, 12))
	_box(Vector3(-1.6, 0.85, -0.6), Vector3(1.2, 0.9, 1.1), DARK, Vector3(12, 40, 8))
	_box(Vector3(1.7, 0.75, 0), Vector3(1.2, 0.7, 1.8), WOOD) # le wagonnet
	_box(Vector3(1.7, 1.05, 0), Vector3(1.0, 0.3, 1.6), DARK, Vector3(0, 4, 0), false)
	for x: float in [1.05, 2.35]:
		for z: float in [-0.55, 0.55]:
			_pole(Vector3(x, 0.28, z), 0.28, 0.1, SHADE, Vector3(0, 0, 90), false)
	for x: float in [1.35, 2.05]:
		_box(Vector3(x, 0.03, 0), Vector3(0.08, 0.06, 4.0), DARK, Vector3.ZERO, false)


func _logging() -> void:
	for spot: Vector3 in [Vector3(-2.6, 0.25, 1.2), Vector3(2.7, 0.2, -1.4), Vector3(2.1, 0.25, 1.6)]:
		_pole(spot, 0.4, 0.5, WOOD, Vector3.ZERO, true, 0.34)
		_pole(spot + Vector3.UP * 0.26, 0.31, 0.03, PALE, Vector3.ZERO, false)
	for row: Array in [[-0.5, 0.28], [0.12, 0.28], [0.74, 0.28], [-0.2, 0.8], [0.43, 0.8], [0.12, 1.3]]: # les grumes
		_pole(Vector3(-0.6, row[1], -1.2 + row[0]), 0.29, 3.6, WOOD, Vector3(0, 0, 90))
	for x: float in [-0.7, 0.7]: # le chevalet
		for tilt: float in [-28.0, 28.0]:
			_box(Vector3(x, 0.45, 1.3), Vector3(0.1, 1.15, 0.1), PALE, Vector3(tilt, 0, 0))
	_pole(Vector3(0, 0.75, 1.3), 0.16, 2.2, WOOD, Vector3(0, 0, 90))


func _traps() -> void:
	for spot: Vector3 in [Vector3(-1.6, 0, 0.4), Vector3(0.3, 0, -1.0), Vector3(1.7, 0, 0.7)]: # des mâchoires
		_pole(spot + Vector3.UP * 0.05, 0.42, 0.08, SHADE, Vector3.ZERO, false)
		for k: int in 8:
			var out := Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0))
			_pole(spot + out * 0.38 + Vector3.UP * 0.18, 0.05, 0.24, DARK, Vector3.ZERO, false, 0.0)
	for x: float in [-1.4, 1.1]: # la potence à collets
		_pole(Vector3(x, 1.0, -1.7), 0.08, 2.0, WOOD)
	_pole(Vector3(-0.15, 1.9, -1.7), 0.06, 2.9, WOOD, Vector3(0, 0, 90), false)
	for k: int in 3:
		_box(Vector3(-0.9 + k * 0.7, 1.55, -1.7), Vector3(0.03, 0.7, 0.03), STRAW, Vector3.ZERO, false)
	_box(Vector3(1.9, 0.35, -1.2), Vector3(0.9, 0.7, 0.7), PALE)


func _walnuts() -> void:
	for k: int in 4:
		_instance("res://decor/flore/arbres/chene_%d.tscn" % (k + 1), Vector3(-3.2 + (k % 2) * 6.4 + k * 0.3, 0, -3.4 if k < 2 else 2.2), k * 80.0, 0.9)
	for side: int in [-1, 1]: # l'échelle
		_box(Vector3(-2.75 + side * 0.22, 1.3, -2.7), Vector3(0.07, 2.8, 0.07), PALE, Vector3(-14, 0, 0))
	for k: int in 6:
		_box(Vector3(-2.75, 0.35 + k * 0.4, -2.47 - k * 0.1), Vector3(0.44, 0.05, 0.05), PALE, Vector3.ZERO, false)
	for spot: Vector3 in [Vector3(0.2, 0.22, 0.4), Vector3(0.9, 0.22, 0.1), Vector3(-1.4, 0.22, -1.9)]: # les paniers
		_pole(spot, 0.3, 0.44, STRAW, Vector3.ZERO, true, 0.38)
		_pole(spot + Vector3.UP * 0.2, 0.34, 0.06, WOOD, Vector3.ZERO, false)
	# Le feuillage dépasse du sol à aplanir : seuls les troncs comptent.
	for node: Node in _body.get_children():
		if node.name.begins_with("Chene"):
			node.name = "Deborde" + node.name


func _ruin() -> void:
	_box(Vector3(0, 0.05, 0), Vector3(5.6, 0.1, 4.6), EARTH)
	_box(Vector3(0, 1.1, -2.2), Vector3(5.6, 2.2, 0.22), CLAY)
	_box(Vector3(-2.7, 0.8, -0.4), Vector3(0.22, 1.6, 3.6), CLAY)
	_box(Vector3(2.7, 0.5, -1.2), Vector3(0.22, 1.0, 2.0), CLAY)
	_box(Vector3(-1.9, 0.6, 2.2), Vector3(1.6, 1.2, 0.22), CLAY, Vector3(-8, 0, 3))
	for row: Array in [[Vector3(-2.6, 1.4, 2.1), 6.0], [Vector3(2.6, 1.2, 2.1), -9.0], [Vector3(2.6, 1.5, -2.1), 0.0]]:
		_box(row[0], Vector3(0.22, 2.8, 0.22), DARK, Vector3(0, 0, row[1]))
	_box(Vector3(-0.9, 1.7, -0.9), Vector3(3.4, 0.14, 2.8), STRAW, Vector3(28, 6, 10)) # le toit effondré
	_box(Vector3(1.2, 0.5, 0.5), Vector3(0.2, 0.2, 3.6), DARK, Vector3(-14, 35, 0))
	_box(Vector3(1.4, 0.3, -1.4), Vector3(1.0, 0.5, 0.7), WOOD, Vector3(0, 20, 0))


func _mill() -> void:
	_instance(HOMES + "maison_2.tscn", Vector3.ZERO)
	_box(Vector3(2.6, 0.5, 3.5), Vector3(0.9, 0.9, 0.6), STRAW, Vector3(0, 12, 0)) # les sacs
	_box(Vector3(1.7, 0.35, 3.6), Vector3(0.8, 0.6, 0.5), STRAW, Vector3(0, -9, 0))
	_commit("Mesh")
	var centre := Vector3(0, 1.2, -4.0) # la roue, dos à la maison, au-dessus de l'eau
	_pole(centre + Vector3(0, 0, 0.5), 0.14, 2.2, DARK, Vector3(90, 0, 0), false)
	for k: int in 12:
		var a := k * TAU / 12.0
		var out := Vector3(cos(a), sin(a), 0)
		_box(centre + out * 1.9, Vector3(0.5, 0.08, 1.1), PALE, Vector3(0, 0, a * 180.0 / PI), false)
		for z: float in [-0.5, 0.5]:
			_box(centre + out * 1.85 + Vector3(0, 0, z), Vector3(0.12, 1.02, 0.1), WOOD, Vector3(0, 0, a * 180.0 / PI), false)
			if k % 2 == 0:
				_box(centre + out * 0.9 + Vector3(0, 0, z), Vector3(1.8, 0.1, 0.1), WOOD, Vector3(0, 0, a * 180.0 / PI), false)
	_commit("DebordeRoue")
	var wheel := CylinderShape3D.new()
	wheel.radius = 2.0
	wheel.height = 1.1
	_solid(wheel, _at(centre, Vector3(90, 0, 0)))


func _fish_traps() -> void:
	for k: int in 3:
		_pole(Vector3(-0.8 + k * 0.75, 0.3, 0.1 + (k % 2) * 0.5), 0.3, 1.1, STRAW, Vector3(90, k * 25, 0), true, 0.18)
	for x: float in [-1.1, 1.1]:
		_pole(Vector3(x, 0.8, -0.7), 0.07, 1.6, WOOD)
	_pole(Vector3(0, 1.45, -0.7), 0.05, 2.4, WOOD, Vector3(0, 0, 90), false)
	_box(Vector3(0, 1.05, -0.7), Vector3(1.9, 0.75, 0.03), SHADE, Vector3.ZERO, false) # le filet qui sèche


func _pier() -> void:
	for k: int in 14:
		_box(Vector3(0, -0.05, -4.2 + k * 0.64), Vector3(2.2, 0.1, 0.58), PALE if k % 3 else WOOD, Vector3.ZERO, false)
	var deck := BoxShape3D.new()
	deck.size = Vector3(2.2, 0.3, 9.0)
	_solid(deck, _at(Vector3(0, -0.15, 0), Vector3.ZERO))
	for z: float in [-4.2, -1.4, 1.4]:
		for side: int in [-1, 1]:
			_pole(Vector3(side * 1.05, -1.2, z), 0.12, 3.6, WOOD)
	_pole(Vector3(0.6, 0.25, -3.4), 0.26, 0.5, WOOD)
	_pole(Vector3(-0.7, 0.9, -3.8), 0.03, 2.6, PALE, Vector3(-50, 0, 0), false)


func _pond() -> void:
	_box(Vector3(0, 0.12, -0.6), Vector3(2.4, 0.16, 1.0), PALE)
	for k: int in 2:
		_pole(Vector3(-0.8 + k * 1.5, 0.2, 0.5), 0.2, 0.4, WOOD, Vector3.ZERO, true, 0.26)
	for k: int in 9: # des roseaux
		_pole(Vector3(-1.5 + (k * 0.37), 0.7 + (k % 3) * 0.15, -1.2 - (k % 2) * 0.3), 0.03, 1.5 + (k % 3) * 0.3, REED, Vector3(k % 5 - 2, 0, k % 4 - 1) * 3.0, false)


func _scarecrow() -> void:
	_box(Vector3(0, 1.0, 0), Vector3(0.1, 2.0, 0.1), WOOD)
	_box(Vector3(0, 1.45, 0), Vector3(1.7, 0.09, 0.09), WOOD, Vector3(0, 0, 4), false)
	_box(Vector3(0, 1.25, 0), Vector3(0.55, 0.8, 0.28), CLOTH, Vector3.ZERO, false)
	_pole(Vector3(0, 1.88, 0), 0.19, 0.34, STRAW, Vector3.ZERO, false)
	_pole(Vector3(0, 2.1, 0), 0.38, 0.05, DARK, Vector3.ZERO, false)
	_pole(Vector3(0, 2.25, 0), 0.2, 0.28, DARK, Vector3.ZERO, false, 0.12)


func _farm() -> void:
	_instance(HOMES + "maison_5.tscn", Vector3(-2, 0, 0))
	_instance(HOMES + "foin.tscn", Vector3(3.4, 0, -1.8), 20)
	_instance(HOMES + "foin.tscn", Vector3(4.9, 0, -0.6), 55)
	_instance(HOMES + "charrette.tscn", Vector3(4.2, 0, 2.2), 70)


func _stones() -> void:
	for k: int in 7:
		var out := Vector3(sin(k * TAU / 7.0 + PI / 7.0), 0, cos(k * TAU / 7.0 + PI / 7.0)) * 3.6
		var tall := 2.2 + (k * 5 % 4) * 0.4
		_box(out + Vector3.UP * tall * 0.45, Vector3(0.9, tall, 0.5), SHADE if k % 2 else STONE, Vector3(k % 3 * 3 - 3, rad_to_deg(atan2(out.x, out.z)), k % 4 * 3 - 4))
	for side: int in [-1, 1]:
		_box(Vector3(side * 0.7, 0.35, 0), Vector3(0.4, 0.7, 0.8), SHADE)
	_box(Vector3(0, 0.82, 0), Vector3(2.3, 0.26, 1.2), STONE, Vector3(0, 2, 1))


func _hives() -> void:
	for k: int in 4:
		var spot := Vector3(-1.5 + k, 0, (k % 2) * 0.3)
		_box(spot + Vector3.UP * 0.25, Vector3(0.7, 0.1, 0.7), PALE)
		_box(spot + Vector3.UP * 0.1, Vector3(0.5, 0.2, 0.5), WOOD)
		_pole(spot + Vector3.UP * 0.5, 0.3, 0.4, STRAW, Vector3.ZERO, true, 0.26)
		_pole(spot + Vector3.UP * 0.8, 0.26, 0.2, STRAW, Vector3.ZERO, false, 0.08)


# --- Guets et lanternes ----------------------------------------------------

## Une estrade basse au pied des à-pics : d'en haut, on verrait trop.
func _lookout() -> void:
	_box(Vector3(0, 1.22, 0), Vector3(2.6, 0.16, 2.6), PALE)
	for x: float in [-1.15, 1.15]:
		for z: float in [-1.15, 1.15]:
			_box(Vector3(x, 1.1, z), Vector3(0.18, 2.3, 0.18), WOOD)
	for side: int in [-1, 1]:
		_box(Vector3(side * 1.15, 2.15, 0), Vector3(0.1, 0.1, 2.3), WOOD, Vector3.ZERO, false)
	_box(Vector3(0, 2.15, -1.15), Vector3(2.3, 0.1, 0.1), WOOD, Vector3.ZERO, false)
	_box(Vector3(0, 0.6, 2.35), Vector3(1.2, 0.12, 2.5), PALE, Vector3(29, 0, 0))
	for k: int in 3: # la longue-vue
		_pole(Vector3(sin(k * TAU / 3.0) * 0.18, 1.85, -0.6 + cos(k * TAU / 3.0) * 0.18), 0.03, 1.15, DARK, Vector3(cos(k * TAU / 3.0) * -14, 0, sin(k * TAU / 3.0) * 14), false)
	_pole(Vector3(0, 2.5, -0.75), 0.07, 1.0, CLOTH, Vector3(-84, 0, 0), false, 0.11)


func _lantern() -> void:
	_box(Vector3(0, 1.3, 0), Vector3(0.14, 2.6, 0.14), WOOD)
	_box(Vector3(0, 2.5, 0.3), Vector3(0.09, 0.09, 0.7), WOOD, Vector3.ZERO, false)
	_box(Vector3(0, 2.38, 0.55), Vector3(0.24, 0.05, 0.24), DARK, Vector3.ZERO, false)
	_box(Vector3(0, 2.02, 0.55), Vector3(0.24, 0.05, 0.24), DARK, Vector3.ZERO, false)
	_commit("Mesh")
	var glass := MeshInstance3D.new()
	glass.name = "Verre"
	var box := BoxMesh.new()
	box.size = Vector3(0.17, 0.3, 0.17)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.8, 0.45)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.68, 0.3)
	glow.emission_energy_multiplier = 2.0
	box.material = glow
	glass.mesh = box
	glass.position = Vector3(0, 2.2, 0.55)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(glass)
	var light := OmniLight3D.new()
	light.name = "Lumiere"
	light.position = Vector3(0, 2.2, 0.75)
	light.light_color = Color(1.0, 0.74, 0.42)
	light.light_energy = 2.2
	light.omni_range = 13.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 90.0
	light.distance_fade_length = 20.0
	_body.add_child(light)
