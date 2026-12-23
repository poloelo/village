extends "res://tools/feel_check.gd"
## Test automatique des virages : marcher en tournant la caméra, changer de direction, tourner sur place.
## godot --headless --fixed-fps 60 --path . -- --part=virages --check=DOSSIER
## --photos : avec une fenêtre, sans --headless.

const CONTACT: float = 0.02 ## m, semelle considérée au sol
const SKATE: float = 5.0 ## cm de glisse par appui, en moyenne
const HARSH_SKATE: float = 10.0 ## le même, quand la direction change d'un coup ou très vite
const PIVOT: float = 15.0 ## degrés de pivot par appui, en moyenne
const RADIUS: float = 21.0 ## cm entre un pied et sa place dans l'animation, au pire : au-delà les jambes paraissent élastiques
const TWIST: float = 55.0 ## degrés entre un pied et le bassin, au pire (99 % du temps)

var _was: Array[Array] = [[], []] ## talon, pointe à l'image d'avant
var _skate: Array[float] = [0.0, 0.0]
var _pivot: Array[float] = [0.0, 0.0]
var _touch: Array[int] = [0, 0]
var _contacts: Array[Vector2] = [] ## [cm glissés, degrés pivotés] par appui
var _twists: Array[float] = []
var _flying: int = 0
var _off: Array[float] = [] ## cm entre un pied et sa place dans l'animation
var _far: float = 0.0 ## cm à plat entre un pied et sa hanche, au pire
var _jerk: float = 0.0 ## m/s, plus grande vitesse d'un pied par rapport au corps
var _at: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _cross: float = 1.0 ## m entre les chevilles, de côté ; négatif : jambes croisées


func _run() -> void:
	_s.solo.start(Solo.Kind.SANDBOX, 1)
	while not _s.running:
		await get_tree().physics_frame
	await _wait(0.3)
	_m = _s.me.moves
	_s.players[2].place(Vector3(-15, 0.1, -15))
	_s.me.anim.motion._skeleton.add_child(PoseStep.make("Mesure", _probe_turn))
	await _case("Tout droit", [KEY_W], 0.0, 0.0)
	await _case("Marche, caméra à 90° par s", [KEY_W], 90.0, 0.0)
	await _case("Marche, caméra à 180° par s", [KEY_W], 180.0, 0.0)
	await _case("Marche en zigzag", [KEY_W], 150.0, 0.7)
	await _case("Course tout droit", [KEY_SHIFT, KEY_W], 0.0, 0.0)
	await _case("Course, caméra à 120° par s", [KEY_SHIFT, KEY_W], 120.0, 0.0)
	await _corners("Marche, angles droits", false)
	await _corners("Course, angles droits", true)
	await _case("Sur place, caméra à 120° par s", [], 120.0, 0.0)
	await _case("Sur place, coups d'œil rapides", [], 300.0, 0.6)
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


## Tout droit : le long du grand chemin. En rond : au bout du parcours, où rien ne gêne.
func _begin(round_trip: bool) -> void:
	_release()
	_put(Vector3(1, 0.02, 41) if round_trip else Vector3(0, 0.02, 17), Vector3.FORWARD)
	await _wait(0.5)


func _clear() -> void:
	_contacts.clear()
	_twists.clear()
	_flying = 0
	_cross = 1.0
	_off.clear()
	_far = 0.0
	_jerk = 0.0
	_at = [Vector3.INF, Vector3.INF]
	_was = [[], []]
	_skate = [0.0, 0.0]
	_pivot = [0.0, 0.0]
	_touch = [0, 0]


## `swap` : s avant de tourner dans l'autre sens, 0 pour toujours le même.
func _case(title: String, keys: Array[Key], speed: float, swap: float) -> void:
	await _begin(speed > 0.0)
	_hold(keys)
	await _wait(0.6)
	_clear()
	var sign := 1.0
	var bumps := 0
	var frames := 240
	for frame: int in frames:
		if swap > 0.0 and frame % int(swap * 60.0) == 0:
			sign = -sign
		if keys.is_empty() and swap > 0.0 and frame % 72 > 24:
			pass # il regarde un moment avant le prochain coup d'œil
		else:
			_s.me.intent.yaw += deg_to_rad(speed) * sign / 60.0
		if frame % 8 == 0 and frame < 96: # douze images de suite, à lire comme un film
			await _photo("%s_%02d" % [title.validate_filename().replace(" ", "_").replace(",", ""), frame / 8])
		await get_tree().physics_frame
		bumps += int(_s.me.is_on_wall())
	_release()
	if bumps > 0:
		print("info   %s : %d images contre un mur" % [title, bumps])
	_judge(title, not keys.is_empty(), swap > 0.0 or speed > 150.0)


func _corners(title: String, run: bool) -> void:
	await _begin(true)
	if run:
		_key(KEY_SHIFT, true)
	var order: Array[Key] = [KEY_W, KEY_D, KEY_S, KEY_A]
	_key(KEY_W, true)
	await _wait(0.6)
	_clear()
	for k: int in range(1, 9):
		_key(order[(k - 1) % 4], false)
		_key(order[k % 4], true)
		await _wait(0.5)
	_release()
	_judge(title, true, true)


func _judge(title: String, moving: bool, harsh: bool) -> void:
	var mean := Vector2.ZERO
	for contact: Vector2 in _contacts:
		mean += contact / _contacts.size()
	_twists.sort()
	_off.sort()
	print("info   %s : pied à %.0f cm de l'animation au pire (%.0f neuf fois sur dix), à %.0f cm de la hanche, vitesse %.1f m/s" % [title, _off[-1], _off[int(_off.size() * 0.9)], _far, _jerk])
	var twist: float = _twists[int(_twists.size() * 0.99)] if not _twists.is_empty() else 0.0
	_expect("%s : %d appuis, glisse %.1f cm et pivot %.0f° par appui, pied tordu de %.0f° au pire, chevilles à %.0f cm de côté, les deux pieds en l'air %d images" % [
		title, _contacts.size(), mean.x, mean.y, twist, _cross * 100.0, _flying], mean.x < (HARSH_SKATE if harsh else SKATE) and mean.y < PIVOT and twist < TWIST and _cross > 0.0 and _off[-1] < RADIUS and (moving or _flying == 0))


func _probe_turn(_delta: float) -> void:
	var motion := _s.me.anim.motion
	var skeleton := motion._skeleton
	var world := skeleton.get_global_transform_interpolated()
	var on := 0
	for k: int in 2:
		var foot := world * skeleton.get_bone_global_pose(motion._legs[k][2])
		var heel := foot * (motion._soles[k][0] as Vector3)
		var toe := foot * (motion._soles[k][1] as Vector3)
		var angle := motion._foot_angle(k, foot.basis)
		var ankle := skeleton.get_bone_global_pose(motion._legs[k][2]).origin
		var hip := skeleton.get_bone_global_pose(motion._legs[k][0]).origin
		_off.append(motion._slip[k].length() * 100.0)
		_far = maxf(_far, ((ankle - hip) * Vector3(1, 0, 1)).length() * 100.0)
		if _at[k].is_finite():
			_jerk = maxf(_jerk, ankle.distance_to(_at[k]) * 60.0)
		_at[k] = ankle
		_twists.append(absf(rad_to_deg(angle_difference(atan2(world.basis.z.x, world.basis.z.z), angle))))
		var down := minf(heel.y, toe.y) - world.origin.y < CONTACT
		on += int(down)
		if down and not _was[k].is_empty():
			var low := 0 if heel.y < toe.y else 1
			var before: Vector3 = _was[k][low]
			_skate[k] += (([heel, toe][low] - before) * Vector3(1, 0, 1)).length() * 100.0
			_pivot[k] += absf(rad_to_deg(angle_difference(_was[k][2], angle)))
			_touch[k] += 1
			if _touch[k] >= 90: # un pied qui ne se lève jamais compte aussi
				_end_contact(k)
		elif not down and _touch[k] > 0:
			_end_contact(k)
		_was[k] = [heel, toe, angle]
	_flying += int(on == 0)
	_cross = minf(_cross, skeleton.get_bone_global_pose(motion._legs[0][2]).origin.x - skeleton.get_bone_global_pose(motion._legs[1][2]).origin.x)


func _end_contact(k: int) -> void:
	if _touch[k] > 3:
		_contacts.append(Vector2(_skate[k], _pivot[k]))
	_skate[k] = 0.0
	_pivot[k] = 0.0
	_touch[k] = 0
