extends "res://tools/feel_check.gd"
## Test automatique de la fin d'un lancer : bras, buste et jambes doivent enchaîner sans se figer ni sauter.
## godot --headless --fixed-fps 60 --path . -- --part=lancer --check=DOSSIER

const MAX_FROZEN: int = 3 ## images
const MAX_BACK: float = 5.0 ## m/s, par rapport au corps
const MAX_OFF: float = 25.0 ## degrés entre la direction des pas et celle de la course

var _log: Array[Dictionary] = []


func _run() -> void:
	_s.solo.start(Solo.Kind.SANDBOX, 1)
	while not _s.running:
		await get_tree().physics_frame
	await _wait(0.3)
	_m = _s.me.moves
	_s.me.anim.motion._skeleton.add_child(PoseStep.make("Mesure", _probe))
	for big: bool in [false, true]:
		await _throw("à l'arrêt", [], big)
		await _throw("en marchant", [KEY_W], big)
		await _throw("en courant", [KEY_SHIFT, KEY_W], big)
		await _throw("en courant de côté", [KEY_SHIFT, KEY_D], big)
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


func _throw(title: String, keys: Array, big: bool) -> void:
	var held: Array[Key] = []
	held.assign(keys)
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	var prop: Prop = _s.props.filter(func(p: Prop) -> bool: return p.lourd == big and not p.est_corde)[0]
	prop.put(_s.me.global_position + Vector3(0, 1.1, -0.5))
	prop.set_holder(_s.me)
	await _wait(1.0)
	_mouse(MOUSE_BUTTON_RIGHT, true)
	await _wait(0.2)
	_hold(held)
	await _wait(0.6)
	_log.clear()
	_mouse(MOUSE_BUTTON_RIGHT, false)
	await _wait(1.6)
	_release()
	_judge("%s objet %s" % ["Gros" if big else "Petit", title], not held.is_empty())


## Après le départ de l'objet : temps où le bras reste figé alors qu'il n'est pas revenu, plus vif retour, et pas mal orientés.
func _judge(title: String, moving: bool) -> void:
	var gone := 0
	while gone < _log.size() and _log[gone].aiming:
		gone += 1
	var frozen := 0
	var worst := 0
	var fast := 0.0
	var off := 0.0
	var back := 0
	for k: int in range(gone + 1, _log.size()):
		var speed: float = (_log[k].hand as Vector3).distance_to(_log[k - 1].hand) * 60.0
		var held: float = _log[k].hold
		if held > 0.3:
			frozen = frozen + 1 if speed < 0.6 else 0
			worst = maxi(worst, frozen)
		if held > 0.0:
			back = k - gone
			if held < 0.6: # avant, c'est encore l'élan du geste
				fast = maxf(fast, speed)
		if moving:
			off = maxf(off, _log[k].off)
	_expect("%s : bras figé %d images au plus, revenu en %.2f s, à %.1f m/s au plus ; jambes à %.0f° de la course au pire" % [title, worst, back / 60.0, fast, off],
		gone > 0 and gone < _log.size() and back > 0 and worst <= MAX_FROZEN and back < 45 and fast < MAX_BACK and off < MAX_OFF)


func _probe(_delta: float) -> void:
	var me := _s.me
	var skeleton := me.anim.motion._skeleton
	var travel := me.velocity * Vector3(1, 0, 1)
	var off := absf(rad_to_deg(angle_difference(me._model.rotation.y + me.anim.heading, atan2(travel.x, travel.z)))) if travel.length() > 0.5 else 0.0
	_log.append({"hand": skeleton.get_bone_global_pose(skeleton.find_bone("RightHand")).origin, "aiming": me.is_aiming(), "hold": me.anim._hold, "off": off})
