extends FloreWalk
## Promenade à travers les cinq milieux : prairie, sous-bois, forêt profonde, berge, marais. Ouvrir herbes.tscn et F6.
## ZQSD et souris pour marcher, 1 2 3 pour la lumière. L'herbe s'écarte devant toi et devant le marcheur de la prairie.

const NAMES: Array[String] = ["Prairie", "Sous-bois", "Forêt profonde", "Berge", "Marais"]
const EDGES: Array[float] = [24.0, 6.0, -10.0, -28.0, -40.0, -62.0] ## m, limites en profondeur
const RIVER: float = -36.5
const WIDE: float = 56.0
## Herbes par milieu : [case de la planche, touffes par m², taille]
const SOWN: Array[Array] = [
	[[2, 1.5, 1.0], [3, 0.55, 1.0], [6, 5.0, 1.0]],
	[[0, 0.55, 0.85], [1, 0.45, 0.9], [7, 6.0, 1.0]],
	[[5, 1.0, 0.95], [7, 4.5, 0.9]],
	[[1, 0.35, 0.8], [4, 0.4, 0.8], [6, 0.8, 0.8]],
	[[4, 1.1, 1.05], [1, 0.6, 0.9], [7, 0.8, 0.9]]]
const TALL: Array[float] = [0.95, 0.95, 1.3, 1.25, 1.4, 0.8, 0.42, 0.3] ## m, par case

var _bumps := FastNoiseLite.new()
var _bend := GrassBend.new()
var _me := Node3D.new()
var _walker: Node3D
var _time: float = 0.0


func _ready() -> void:
	_dice.seed = 5
	_bumps.seed = 9
	_bumps.frequency = 0.035
	_ground()
	_water()
	_trees()
	_grass()
	_people()
	views = {
		"prairie": [Vector3(1.0, 1.7, 21.0), Vector3(-3.0, 0.9, 10.0), 0],
		"passage": [_walker.position * Vector3(1, 0, 1) + Vector3(1.9, 2.3, 2.6), _walker.position + Vector3(0, 0.5, 0), 0],
		"sous_bois": [Vector3(road(5.0), 1.7, 5.0), Vector3(-4.0, 0.8, -6.0), 0],
		"profonde": [Vector3(road(-11.0), 1.7, -11.0), Vector3(4.0, 0.9, -22.0), 0],
		"berge": [Vector3(road(-27.0) + 2.0, 1.8, -27.0), Vector3(-5.0, -0.6, -38.0), 0],
		"marais": [Vector3(road(-41.0), 1.8, -41.0), Vector3(-5.0, 0.3, -52.0), 0]}
	start(Vector3(road(22.0), 0, 22.0), Rect2(-24, -60, 48, 83))


func road(z: float) -> float:
	return sin(z * 0.08) * 3.0


func height(x: float, z: float) -> float:
	var away := smoothstep(1.5, 9.0, absf(x - road(z)))
	var bed := smoothstep(7.5, 1.5, absf(z - RIVER - sin(x * 0.12) * 1.5)) # le lit de la rivière
	var flat_marsh := smoothstep(-38.0, -44.0, z)
	var hills := _bumps.get_noise_2d(x, z) * 2.0 * away + _bumps.get_noise_2d(x * 2.5, z * 2.5) * 0.12
	return lerpf(hills, _bumps.get_noise_2d(x * 3.0, z * 3.0) * 0.5 - 0.35, flat_marsh) - bed * 1.5


## Part de chaque milieu en ce point, avec des limites ondulées.
func shares(x: float, z: float) -> Array[float]:
	var made: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var at := z + _bumps.get_noise_2d(x * 1.5 + 40.0, z * 1.5) * 5.0
	for k: int in 5:
		var high := 1.0 if k == 0 else smoothstep(EDGES[k] + 1.8, EDGES[k] - 1.8, at)
		var low := 1.0 if k == 4 else smoothstep(EDGES[k + 1] - 1.8, EDGES[k + 1] + 1.8, at)
		made[k] = high * low
	return made


func _ground() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 0.8
	var across := int(WIDE / step)
	var along := int((EDGES[0] - EDGES[5] + 20.0) / step)
	for j: int in along + 1:
		for i: int in across + 1:
			var x := i * step - WIDE * 0.5
			var z := j * step + EDGES[5] - 14.0
			var part := shares(x, z)
			tool.set_color(Color(part[1], part[2], part[3], part[4]))
			tool.set_uv2(Vector2((1.0 - smoothstep(0.7, 1.9, absf(x - road(z)))) * (1.0 - part[3]), 0))
			tool.add_vertex(Vector3(x, height(x, z), z))
	for j: int in along:
		for i: int in across:
			var a := j * (across + 1) + i
			for index: int in [a, a + 1, a + across + 1, a + 1, a + across + 2, a + across + 1]:
				tool.add_index(index)
	tool.generate_normals()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://decor/flore/sols.gdshader")
	paint.set_shader_parameter("sols", load(PAINT + "sols.webp"))
	var noise := NoiseTexture2D.new()
	noise.seamless = true
	noise.noise = FastNoiseLite.new()
	(noise.noise as FastNoiseLite).frequency = 0.012
	noise.generate_mipmaps = true
	paint.set_shader_parameter("bruit", noise)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.mesh = tool.commit()
	floor_mesh.material_override = paint
	add_child(floor_mesh)


## Eau simple, en attendant : ce n'est pas le sujet de cet essai.
func _water() -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.16, 0.2, 0.18, 0.82)
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.roughness = 0.08
	var pool := MeshInstance3D.new()
	pool.mesh = PlaneMesh.new()
	(pool.mesh as PlaneMesh).size = Vector2(WIDE, 40.0)
	pool.position = Vector3(0, -0.62, -50.0)
	pool.material_override = paint
	add_child(pool)


func _trees() -> void:
	var oaks: Array = []
	var firs: Array = []
	var taken: Array[Vector2] = []
	for _try: int in 420:
		var at := Vector2(_dice.randf_range(-26, 26), _dice.randf_range(-60, 22))
		var part := shares(at.x, at.y)
		var space := 7.5 if part[1] > 0.5 else (4.4 if part[2] > 0.5 else 0.0)
		if space == 0.0 or absf(at.x - road(at.y)) < 3.2 or taken.any(func(p: Vector2) -> bool: return p.distance_to(at) < space):
			continue
		taken.append(at)
		(oaks if part[1] > 0.5 else firs).append(_place(at.x, at.y, _dice.randf_range(0.85, 1.15)))
	for k: int in 2: # un chêne large, un chêne élancé
		var half := oaks.filter(func(at: Transform3D) -> bool: return oaks.find(at) % 2 == k)
		_crowd(FloreMaker.new(31 + k * 5).broadleaf([13.0, 15.0][k], [0.24, 0.36][k], [0.4, 0.31][k], [15, 17][k]), half, [_bark("ecorce_chene"), _leaves("rameau_chene", 0.1, 0.8)], true)
	_crowd(FloreMaker.new(41).fir(15.0), firs, [_bark("ecorce_sapin"), _leaves("branche_sapin", 0.14, 0.5)], true)


func _grass() -> void:
	var paint := _leaves("herbes", 0.09, 0.5, 0.12)
	_bend.paints = [paint]
	add_child(_bend)
	var places: Array[Array] = [[], [], [], [], [], [], [], []]
	for k: int in 5:
		for kind: Array in SOWN[k]:
			var carpet: bool = kind[0] >= 6
			for _try: int in int(kind[1] * 52.0 * (EDGES[k] - EDGES[k + 1])):
				var x := _dice.randf_range(-26, 26)
				var z := _dice.randf_range(EDGES[k + 1] - 2.0, EDGES[k] + 2.0)
				var ground := height(x, z)
				var gap := absf(x - road(z))
				if _dice.randf() > shares(x, z)[k] or gap < 1.35 or ground < -0.95 or (ground < -0.6 and kind[0] != 4):
					continue
				var lush := _bumps.get_noise_2d(x * 2.4 + kind[0] * 50.0, z * 2.4) # des plaques, chaque herbe les siennes
				if lush < (-1.0 if kind[0] == 6 else (0.04 if carpet else -0.02)): # la prairie est un tapis continu
					continue
				var size: float = kind[2] * _dice.randf_range(0.75, 1.15) * clampf(0.75 + maxf(lush, 0.0) * 0.8 + (gap - 1.35) * 0.1, 0.6, 1.15)
				places[kind[0]].append(_place(x, z, size))
	for cell: int in 8:
		var carpet := cell >= 6
		_crowd(FloreMaker.new(70 + cell).herb(cell, TALL[cell], 4 if carpet else 3, 0.36 if cell == 6 else (0.25 if carpet else 1.0)), places[cell], [paint], false)


func _place(x: float, z: float, size: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _dice.randf() * TAU).scaled(Vector3.ONE * size), Vector3(x, height(x, z) - 0.03, z))


func _people() -> void:
	_walker = (load("res://assets/perso/perso_meshy.glb") as PackedScene).instantiate()
	add_child(_walker)
	var player: AnimationPlayer = _walker.find_children("*", "AnimationPlayer", true, false).front()
	if player != null and player.has_animation("Walk"):
		player.play("Walk")
	_bend.follow(_walker)
	add_child(_me)
	_bend.follow(_me)
	var best := -1.0
	for k: int in 40: # départ au plus épais des hautes herbes
		var turn := k * TAU / 40.0
		var lush := _bumps.get_noise_2d((-10.0 + cos(turn) * 4.5) * 2.4 + 100.0, (13.0 + sin(turn) * 4.5) * 2.4)
		if lush > best:
			best = lush
			_time = turn * 3.0
	_stroll(0.0)


## Le marcheur va et vient dans les hautes herbes de la prairie.
func _stroll(delta: float) -> void:
	_time += delta
	var turn := _time * 1.5 / 4.5 # 1,5 m/s sur un cercle de 4,5 m
	var at := Vector3(-10.0 + cos(turn) * 4.5, 0, 13.0 + sin(turn) * 4.5)
	at.y = height(at.x, at.z)
	_walker.position = at
	_walker.rotation.y = atan2(-sin(turn), cos(turn))


func _process(delta: float) -> void:
	super(delta)
	_stroll(delta)
	_me.position = _camera.position + Vector3.DOWN * 1.7
	var part := shares(_camera.position.x, _camera.position.z)
	($Hud/Milieu as Label).text = "%s   %d images/s" % [NAMES[part.find(part.max())], Engine.get_frames_per_second()]
