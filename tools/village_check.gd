extends Node
## Test automatique de la carte du village : toits, portes, lisière, départs et objets.
## godot --headless --fixed-fps 60 --path . village.tscn -- --solo=0 --part=village --check=.

var _s: Session
var _bad: int = 0


func _ready() -> void:
	_s = get_parent()
	_run()


func _run() -> void:
	var since := Time.get_ticks_msec()
	while not _s.running:
		await get_tree().physics_frame
	print("info   carte prête en %.1f s" % ((Time.get_ticks_msec() - since) / 1000.0))
	await _wait(0.3)
	_starts()
	await _houses()
	await _border()
	print("=== %s" % ("tout est bon" if _bad == 0 else "%d ÉCHEC(S)" % _bad))
	get_tree().quit(_bad)


func _expect(title: String, good: bool) -> void:
	print("%s  %s" % ["ok   " if good else "ÉCHEC", title])
	_bad += int(not good)


func _starts() -> void:
	for at: Vector3 in [_s.game.wolf_start] + _s.game.villager_starts:
		_expect("départ %s libre" % at, _s.me.moves.is_free(at + Vector3.UP * 0.05, 1))
	var yard := _s.get_node("YardMap") as YardMap
	for prop: Prop in _s.props:
		prop.reset()
		var at := prop.global_position * Vector3(1, 0, 1)
		var path := yard.path(_s.game.villager_starts[0], at, false)
		_expect("%s accessible à pied" % prop.name, not path.is_empty() and (path[-1] - at).length() < 1.2)
	_expect("%d lieux connus des bots" % yard.points.size(), yard.points.size() > 100)


func _houses() -> void:
	for house: Node3D in _s.get_node("Village").get_children():
		var roof := house.get_node_or_null("ToitShape") as CollisionShape3D
		if roof == null:
			continue
		var half := (roof.shape as BoxShape3D).size * 0.5
		var up := 0
		var tries := 0
		for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			for shift: float in [-1.4, 0.0, 1.4]:
				var out := side * (absf(side.dot(half)) + 1.2)
				var at := house.global_transform * (out + side.cross(Vector3.UP) * shift + Vector3.UP * 0.02)
				if not _s.me.moves.is_free(at, 3):
					continue
				tries += 1
				_put(at, house.global_basis * -side)
				await _wait(0.05)
				_hold(true)
				for frame: int in 200:
					if _s.me.is_on_floor() and frame in [15, 60, 110]:
						_tap(KEY_SPACE)
					await get_tree().physics_frame
					if _s.me.global_position.y > 2.8 and _s.me.is_on_floor():
						break
				var there := _s.me.global_position.y > 2.8
				await _wait(0.7) # il continue sur la pente, vers le faîte
				_hold(false)
				if there and _s.me.moves.is_free(_s.me.global_position + Vector3.UP * 0.05, 1, 0.08):
					up += 1
				else:
					print("info   %s côté %s décalage %.1f : resté à %s" % [house.name, side, shift, _s.me.global_position])
		_expect("%s : %d montées sur %d" % [house.name, up, tries], up == tries and tries >= 5)
		var yard := _s.get_node("YardMap") as YardMap
		var top := house.global_transform * Vector3(0, roof.position.y + half.y + float(roof.get_meta(&"faite", 0.0)), 0)
		var climb := yard.path(Vector3(0, 0, 8), top, true)
		_expect("%s : les bots savent y monter" % house.name, not climb.is_empty() and climb[-1].distance_to(top) < 0.8)
		var inside := yard.path(Vector3(0, 0, 8), house.global_position, false)
		_expect("%s : on y entre" % house.name, not inside.is_empty() and inside[-1].distance_to(house.global_position) < 0.8)


func _border() -> void:
	var far := 0.0
	for k: int in 24:
		var way := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 24.0)
		var at := way * 38.0 + Vector3.UP * 0.02
		if not _s.me.moves.is_free(at, 3):
			continue
		_put(at, way)
		await _wait(0.05)
		_hold(true)
		for frame: int in 130:
			if frame % 40 == 20:
				_tap(KEY_SPACE)
			await get_tree().physics_frame
		_hold(false)
		far = maxf(far, (_s.me.global_position * Vector3(1, 0, 1)).length())
	_expect("on ne sort pas de la forêt (au plus loin %.1f m)" % far, far > 40.0 and far < 43.5)


func _put(at: Vector3, look: Vector3) -> void:
	_s.me.place(at)
	_s.me.face(look)


func _hold(down: bool) -> void:
	for key: Key in [KEY_SHIFT, KEY_W]:
		_key(key, down)


func _wait(seconds: float) -> void:
	for frame: int in int(seconds * 60):
		await get_tree().physics_frame


func _key(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(key: Key) -> void:
	_key(key, true)
	if key == KEY_SPACE: # tenu : un appui bref ferait un petit saut
		await get_tree().create_timer(0.3, true, true).timeout
	_key(key, false)
