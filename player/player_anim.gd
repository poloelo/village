class_name PlayerAnim
extends AnimationTree
## Toutes les animations du personnage. On lui donne un état et une allure ; il fond les gestes
## entre eux. Trois étages : le corps entier, les bras qui portent, puis un geste bref par-dessus.
## Vitesses et durées des clips : assets/perso/ANIMATIONS.md

## États du corps, envoyés sur le réseau par leur numéro.
const STATES: Array[StringName] = [&"Idle", &"CarryIdle", &"HeavyIdle", &"WolfIdle",
	&"Move", &"CarryMove", &"HeavyMove", &"WolfMove",
	&"Jump", &"Fall", &"Land", &"Roll", &"RunStop", &"Slide", &"WallJump", &"Climb", &"Hang", &"ClimbUp", &"Vault",
	&"KnockBack", &"Down", &"GetUp", &"Capture"]
## Cycles de marche et de course : [clip, vitesse du sol en m/s, durée en s]
const GAITS: Dictionary[StringName, Array] = {
	&"Move": [[&"Walk", 1.4, 1.0], [&"Run", 4.0, 0.62]],
	&"CarryMove": [[&"CarryWalk", 1.4, 1.0], [&"CarryRun", 4.0, 0.62]],
	&"HeavyMove": [[&"HeavyWalk", 1.6, 0.86]],
	&"WolfMove": [[&"WolfWalk", 1.6, 1.05], [&"WolfRun", 4.6, 0.6]],
}
const ON_GROUND: Array[StringName] = [&"KnockBack", &"Down", &"GetUp"]
## Les mains sont prises : l'objet léger passe dans le dos.
const HANDS_BUSY: Array[StringName] = [&"Roll", &"Slide", &"WallJump", &"Climb", &"Hang", &"ClimbUp", &"Vault"]
const HOLDS: Array[StringName] = [&"CarryIdle", &"HeavyIdle", &"ThrowReady"]
## Gestes brefs : [clip, début]. Le jeu agit dès l'appui, le geste commence donc juste avant son moment utile.
const ACTIONS: Array[Array] = [[&"PickUp", 0.05], [&"Throw", 0.1], [&"WolfAttack", 0.1], [&"Hit", 0.0]]
const UPPER: Array[String] = ["Spine", "Chest", "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand", "Neck", "Head",
	"RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
const FADE: float = 0.13 ## s
const QUICK_FADE: float = 0.06
const QUICK: Array[StringName] = [&"Jump", &"Roll", &"WallJump", &"ClimbUp", &"Vault", &"KnockBack", &"Slide"]

var state: StringName = &"Idle"
var elapsed: float = 0.0 ## s depuis le début de l'état
var pace: float = 1.0 ## m/s pour les cycles de marche, cadence pour le reste

var _player: AnimationPlayer
var _skeleton: Skeleton3D
var _left: int
var _right: int
var _body := AnimationNodeTransition.new()
var _arms := AnimationNodeBlend2.new()
var _act := AnimationNodeOneShot.new()
var _hold: float = 0.0
var _held: StringName = &""


## À placer dans le modèle, à côté de son AnimationPlayer.
static func make(model: Node3D) -> PlayerAnim:
	var made := PlayerAnim.new()
	made.name = "Animations"
	made._player = model.find_children("*", "AnimationPlayer")[0]
	made._skeleton = model.find_children("*", "Skeleton3D")[0]
	made._left = made._skeleton.find_bone("LeftHand")
	made._right = made._skeleton.find_bone("RightHand")
	made.tree_root = made._build()
	model.add_child(made)
	made.anim_player = made.get_path_to(made._player)
	made.active = true
	return made


func _build() -> AnimationNodeBlendTree:
	var tree := AnimationNodeBlendTree.new()
	_body.input_count = STATES.size()
	tree.add_node(&"corps", _body)
	for k: int in STATES.size():
		var title := STATES[k]
		_body.set_input_name(k, title)
		tree.add_node(title, _gait(GAITS[title]) if GAITS.has(title) else _clip(title))
		tree.connect_node(&"corps", k, title)
		if GAITS.has(title):
			_body.set_input_reset(k, false) # on ne change pas de pied en prenant un objet
	tree.add_node(&"allure", AnimationNodeTimeScale.new())
	tree.connect_node(&"allure", 0, &"corps")
	var holds := AnimationNodeTransition.new()
	holds.input_count = HOLDS.size()
	holds.xfade_time = 0.12
	tree.add_node(&"prise", holds)
	for k: int in HOLDS.size():
		holds.set_input_name(k, HOLDS[k])
		tree.add_node("tenir%d" % k, _clip(HOLDS[k]))
		tree.connect_node(&"prise", k, "tenir%d" % k)
	tree.add_node(&"bras", _arms)
	tree.connect_node(&"bras", 0, &"allure")
	tree.connect_node(&"bras", 1, &"prise")
	var actions := AnimationNodeTransition.new()
	actions.input_count = ACTIONS.size()
	tree.add_node(&"choix", actions)
	for k: int in ACTIONS.size():
		actions.set_input_name(k, ACTIONS[k][0])
		tree.add_node("geste%d" % k, _clip(ACTIONS[k][0], ACTIONS[k][1]))
		tree.connect_node(&"choix", k, "geste%d" % k)
	_act.fadein_time = 0.05
	_act.fadeout_time = 0.15
	tree.add_node(&"geste", _act)
	tree.connect_node(&"geste", 0, &"bras")
	tree.connect_node(&"geste", 1, &"choix")
	tree.connect_node(&"output", 0, &"geste")
	for layer: AnimationNode in [_arms, _act]:
		layer.filter_enabled = true
		for bone: String in UPPER:
			layer.set_filter_path(NodePath("Squelette/Skeleton3D:" + bone), true)
	return tree


func _clip(title: StringName, from: float = 0.0) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = title
	if from > 0.0:
		node.use_custom_timeline = true
		node.start_offset = from
		node.timeline_length = _player.get_animation(title).length - from
	return node


## Tous les cycles sont ramenés à 1 s : marche et course se mélangent toujours sur le même pied.
func _gait(cycles: Array) -> AnimationNodeBlendSpace1D:
	var space := AnimationNodeBlendSpace1D.new()
	space.min_space = 0.0
	space.max_space = 10.0
	space.sync = true
	for cycle: Array in cycles:
		var node := _clip(cycle[0])
		node.use_custom_timeline = true
		node.stretch_time_scale = true
		node.timeline_length = 1.0
		node.loop_mode = Animation.LOOP_LINEAR
		space.add_blend_point(node, cycle[1], -1, cycle[0])
	return space


## Pas par seconde pour que les pieds ne glissent pas à cette vitesse.
static func cadence(gait: StringName, speed: float) -> float:
	var slow: Array = GAITS[gait][0]
	var fast: Array = GAITS[gait][-1]
	var stride: float = slow[1] * slow[2]
	if slow != fast:
		stride = lerpf(stride, fast[1] * fast[2], clampf(inverse_lerp(slow[1], fast[1], speed), 0.0, 1.0))
	return speed / stride


## `since` : temps déjà passé dans l'état chez celui qui l'envoie ; -1 s'il est décidé ici.
func show_state(new_state: StringName, new_pace: float, delta: float, since: float = -1.0) -> void:
	elapsed += delta
	var again := since >= 0.0 and since + 0.05 < elapsed - 0.15 and not GAITS.has(new_state)
	if new_state != state or again:
		_body.xfade_time = QUICK_FADE if QUICK.has(new_state) else FADE
		if new_state == state: # même geste, recommencé : on le relance
			set("parameters/corps/transition_request", "Fall")
			advance(0.0)
		state = new_state
		elapsed = maxf(since, 0.0)
		set("parameters/corps/transition_request", String(state))
	elif since >= 0.0:
		elapsed = since
	pace = new_pace
	if GAITS.has(state):
		set("parameters/%s/blend_position" % state, pace)
		set("parameters/allure/scale", cadence(state, pace))
	else:
		set("parameters/allure/scale", pace)


## Bras qui portent pendant que les jambes font autre chose.
func show_hold(carrying: bool, heavy: bool, charging: bool, delta: float) -> void:
	var wanted: StringName = &""
	if charging:
		wanted = &"ThrowReady"
	elif carrying and not HANDS_BUSY.has(state) and not ON_GROUND.has(state):
		wanted = &"HeavyIdle" if heavy else &"CarryIdle"
	if wanted != &"" and wanted != _held:
		_held = wanted
		set("parameters/prise/transition_request", String(wanted))
	_hold = move_toward(_hold, 1.0 if wanted != &"" else 0.0, delta * 9.0)
	set("parameters/bras/blend_amount", _hold)


## En marchant, seul le haut du corps fait le geste.
func act(title: StringName) -> void:
	_act.filter_enabled = not String(state).ends_with("Idle")
	set("parameters/choix/transition_request", String(title))
	set("parameters/geste/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func stop_act() -> void:
	set("parameters/geste/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


func is_on_ground() -> bool:
	return ON_GROUND.has(state)


## Milieu des deux mains, dans le monde.
func hands() -> Vector3:
	return _skeleton.global_transform * ((_skeleton.get_bone_global_pose(_left).origin + _skeleton.get_bone_global_pose(_right).origin) * 0.5)
