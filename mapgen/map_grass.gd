class_name MapGrass
extends Node3D
## L'herbe, seulement autour de la caméra : des carrés semés dans un autre fil quand on approche, retirés quand on s'éloigne.
## Le tirage dépend de la carte et du carré : l'herbe est au même endroit chez tous les joueurs, et quand on y revient.

const SIDE: float = 12.0 ## m, un carré
const REACH: float = 46.0 ## m, la plus haute herbe disparaît là (voir `portee` dans les matières)
const HIGH: float = 45.0 ## m : caméra plus haute que ça, vue d'ensemble, pas d'herbe
const TASKS: int = 3 ## carrés semés à la fois
const HERBS: String = "res://decor/flore/duvet/duvet_%d.res"
const TALL_FROM: Array[float] = [0.02, 0.02, 0.0, 0.02, -0.05, 0.02, -1.0, -0.02] ## plaques : plus c'est haut, plus elles sont rares
## Par milieu : [herbe, touffes par m², taille]. 0 et 1 sous-bois, 2 et 3 prairie, 4 massettes, 5 forêt profonde, 6 et 7 tapis
const SOWN: Dictionary[int, Array] = {
	MapBase.Bio.MEADOW: [[2, 1.5, 1.0], [3, 0.5, 1.0], [6, 4.6, 1.0]],
	MapBase.Bio.ALPAGE: [[3, 0.5, 0.75], [1, 0.4, 0.8], [6, 4.6, 0.9]],
	MapBase.Bio.FOREST: [[0, 0.7, 0.85], [1, 0.5, 0.9], [7, 4.5, 1.0]],
	MapBase.Bio.DEEP: [[5, 1.1, 0.95], [7, 3.2, 0.9]],
	MapBase.Bio.MARSH: [[4, 1.2, 1.05], [1, 0.6, 0.9], [7, 1.6, 0.9]],
	MapBase.Bio.WATER: [[4, 0.8, 0.85], [1, 0.4, 0.8], [6, 0.8, 0.8]]}
const LAWN: Array = [[2, 0.5, 0.7], [6, 5.5, 0.95]] ## l'herbe de la place, quand elle en a
const REEDS: int = 4 ## la seule qui a les pieds dans l'eau

var shape: MapShape

var _patches: Dictionary[Vector2i, Node3D] = {}
var _tasks: Dictionary[Vector2i, int] = {}
var _sown: Dictionary[Vector2i, Array] = {} ## rempli par les autres fils
var _lock := Mutex.new()
var _wanted: Array[Vector2i] = []
var _home := Vector2i(1 << 20, 0)
var _meshes: Array[ArrayMesh] = []
var _lush := FastNoiseLite.new()
var _levels := PackedFloat32Array() ## m, l'eau dans cette case ou juste à côté


func _init(from: MapShape) -> void:
	shape = from
	var map := shape.map
	_lush.seed = map.o.map_seed
	_lush.frequency = 0.085
	_levels.resize(map.n)
	for i: int in map.n:
		@warning_ignore("integer_division")
		var y := i / map.w
		_levels[i] = -INF
		for row: Array in [[MapBase.Water.LAKE, shape.lake_level], [MapBase.Water.POND, shape.pond_level]]:
			if map.near(i % map.w, y, 1, func(j: int) -> bool: return map.water[j] == row[0]):
				_levels[i] = row[1]


func _ready() -> void:
	var bend := GrassBend.new()
	bend.name = "Passage"
	for k: int in 8:
		var mesh := load(HERBS % k) as ArrayMesh
		_meshes.append(mesh)
		bend.paints.append(mesh.surface_get_material(0) as ShaderMaterial)
	add_child(bend)
	var players := get_node_or_null("../../Players")
	if players != null:
		for player: Node in players.get_children():
			bend.follow(player as Node3D)
		players.child_entered_tree.connect(func(player: Node) -> void: bend.follow(player as Node3D))


func _exit_tree() -> void:
	for home: Vector2i in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[home])
	_tasks.clear()


## Toute l'herbe voulue est posée.
func is_grown() -> bool:
	return _wanted.is_empty() and _tasks.is_empty()


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var home := Vector2i(floori(eye.x / SIDE), floori(eye.z / SIDE))
	if eye.y - shape.ground(eye.x, eye.z) > HIGH:
		home = Vector2i(1 << 20, 0) # loin de tout
	if home != _home:
		_home = home
		_choose()
	for done: Vector2i in _tasks.keys():
		if WorkerThreadPool.is_task_completed(_tasks[done]):
			WorkerThreadPool.wait_for_task_completion(_tasks[done])
			_tasks.erase(done)
			_lock.lock()
			var rows: Array = _sown[done]
			_sown.erase(done)
			_lock.unlock()
			if _gap(done) <= REACH:
				_plant(done, rows)
			break # un carré par image, pour ne jamais saccader
	while _tasks.size() < TASKS and not _wanted.is_empty():
		var next: Vector2i = _wanted.pop_front()
		_tasks[next] = WorkerThreadPool.add_task(_sow.bind(next))


## Du bord du carré de la caméra au bord de celui-ci, en mètres.
func _gap(home: Vector2i) -> float:
	var away := (home - _home).abs() - Vector2i.ONE
	return Vector2(maxi(away.x, 0), maxi(away.y, 0)).length() * SIDE


func _choose() -> void:
	for home: Vector2i in _patches.keys():
		if _gap(home) > REACH:
			_patches[home].queue_free()
			_patches.erase(home)
	_wanted.clear()
	if _home.x == 1 << 20:
		return
	var steps := ceili(REACH / SIDE) + 1
	for dy: int in range(-steps, steps + 1):
		for dx: int in range(-steps, steps + 1):
			var home := _home + Vector2i(dx, dy)
			if _gap(home) <= REACH and not _patches.has(home) and not _tasks.has(home):
				_wanted.append(home)
	_wanted.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - _home).length_squared() < (b - _home).length_squared())


func _plant(home: Vector2i, rows: Array) -> void:
	var patch := Node3D.new()
	patch.name = "Herbe_%d_%d" % [home.x, home.y]
	for k: int in rows.size():
		var places: PackedFloat32Array = rows[k]
		if places.is_empty():
			continue
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _meshes[k]
		@warning_ignore("integer_division")
		many.instance_count = places.size() / 12
		many.buffer = places
		var made := MultiMeshInstance3D.new()
		made.multimesh = many
		made.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		made.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		patch.add_child(made)
	add_child(patch)
	_patches[home] = patch


## Dans un autre fil : ne fait que lire la carte.
func _sow(home: Vector2i) -> void:
	var rows: Array[PackedFloat32Array] = []
	rows.resize(8)
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([shape.map.o.map_seed, home])
	var most := 7.0 # touffes par m² dans le milieu le plus fourni
	for _k: int in int(SIDE * SIDE * most):
		var x := (home.x + dice.randf()) * SIDE
		var z := (home.y + dice.randf()) * SIDE
		var pick := dice.randf() * most
		var luck := dice.randf()
		var turn := dice.randf() * TAU
		if not shape.is_inside(Vector3(x, 0, z), 0.0):
			continue
		var bio := shape.bio_at(x, z)
		for kind: Array in (LAWN if bio == MapBase.Bio.VILLAGE and shape.is_green(x, z) else SOWN.get(bio, [])):
			pick -= kind[1]
			if pick < 0.0:
				var spot := _spot(x, z, kind[0])
				if spot.w > 0.0:
					_add(rows, kind[0], spot, _lean(x, z), turn, kind[2] * spot.w * lerpf(0.75, 1.15, luck))
				break
	_lock.lock()
	_sown[home] = rows
	_lock.unlock()


## Où, et de quelle taille ; w = 0 : rien ne pousse là.
func _spot(x: float, z: float, herb: int) -> Vector4:
	var i := shape.fine_at(x, z)
	var gap := minf(shape.road_gap[i], shape.site_gap[i])
	if gap < (0.15 if herb >= 6 else 0.45) or shape.normal(i).y < 0.77:
		return Vector4.ZERO
	var lush := _lush.get_noise_2d(x + herb * 130.0, z) # des plaques, chaque herbe les siennes
	if lush < TALL_FROM[herb]:
		return Vector4.ZERO
	var y := shape.ground(x, z)
	var cell := shape.cell_at(x, z)
	if shape.deck_gap[i] < 0.3 and shape.deck_y[i] - y < 1.3: # elle percerait le tablier
		return Vector4.ZERO
	if y < maxf(_levels[cell], shape.river_top[i]) + (-0.4 if herb == REEDS else 0.04) or shape.river_gap[i] < 0.4:
		return Vector4.ZERO
	var trampled := 1.0 if herb >= 6 else lerpf(0.35, 1.0, smoothstep(0.6, 3.6, shape.site_gap[i])) # rase au pied des maisons
	return Vector4(x, y - 0.05, z, clampf(0.75 + maxf(lush, 0.0) * 0.8 + gap * 0.1, 0.6, 1.15) * trampled)


## La pente sous la touffe, mesurée sur sa largeur. L'herbe pousse un peu vers le ciel : elle ne suit pas tout à fait.
func _lean(x: float, z: float) -> Vector3:
	const HALF: float = 0.35
	var up := Vector3(shape.ground(x - HALF, z) - shape.ground(x + HALF, z), HALF * 2.0, shape.ground(x, z - HALF) - shape.ground(x, z + HALF))
	return up.normalized().slerp(Vector3.UP, 0.1)


static func _add(rows: Array[PackedFloat32Array], herb: int, spot: Vector4, up: Vector3, turn: float, size: float) -> void:
	var b := (Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, turn)).scaled_local(Vector3.ONE * size)
	rows[herb].append_array([b.x.x, b.y.x, b.z.x, spot.x, b.x.y, b.y.y, b.z.y, spot.y, b.x.z, b.y.z, b.z.z, spot.z])
