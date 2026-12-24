extends FloreWalk
## Un coin de forêt pour juger l'ambiance « Valve » : végétation peinte, gris-vert, avec le vrai personnage. Ouvrir ambiance.tscn et F6.
## Z Q S D ou flèches : marcher. Souris : regarder. Échap : libérer la souris. 1, 2, 3 : temps couvert, soir, nuit.
## `-- --out=DOSSIER` enregistre les vues et quitte.

const SIZE: float = 90.0 ## m
var _bumps := FastNoiseLite.new()


func _ready() -> void:
	_dice.seed = 12
	_bumps.seed = 4
	_bumps.frequency = 0.03
	_ground()
	_forest()
	_people()
	views = {
		"chemin": [Vector3(road(8.0), 1.75, 8.0), Vector3(road(-6.0), 2.4, -6.0), 0],
		"herbe": [Vector3(road(4.5) - 2.2, 1.1, 5.0), Vector3(-5.0, 1.0, -1.0), 0],
		"arbre": [Vector3(-0.5, 1.8, 6.5), Vector3(-5.2, 5.0, -1.5), 0],
		"soir": [Vector3(road(8.0), 1.75, 8.0), Vector3(road(-6.0), 2.4, -6.0), 1],
		"nuit": [Vector3(road(8.0), 1.75, 8.0), Vector3(road(-6.0), 2.4, -6.0), 2]}
	start(Vector3(road(9.0), 0, 9.0), Rect2(-30, -36, 60, 54))


## Milieu du chemin à cette profondeur.
func road(z: float) -> float:
	return sin(z * 0.09) * 3.2


func height(x: float, z: float) -> float:
	var away := smoothstep(1.5, 9.0, absf(x - road(z)))
	return _bumps.get_noise_2d(x, z) * 2.4 * away + away * 0.5 + _bumps.get_noise_2d(x * 4.0, z * 4.0) * 0.12


func _ground() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 120
	var step := SIZE / count
	for j: int in count + 1:
		for i: int in count + 1:
			var x := i * step - SIZE * 0.5
			var z := j * step - SIZE * 0.5
			var gap := absf(x - road(z))
			tool.set_color(Color(smoothstep(4.0, 11.0, gap) * 0.75, 1.0 - smoothstep(0.7, 2.0, gap), 0))
			tool.add_vertex(Vector3(x, height(x, z), z))
	for j: int in count:
		for i: int in count:
			var a := j * (count + 1) + i
			for index: int in [a, a + 1, a + count + 1, a + 1, a + count + 2, a + count + 1]:
				tool.add_index(index)
	tool.generate_normals()
	var paint := ShaderMaterial.new()
	paint.shader = load("res://decor/flore/sol_peint.gdshader")
	paint.set_shader_parameter("mousse", load(PAINT + "sol_mousse.png"))
	paint.set_shader_parameter("feuilles", load(PAINT + "sol_feuilles.png"))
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


func _forest() -> void:
	var oaks: Array[Array] = [[], []]
	var firs: Array[Array] = [[], [], []]
	var taken: Array[Vector2] = []
	for at: Vector2 in [Vector2(-5.2, -1.5), Vector2(6.4, -9.0), Vector2(-8.5, -19.0)]: # les chênes du bord du chemin
		taken.append(at)
		oaks[taken.size() % 2].append(_place(at.x, at.y, _dice.randf_range(0.95, 1.15)))
	for _try: int in 900:
		var at := Vector2(_dice.randf_range(-42, 42), _dice.randf_range(-42, 20))
		if absf(at.x - road(at.y)) < 5.0 or taken.any(func(p: Vector2) -> bool: return p.distance_to(at) < 4.6):
			continue
		taken.append(at)
		firs[taken.size() % 3].append(_place(at.x, at.y, _dice.randf_range(0.8, 1.2)))
	for k: int in 2:
		_crowd(FloreMaker.new(31 + k * 5).broadleaf([13.0, 15.0][k], [0.24, 0.36][k], [0.4, 0.31][k], [15, 17][k]), oaks[k], [_bark("ecorce_chene"), _leaves("rameau_chene", 0.1, 0.8)], true)
	for k: int in 3:
		_crowd(FloreMaker.new(40 + k).fir([13.0, 16.0, 11.0][k]), firs[k], [_bark("ecorce_sapin"), _leaves("branche_sapin", 0.14, 0.5)], true)
	var tufts: Array[Array] = [[], []]
	for _try: int in 9000:
		var x := _dice.randf_range(-24, 24)
		var z := _dice.randf_range(-30, 14)
		var gap := absf(x - road(z))
		var lush := _bumps.get_noise_2d(x * 2.2 + 90.0, z * 2.2) # des plaques, et des vides entre elles
		if gap < 1.5 or lush < -0.05 + smoothstep(6.0, 14.0, gap) * 0.25:
			continue
		var size := _dice.randf_range(0.45, 0.8) * clampf(0.7 + lush * 1.3 + (gap - 1.5) * 0.12, 0.5, 1.25)
		tufts[int(_dice.randf() < 0.3)].append(_place(x, z, size))
	for k: int in 2:
		_crowd(FloreMaker.new(60 + k).fan(k), tufts[k], [_leaves("herbe", 0.09, 0.5, 0.12)], false)


func _place(x: float, z: float, size: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _dice.randf() * TAU).scaled(Vector3.ONE * size), Vector3(x, height(x, z) - 0.03, z))


func _people() -> void:
	for spot: Array in [[0.9, 3.4, -0.35], [-1.0, -7.5, 0.5]]: # écart au chemin, profondeur, orientation
		var man: Node3D = (load("res://assets/perso/perso_meshy.glb") as PackedScene).instantiate()
		var x: float = road(spot[1]) + spot[0]
		man.position = Vector3(x, height(x, spot[1]), spot[1])
		man.rotation.y = spot[2]
		add_child(man)
		var player: AnimationPlayer = man.find_children("*", "AnimationPlayer", true, false).front()
		if player != null and player.has_animation("Idle"):
			player.play("Idle")
