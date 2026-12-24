extends "res://tools/feel_check.gd"
## Test automatique de l'attente : il regarde des deux côtés, ses petits pas passent, ses pieds posés ne glissent pas.
## godot --headless --fixed-fps 60 --path . -- --part=attente --check=DOSSIER [--photos avec une fenêtre, sans --headless]

const LOOKS: float = 22.0 ## degrés, regard minimum de chaque côté


var _seen := Vector2.ZERO ## regard le plus à droite et le plus à gauche, en degrés
var _worst: float = 0.0 ## m glissés par un pied posé
var _off: float = 0.0 ## m entre un pied et sa place dans l'animation
var _forced: int = 0 ## images d'un petit pas que l'animation n'a pas voulu
var _shown: Dictionary[String, float] = {"Head": 0.0, "Chest": 0.0, "Hips": 0.0} ## degrés, pose vraiment affichée
var _own: Array[int] = [0, 0] ## pas faits par l'animation
var _at: Array[Vector3] = [Vector3.INF, Vector3.INF]


func _run() -> void:
	_s.solo.start(Solo.Kind.SANDBOX, 1)
	while not _s.running:
		await get_tree().physics_frame
	await _wait(0.3)
	_m = _s.me.moves
	_s.players[2].place(Vector3(-15, 0.1, -15))
	_put(Vector3(0, 0.02, 17), Vector3.FORWARD)
	await _wait(0.2)
	_hold([KEY_W])
	await _wait(1.0)
	_release()
	await _wait(_s.settings.look_after - 0.5)
	_expect("Calme d'abord : %s" % _s.me.anim.state, _s.me.anim.state == &"Idle")
	await _wait(1.8)
	_expect("Puis il regarde autour : %s" % _s.me.anim.state, _s.me.anim.state == &"LookIdle")
	_s.me.anim.motion._skeleton.add_child(PoseStep.make("MesureAttente", _probe_idle))
	for shot: int in 17:
		await _photo("attente_%02d" % shot)
		await _wait(1.0)
	_expect("Attente : regard de %.0f° à droite à %.0f° à gauche" % [-_seen.x, _seen.y], -_seen.x > LOOKS and _seen.y > LOOKS)
	_expect("Attente : %d et %d pas de l'animation, pieds posés à %.1f cm près, à %.1f cm de leur place, %d images de pas forcé" % [
		_own[0], _own[1], _worst * 100.0, _off * 100.0, _forced], _own[0] >= 3 and _own[1] >= 3 and _worst < 0.01 and _off < 0.05 and _forced == 0)
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


## Lu par la sonde : hors d'elle, le squelette n'a que l'animation, sans les ajouts de BodyMotion.
func _look_of(bone: String) -> float:
	return _shown[bone]


func _probe_idle(_delta: float) -> void:
	var motion := _s.me.anim.motion
	var skeleton := motion._skeleton
	for bone: String in _shown:
		var id := skeleton.find_bone(bone)
		var ahead := skeleton.get_bone_global_pose(id).basis * skeleton.get_bone_global_rest(id).basis.inverse() * Vector3.BACK
		_shown[bone] = rad_to_deg(atan2(ahead.x, ahead.z))
	var look := _shown["Head"]
	_seen = Vector2(minf(_seen.x, look), maxf(_seen.y, look))
	_forced += int(motion._stepping >= 0)
	for k: int in 2:
		var ankle := skeleton.get_global_transform_interpolated() * skeleton.get_bone_global_pose(motion._legs[k][2]).origin
		_off = maxf(_off, motion._slip[k].length())
		if motion._steps_alone(k):
			_own[k] += int(_at[k] != Vector3.INF)
			_at[k] = Vector3.INF
		elif _at[k] == Vector3.INF:
			_at[k] = ankle
		else:
			_worst = maxf(_worst, ((ankle - _at[k]) * Vector3(1, 0, 1)).length())
