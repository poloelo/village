extends "res://tools/move_check.gd"
## Test automatique des gestes de PlayerAnim.WORKS, dans le bac à sable.
## godot --headless --fixed-fps 60 --path . -- --part=gestes --check=DOSSIER [--corps=0]
## --photos : avec une fenêtre, sans --headless.

const SINK: float = 0.06 ## m, enfoncement toléré d'une semelle
const FLOAT: float = 0.15 ## m, la semelle la plus basse doit s'approcher du sol au moins une fois

var _low: float = INF
var _hips := Vector2(INF, -INF)


func _run() -> void:
	var body := int(Session.arg("corps", "0"))
	_s.game.bodies[1] = body
	_s.solo.start(Solo.Kind.SANDBOX, 1)
	while not _s.running:
		await get_tree().physics_frame
	await _wait(0.3)
	var me := _s.me
	_m = me.moves
	print("--- corps %d" % body)
	me.anim.motion._skeleton.add_child(PoseStep.make("Mesure", _probe))
	for work: Array in PlayerAnim.WORKS:
		_put(Vector3(0, 0.02, 10), Vector3.BACK)
		await _wait(0.3)
		me.start_work(work[0])
		await _wait(0.25)
		_low = INF
		_hips = Vector2(INF, -INF)
		var length := me.anim.work_length(work[0])
		var once := is_finite(length)
		var spent := 0.25
		var good: bool = me.anim.state == work[0]
		var span := minf(length, 5.0)
		for part: int in 3:
			var step: float = span * [0.25, 0.25, 0.2][part]
			await _wait(step)
			spent += step
			good = good and me.anim.state == work[0]
			await _photo("%s_%d_%d" % [work[0], body, part])
		_expect("%s : joué, semelle au plus bas %.3f m, bassin de %.2f à %.2f m" % [work[0], _low, _hips.x, _hips.y], good and _low > -SINK and _low < FLOAT and _hips.y < 1.5)
		if once:
			await _wait(length - spent + 0.2)
			var after: StringName = PlayerAnim.NEXT_WORK.get(work[0], &"Idle")
			_expect("%s : suivi de %s" % [work[0], after], me.anim.state == after)
		me.start_work(work[0])
		await _wait(0.2)
		_hold([KEY_W])
		await _wait(0.2)
		_expect("%s : bouger l'arrête" % work[0], me.anim.state == &"Move" and me.work == &"")
		_release()
		await _wait(0.3)
	print("=== %s" % ("TOUT EST BON" if _bad == 0 else "%d ÉCHECS" % _bad))
	get_tree().quit()


func _probe(_delta: float) -> void:
	var motion := _s.me.anim.motion
	var skeleton := motion._skeleton
	for k: int in 2:
		var foot := skeleton.get_bone_global_pose(motion._legs[k][2])
		for sole: Vector3 in [motion._soles[k][0], motion._soles[k][1]]:
			_low = minf(_low, (foot * sole).y)
	var high := skeleton.get_bone_global_pose(motion._hips).origin.y
	_hips = Vector2(minf(_hips.x, high), maxf(_hips.y, high))
