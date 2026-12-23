extends SceneTree
## Dessine les textures à gros pixels du décor. Étape 1 sur 2, avant build.gd :
## godot --headless --path . -s tools/village/textures.gd

const OUT := "res://decor/textures/"
const OAK: Array[Color] = [Color8(62, 80, 40), Color8(80, 101, 49), Color8(101, 124, 60), Color8(124, 148, 76), Color8(146, 166, 92)]
const BIRCH: Array[Color] = [Color8(92, 100, 44), Color8(118, 126, 56), Color8(143, 150, 70), Color8(168, 172, 88), Color8(188, 188, 108)]
const PINE: Array[Color] = [Color8(38, 56, 40), Color8(49, 71, 48), Color8(62, 87, 56), Color8(78, 104, 66), Color8(94, 120, 76)]

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.seed = 7
	_leaves("feuilles_chene", OAK, 105, 8.0, 0.5)
	_leaves("feuilles_bouleau", BIRCH, 95, 5.5, 0.62)
	_pine()
	_blades("herbe", 32, 13, [Color8(94, 116, 56), Color8(112, 137, 70), Color8(127, 154, 85), Color8(147, 170, 100)], false)
	_blades("ble", 32, 12, [Color8(158, 128, 62), Color8(184, 150, 78), Color8(203, 170, 94), Color8(218, 190, 116)], true)
	_grain()
	_ground()
	quit()


func _new(size: int, fill: Color) -> Image:
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	image.fill(fill)
	return image


func _dot(image: Image, x: int, y: int, color: Color) -> void:
	if x >= 0 and y >= 0 and x < image.get_width() and y < image.get_height():
		image.set_pixel(x, y, color)


## Les pixels vides prennent la couleur du feuillage : sinon un liseré noir apparaît de loin.
func _save(image: Image, title: String, under: Color) -> void:
	for y: int in image.get_height():
		for x: int in image.get_width():
			if image.get_pixel(x, y).a < 0.5:
				image.set_pixel(x, y, Color(under, 0.0))
	image.save_png(OUT + title + ".png")


## Un bouquet de feuilles, des plus sombres au fond aux plus claires devant.
func _leaves(title: String, colors: Array[Color], count: int, length: float, thin: float) -> void:
	var image := _new(64, Color(0, 0, 0, 0))
	for k: int in count:
		var depth := float(k) / count
		var away := sqrt(_rng.randf()) * lerpf(27.0, 22.0, depth)
		var at := Vector2(32, 32) + Vector2.from_angle(_rng.randf() * TAU) * away
		var way := (at - Vector2(32, 32)).normalized().rotated(_rng.randf_range(-0.9, 0.9))
		var shade := clampi(int(depth * 4.0 + _rng.randf_range(-0.6, 0.9)), 0, 4)
		var half := length * 0.5
		for y: int in range(-6, 7):
			for x: int in range(-6, 7):
				var p := Vector2(x, y)
				var along := p.dot(way) / half
				var side := p.dot(way.orthogonal())
				if absf(along) > 1.0 or absf(side) > half * thin * (1.0 - along * along) + 0.3:
					continue
				var tone := shade - 1 if side > 0.6 and shade > 0 else shade
				_dot(image, int(at.x) + x, int(at.y) + y, colors[tone])
	_save(image, title, colors[1])


## Une branche de sapin vue de dessus : tige du bas vers le haut, rameaux couverts d'aiguilles.
func _pine() -> void:
	var image := _new(64, Color(0, 0, 0, 0))
	for pass_index: int in 2:
		for side: int in [-1, 1]:
			for k: int in 11:
				var from := Vector2(32, 61 - k * 5.2)
				var long := lerpf(25.0, 6.0, k / 10.0) * _rng.randf_range(0.85, 1.05)
				var way := Vector2(side, -0.62).normalized()
				for s: int in int(long):
					var at := from + way * s
					var reach := lerpf(4.0, 1.5, s / long)
					for n: int in range(-int(reach), int(reach) + 1):
						if _rng.randf() < 0.16:
							continue
						var tone := clampi(2 + pass_index - absi(n) / 2 + _rng.randi_range(-1, 1), 0, 4)
						_dot(image, int(at.x + n * 0.3 * side), int(at.y + n), PINE[tone])
	for y: int in range(4, 64):
		_dot(image, 32, y, Color8(82, 62, 42))
	_save(image, "branche_sapin", PINE[1])


func _blades(title: String, size: int, count: int, colors: Array[Color], ear: bool) -> void:
	var image := _new(size, Color(0, 0, 0, 0))
	for k: int in count:
		var x := lerpf(3.0, size - 4.0, (k + _rng.randf()) / count)
		var lean := _rng.randf_range(-0.22, 0.22) * (0.5 if ear else 1.6)
		var tall := _rng.randf_range(0.72, 0.98) * size if ear else _rng.randf_range(0.35, 0.92) * size
		var tone := _rng.randi_range(0, 2)
		for y: int in int(tall):
			var up := y / tall
			var at := x + lean * y * up
			var color := colors[clampi(tone + int(up * 1.8), 0, 3)]
			_dot(image, int(at), size - 1 - y, color)
			if (not ear and up < 0.45) or (ear and up > 0.72):
				_dot(image, int(at) + 1, size - 1 - y, colors[clampi(tone + (y % 2), 0, 3)])
			if ear and up > 0.78 and y % 2 == 0:
				_dot(image, int(at) - 1, size - 1 - y, colors[3])
	_save(image, title, colors[1])


## Gris très clair, multiplié par la couleur unie des matériaux.
func _grain() -> void:
	var fine := _new(32, Color.WHITE)
	var straw := _new(32, Color.WHITE)
	for y: int in 32:
		for x: int in 32:
			var v: float = [0.93, 0.96, 1.0, 1.0][_rng.randi() % 4]
			fine.set_pixel(x, y, Color(v, v, v))
	for x: int in 32:
		var y := 0
		while y < 32:
			var v: float = [0.78, 0.86, 0.93, 1.0][_rng.randi() % 4]
			for n: int in _rng.randi_range(3, 8):
				if y < 32:
					straw.set_pixel(x, y, Color(v, v, v))
				y += 1
	fine.save_png(OUT + "grain.png")
	straw.save_png(OUT + "paille.png")


## Le sol vu de dessus : herbe, chemins, champs et sous-bois. Se repeint dans n'importe quel logiciel.
func _ground() -> void:
	var plan: GDScript = load("res://tools/village/layout.gd")
	var size: int = plan.PIXELS
	var step: float = plan.GROUND / size
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGB8)
	var wide := FastNoiseLite.new()
	wide.seed = 3
	wide.frequency = 0.06
	var fine := FastNoiseLite.new()
	fine.seed = 9
	fine.frequency = 0.35
	var grass := Color(0.498, 0.604, 0.333)
	var dirt := Color(0.718, 0.624, 0.451)
	var litter := Color(0.40, 0.40, 0.235)
	var soil := Color(0.44, 0.335, 0.225)
	for y: int in size:
		for x: int in size:
			var at := Vector2(x - size * 0.5, y - size * 0.5) * step
			var ragged := fine.get_noise_2d(at.x, at.y)
			var large := wide.get_noise_2d(at.x, at.y)
			var color := grass
			if large > 0.16 + ragged * 0.2:
				color = grass.lightened(0.07)
			elif large < -0.2 + ragged * 0.2:
				color = grass.darkened(0.08)
			var far := at.length()
			if far > 30.0 + large * 9.0 + ragged * 3.0:
				color = litter if ragged > -0.12 else litter.darkened(0.12)
				if ragged > 0.3:
					color = Color(0.47, 0.49, 0.27)
			if far < 46.0:
				if plan.to_field(at) < 0.0:
					color = soil if fposmod(at.x, 0.8) < 0.45 else soil.darkened(0.14)
				else:
					var path: float = plan.to_path(at) + ragged * 0.7
					var house: float = plan.to_house(at) + ragged * 0.5
					if path < 0.0 or house < 0.45:
						color = dirt if ragged > -0.25 else dirt.darkened(0.07)
					elif path < 0.35 or house < 0.8:
						color = dirt.lerp(grass, 0.5)
			var v := _rng.randf()
			image.set_pixel(x, y, color.darkened(0.045) if v < 0.2 else (color.lightened(0.035) if v > 0.85 else color))
	image.save_png(OUT + "sol.png")
