class_name PlayerAnim
extends AnimationTree
## Toutes les animations du personnage. On lui donne un état et une allure ; il fond les gestes
## entre eux. Trois étages : le corps entier, les bras qui portent, puis un geste bref par-dessus.
## Mesure des pas : GaitCycles. Pieds posés et ressorts : BodyMotion. Clips : assets/perso/ANIMATIONS.md

## États du corps, envoyés sur le réseau par leur numéro.
const STATES: Array[StringName] = [&"Idle", &"CarryIdle", &"HeavyIdle", &"WolfIdle",
	&"Move", &"CarryMove", &"HeavyMove", &"WolfMove",
	&"Jump", &"Fall", &"Land", &"Roll", &"RunStop", &"Slide", &"WallJump", &"Climb", &"Hang", &"ClimbUp", &"Vault",
	&"KnockBack", &"Down", &"GetUp", &"Capture",
	&"CowMilking", &"CrouchIdleMixamo", &"Digging", &"Dropping", &"IdleMixamo", &"JogForward", &"PickFruit", &"PlantTree",
	&"PullRope", &"RunForward", &"SitDown", &"SitIdle", &"ThrowObject", &"Watering", &"WheelbarrowWalk", &"SitTalking", &"CrouchedWalk",
	&"CrouchIdle", &"CrouchMove", &"i_need_to_pee_animation", &"LookIdle"]
## Gestes venus de Mixamo, joués sur place : [état, nom affiché]. Convertis par tools/import_mixamo.gd
const WORKS: Array[Array] = [[&"Digging", "Creuser"], [&"PlantTree", "Planter un arbre"], [&"Watering", "Arroser"],
	[&"PickFruit", "Cueillir un fruit"], [&"CowMilking", "Traire"], [&"PullRope", "Tirer une corde"],
	[&"WheelbarrowWalk", "Pousser une brouette"], [&"Dropping", "Poser un objet"], [&"ThrowObject", "Lancer un objet"],
	[&"SitDown", "S'asseoir"], [&"SitIdle", "Assis"], [&"SitTalking", "Assis, discuter"], [&"CrouchIdleMixamo", "Accroupi"],
	[&"CrouchedWalk", "Marche accroupie"], [&"IdleMixamo", "Attente"],
	[&"JogForward", "Trot"], [&"RunForward", "Course"], [&"i_need_to_pee_animation", "Envie pressante"]]
## États dont le clip porte un autre nom.
const RENAMED: Dictionary[StringName, StringName] = {&"Climb": WallGrips.CLIP}
const WORK_LIBRARY: StringName = &"mixamo"
## Geste qui suit tout seul un geste terminé.
const NEXT_WORK: Dictionary[StringName, StringName] = {&"SitDown": &"SitIdle"}
## Cycles de marche et de course : [clip, vitesse du jeu en m/s à laquelle on le voit seul].
## La vitesse du sol de chaque clip est mesurée par GaitCycles, elle ne se règle pas ici.
const GAITS: Dictionary[StringName, Array] = {
	&"Move": [[&"Walk", 1.5], [&"JogForward", 2.7], [&"JogForward", 4.2], [&"RunForward", 5.2]], # trot seul de 2,7 à 4,2, puis sprint
	&"CrouchMove": [[&"CrouchedWalk", 1.0]],
	&"CarryMove": [[&"CarryWalk", 1.4], [&"CarryRun", 4.0]],
	&"HeavyMove": [[&"HeavyWalk", 1.6]],
	&"WolfMove": [[&"WolfWalk", 1.6], [&"WolfRun", 4.6]],
}
## Pas de côté et en arrière, quand le corps ne regarde pas où il va.
## [clip, direction en degrés vers la gauche]. Deux familles qui ne se mélangent qu'un instant : bassin tourné
## vers le déplacement, ou à l'opposé en reculant ; entre les deux, les jambes s'annuleraient.
const FACING: Array[Array] = [[&"DroiteArriere", -110.0], [&"MocapWalkRight", -90.0], [&"AvantDroite", -45.0], [&"avant", 0.0],
	[&"AvantGauche", 45.0], [&"MocapWalkLeft", 90.0], [&"GaucheArriere", 110.0]]
const BACKING: Array[Array] = [[&"ReculDroiteToute", -105.0], [&"ReculDroite", -135.0], [&"MocapWalkBack", -180.0],
	[&"ReculGauche", -225.0], [&"ReculGaucheToute", -255.0]]
const ON_GROUND: Array[StringName] = [&"KnockBack", &"Down", &"GetUp"]
## Les mains sont prises : l'objet léger passe dans le dos.
const HANDS_BUSY: Array[StringName] = [&"Roll", &"Slide", &"WallJump", &"Climb", &"Hang", &"ClimbUp", &"Vault"]
## Les mains ne tiennent et ne touchent rien : leurs ressorts peuvent jouer.
const LOOSE: Array[StringName] = [&"Idle", &"LookIdle", &"WolfIdle", &"Jump", &"Fall", &"Land", &"RunStop"]
const HOLDS: Array[StringName] = [&"CarryIdle", &"HeavyIdle", &"ThrowLight", &"ThrowHeavy"]
## Lancers, haut du corps seulement : la jauge fait avancer l'élan, relâcher joue la suite.
## [fin de l'élan, moment où l'objet quitte la main, début du retour des bras], en s dans le clip.
## Le retour commence avant la fin du clip, où le bras reste immobile contre la hanche.
const THROWS: Dictionary[StringName, Array] = {&"ThrowLight": [0.64, 0.87, 1.0], &"ThrowHeavy": [0.78, 1.04, 1.12]}
const PALM: float = 0.15 ## m, du poignet au centre d'un petit objet
const LET_GO := Vector2(0.22, 0.14) ## s entre relâcher et le départ de l'objet, sans élan puis à pleine charge
const FOLLOW_PACE: float = 1.3 ## cadence du geste une fois l'objet parti
const HOLD_FADE: float = 0.11 ## s, les bras prennent ou quittent un objet
const THROW_FADE: float = 0.32 ## s, les bras reviennent après un lancer
## Gestes brefs : [clip, début]. Le jeu agit dès l'appui, le geste commence donc juste avant son moment utile.
const ACTIONS: Array[Array] = [[&"PickUp", 0.05], [&"WolfAttack", 0.1], [&"Hit", 0.0]]
## Prendre un objet : cadence du geste, léger puis lourd, et moment du clip où les mains sont en bas.
const GRAB_PACE: Array[float] = [0.75, 0.5]
const LIFT_PACE: Array[float] = [0.5, 0.3] ## cadence en se relevant
const GRAB_AT: float = 0.13
const BACK: Array[String] = ["Spine", "Chest"]
const ARMS: Array[String] = ["LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand", "Neck", "Head",
	"RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand"]
const STILL: Array[StringName] = [&"Idle", &"LookIdle", &"CarryIdle", &"HeavyIdle", &"WolfIdle", &"CrouchIdle"]
## LookIdle a ses propres regards : la tête ne suit la caméra que si elle est de côté. Degrés : début, plein effet.
const GLANCE_FROM := Vector2(10.0, 35.0)
## Pas debout sur le sol : les pieds ne cherchent pas la pente.
const AIRBORNE: Array[StringName] = [&"Jump", &"Fall", &"WallJump", &"Climb", &"Hang", &"ClimbUp", &"Vault", &"Roll", &"Slide",
	&"KnockBack", &"Down", &"GetUp", &"SitDown", &"SitIdle", &"SitTalking"]
const REST: Array[StringName] = [&"Idle", &"LookIdle"]
const PACE_LAG: float = 0.07 ## s, retard du mélange des allures sur la vitesse
const FADE: float = 0.13 ## s
const STOP_FADE: float = 0.26 ## entrer et sortir du freinage, où le corps s'accroupit beaucoup
const QUICK_FADE: float = 0.06
const REST_FADE: float = 0.35 ## entre les deux attentes : rien ne presse
const QUICK: Array[StringName] = [&"Jump", &"Roll", &"WallJump", &"ClimbUp", &"Vault", &"KnockBack", &"Slide"]

var state: StringName = &"Idle"
var elapsed: float = 0.0 ## s depuis le début de l'état
var pace: float = 1.0 ## m/s pour les cycles de marche, cadence pour le reste
var watching: bool = false ## il fixe ce que vise la caméra, les mains vides
var heading: float = 0.0 ## angle entre le regard et le déplacement, en radians, positif à gauche
var motion: BodyMotion
var cycles: GaitCycles

var _player: AnimationPlayer
var _skeleton: Skeleton3D
var _left: int
var _right: int
var _body := AnimationNodeTransition.new()
var _arms := AnimationNodeBlend2.new()
var _spine := AnimationNodeBlend2.new()
var _act := AnimationNodeOneShot.new()
var _hold: float = 0.0
var _aim: float = 0.0 ## 1 en armant un lancer
var _glance: float = 0.0
var _fading: float = 0.0 ## s restantes du fondu en cours
var _shown: float = 0.0 ## m/s, allure affichée : suit la vraie vitesse en douceur
var _backing: bool = false
var _back: float = 0.0 ## 0 : bassin vers le déplacement, 1 : à reculons
var _held: StringName = &""
var _throw: StringName = &"" ## lancer en cours, de la charge à la fin du geste
var _throw_at: float = 0.0 ## s, où en est le clip
var _throw_pace: float = 0.0 ## 0 tant qu'on charge
var _thrown: bool = false ## les bras reviennent d'un lancer


## À placer dans le modèle, à côté de son AnimationPlayer.
static func make(model: Node3D) -> PlayerAnim:
	var made := PlayerAnim.new()
	made.name = "Animations"
	made._player = model.find_children("*", "AnimationPlayer")[0]
	made._skeleton = model.find_children("*", "Skeleton3D")[0]
	made._left = made._skeleton.find_bone("LeftHand")
	made._right = made._skeleton.find_bone("RightHand")
	made._player.add_animation_library(WORK_LIBRARY, load(model.scene_file_path.get_basename().replace("perso/perso", "perso/mixamo") + ".res"))
	_take_handmade(made._player, model.scene_file_path.get_basename().replace("perso/perso", "perso/cascadeur") + ".res")
	PoseFixes.apply(model) # avant la mesure des pas
	WallGrips.prepare(made._player.get_animation(WallGrips.CLIP), String(model.get_path_to(made._skeleton)), made._skeleton)
	made.cycles = GaitCycles.of(model)
	if not made._player.has_animation_library(GaitCycles.LIBRARY):
		made._player.add_animation_library(GaitCycles.LIBRARY, made.cycles.library)
	made.motion = BodyMotion.make(model, made.cycles)
	made.tree_root = made._build()
	model.add_child(made)
	made.anim_player = made.get_path_to(made._player)
	made.active = true
	return made


## Ajoute les clips faits dans Cascadeur, à la place de ceux du .glb s'ils portent le même nom (tools/import_cascadeur.gd).
static func _take_handmade(player: AnimationPlayer, path: String) -> void:
	var library := player.get_animation_library(&"")
	var handmade: AnimationLibrary = load(path) if ResourceLoader.exists(path) else AnimationLibrary.new()
	for clip: StringName in handmade.get_animation_list():
		if library.has_animation(clip) and library.get_animation(clip) != handmade.get_animation(clip):
			library.remove_animation(clip)
		if not library.has_animation(clip):
			library.add_animation(clip, handmade.get_animation(clip))
	if not library.has_animation(&"LookIdle"): # ce corps n'a pas la sienne
		library.add_animation(&"LookIdle", library.get_animation(&"Idle"))


func _build() -> AnimationNodeBlendTree:
	var tree := AnimationNodeBlendTree.new()
	_body.input_count = STATES.size()
	var ease := Curve.new() # part et arrive en douceur : un fondu droit donne un à-coup à chaque bout
	ease.add_point(Vector2.ZERO, 0.0, 0.0)
	ease.add_point(Vector2.ONE, 0.0, 0.0)
	_body.xfade_curve = ease
	tree.add_node(&"corps", _body)
	for k: int in STATES.size():
		var title := STATES[k]
		_body.set_input_name(k, title)
		var clip: StringName = "%s/%s" % [WORK_LIBRARY, title] if is_work(title) else String(RENAMED.get(title, title))
		tree.add_node(title, _gait(title) if GAITS.has(title) else _clip(clip))
		tree.connect_node(&"corps", k, title)
		if GAITS.has(title):
			_body.set_input_reset(k, false) # on ne change pas de pied en prenant un objet
	tree.add_node(&"allure", AnimationNodeTimeScale.new())
	tree.connect_node(&"allure", 0, &"corps")
	# Le dos et les bras prennent la même pose, mais le dos peut n'en prendre qu'une part.
	_add_holds(tree, &"prise_dos", "dos_tenir")
	tree.add_node(&"dos", _spine)
	tree.connect_node(&"dos", 0, &"allure")
	tree.connect_node(&"dos", 1, &"prise_dos")
	_add_holds(tree, &"prise", "tenir")
	tree.add_node(&"bras", _arms)
	tree.connect_node(&"bras", 0, &"dos")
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
	tree.add_node(&"cadence", AnimationNodeTimeScale.new())
	tree.connect_node(&"cadence", 0, &"choix")
	tree.connect_node(&"geste", 1, &"cadence")
	tree.connect_node(&"output", 0, &"geste")
	_filter(_spine, BACK)
	_filter(_arms, ARMS)
	_filter(_act, BACK + ARMS)
	return tree


func _filter(layer: AnimationNode, bones: Array[String]) -> void:
	layer.filter_enabled = true
	for bone: String in bones:
		layer.set_filter_path(NodePath("Squelette/Skeleton3D:" + bone), true)


func _add_holds(tree: AnimationNodeBlendTree, title: StringName, clips: String) -> void:
	var holds := AnimationNodeTransition.new()
	holds.input_count = HOLDS.size()
	holds.xfade_time = 0.12
	tree.add_node(title, holds)
	for k: int in HOLDS.size():
		holds.set_input_name(k, HOLDS[k])
		var node := "%s%d" % [clips, k]
		if THROWS.has(HOLDS[k]):
			tree.add_node(node, _clip("%s/%s" % [WORK_LIBRARY, HOLDS[k]]))
			tree.add_node(node + "_moment", AnimationNodeTimeSeek.new())
			tree.connect_node(node + "_moment", 0, node)
			node += "_moment"
		else:
			tree.add_node(node, _clip(HOLDS[k]))
		tree.connect_node(title, k, node)


func _clip(title: StringName, from: float = 0.0) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = title
	if from > 0.0:
		node.use_custom_timeline = true
		node.start_offset = from
		node.timeline_length = _player.get_animation(title).length - from
	return node


## Clips de cette allure présents dans ce modèle ; le loup n'a ni sprint ni pas de côté.
func _known(list: Array) -> Array:
	return list.filter(func(cycle: Array) -> bool: return cycles.stride.has(cycle[0]))


func _has_around() -> bool:
	return cycles.stride.has(BACKING[0][0]) and cycles.stride.has(FACING[0][0])


## Tous les cycles durent 1 s et partent du pied gauche : ils se mélangent toujours sur le même pied.
func _gait(gait: StringName) -> AnimationRootNode:
	var ahead := AnimationNodeBlendSpace1D.new()
	ahead.min_space = 0.0
	ahead.max_space = 10.0
	ahead.sync = true
	for cycle: Array in _known(GAITS[gait]):
		ahead.add_blend_point(_cycle(cycle[0]), cycle[1], -1, "%s%d" % [cycle[0], ahead.get_blend_point_count()])
	if not _has_around():
		return ahead
	var both := AnimationNodeBlendTree.new()
	var mix := AnimationNodeBlend2.new()
	mix.sync = true
	both.add_node(&"melange", mix)
	both.add_node(&"face", _family(FACING, ahead))
	both.add_node(&"recul", _family(BACKING, null))
	both.connect_node(&"melange", 0, &"face")
	both.connect_node(&"melange", 1, &"recul")
	both.connect_node(&"output", 0, &"melange")
	return both


func _family(list: Array[Array], ahead: AnimationRootNode) -> AnimationNodeBlendSpace1D:
	var space := AnimationNodeBlendSpace1D.new()
	space.min_space = -260.0
	space.max_space = 260.0
	space.sync = true
	for point: Array in list:
		space.add_blend_point(ahead if point[0] == &"avant" else _cycle(point[0]), point[1], -1, point[0])
	return space


func _cycle(title: StringName) -> AnimationNodeAnimation:
	return _clip("%s/%s" % [GaitCycles.LIBRARY, title])


## Mètres parcourus par cycle vers l'avant à cette vitesse.
func _stride_ahead(gait: StringName, speed: float) -> float:
	var list := _known(GAITS[gait])
	var stride: float = cycles.stride[list[0][0]]
	for k: int in range(1, list.size()):
		stride = lerpf(stride, cycles.stride[list[k][0]], clampf(inverse_lerp(list[k - 1][1], list[k][1], speed), 0.0, 1.0))
	return stride


## Cadence (cycles par seconde) et mélange pour que les pieds reculent juste à cette vitesse.
func _set_gait(speed: float, delta: float) -> void:
	_shown = lerpf(_shown, speed, 1.0 - exp(-delta / PACE_LAG))
	var ahead := _stride_ahead(state, _shown) # la cadence suit la vraie vitesse, avec la foulée affichée
	if not _has_around():
		set("parameters/%s/blend_position" % state, _shown)
		set("parameters/allure/scale", speed / ahead)
		return
	var turn := rad_to_deg(heading)
	if absf(turn) > 109.0:
		_backing = true
	elif absf(turn) < 106.0:
		_backing = false
	_back = move_toward(_back, 1.0 if _backing else 0.0, delta * 7.0)
	set("parameters/%s/face/avant/blend_position" % state, _shown)
	var face := _between(FACING, clampf(turn, -110.0, 110.0), ahead)
	var back := _between(BACKING, clampf(turn if turn < 0.0 else turn - 360.0, -255.0, -105.0), ahead)
	set("parameters/%s/face/blend_position" % state, face.x)
	set("parameters/%s/recul/blend_position" % state, back.x)
	set("parameters/%s/melange/blend_amount" % state, _back)
	set("parameters/allure/scale", speed * lerpf(face.y, back.y, _back))


## Entre deux directions voisines, la part de chaque clip compense sa foulée : ensemble, ils vont
## exactement dans la direction voulue. Renvoie [position du mélange, cycles par mètre].
func _between(list: Array[Array], turn: float, ahead: float) -> Vector2:
	for k: int in list.size() - 1:
		var from: float = list[k][1]
		var to: float = list[k + 1][1]
		if turn < minf(from, to) or turn > maxf(from, to):
			continue
		var width := deg_to_rad(absf(to - from))
		var inside := deg_to_rad(absf(turn - from))
		var a := sin(width - inside) / sin(width) / (ahead if list[k][0] == &"avant" else cycles.stride[list[k][0]])
		var b := sin(inside) / sin(width) / (ahead if list[k + 1][0] == &"avant" else cycles.stride[list[k + 1][0]])
		return Vector2(lerpf(from, to, b / (a + b)), a + b)
	return Vector2(0.0, 1.0 / ahead)


## `since` : temps déjà passé dans l'état chez celui qui l'envoie ; -1 s'il est décidé ici.
func show_state(new_state: StringName, new_pace: float, delta: float, since: float = -1.0) -> void:
	elapsed += delta
	_fading = maxf(_fading - delta, 0.0)
	var again := since >= 0.0 and since + 0.05 < elapsed - 0.15 and not GAITS.has(new_state)
	if new_state != state or again:
		_body.xfade_time = QUICK_FADE if QUICK.has(new_state) else STOP_FADE if new_state == &"RunStop" or state == &"RunStop" else FADE
		if REST.has(new_state) and REST.has(state):
			_body.xfade_time = REST_FADE
		if _fading > 0.0:
			motion.settle(_body.xfade_time)
		_fading = _body.xfade_time
		if new_state == state: # même geste, recommencé : on le relance
			set("parameters/corps/transition_request", "Fall")
			advance(0.0)
		if not GAITS.has(state):
			_shown = new_pace
		state = new_state
		elapsed = maxf(since, 0.0)
		set("parameters/corps/transition_request", String(state))
	elif since >= 0.0:
		elapsed = since
	pace = new_pace
	motion.still = STILL.has(state)
	motion.grounded = not AIRBORNE.has(state)
	motion.grip.climbing = state == &"Climb"
	if not GAITS.has(state):
		set("parameters/allure/scale", pace)


## À chaque image affichée, et non à chaque pas physique : sinon le mélange avance par paliers et le corps tremble.
func _process(delta: float) -> void:
	if GAITS.has(state):
		_set_gait(pace, delta)
		motion.cadence = get("parameters/allure/scale")


## Bras qui portent pendant que les jambes font autre chose.
func show_hold(carrying: bool, heavy: bool, charge: float, big: bool, delta: float) -> void:
	var wanted: StringName = &""
	_follow_throw(charge, big, delta)
	if _throw != &"":
		wanted = _throw
	elif carrying and not HANDS_BUSY.has(state) and not ON_GROUND.has(state):
		wanted = &"HeavyIdle" if heavy else &"CarryIdle"
	if wanted != &"" and wanted != _held:
		_held = wanted
		set("parameters/prise/transition_request", String(wanted))
		set("parameters/prise_dos/transition_request", String(wanted))
	motion.hands_free = wanted == &"" and (GAITS.has(state) or LOOSE.has(state))
	_thrown = _thrown and wanted == &"" and _hold > 0.0 and not HANDS_BUSY.has(state) and not ON_GROUND.has(state)
	_hold = move_toward(_hold, 1.0 if wanted != &"" else 0.0, delta / (THROW_FADE if _thrown else HOLD_FADE))
	var hold := smoothstep(0.0, 1.0, _hold)
	_aim = move_toward(_aim, 1.0 if charge >= 0.0 or is_letting_go() else 0.0, delta * 7.0)
	set("parameters/bras/blend_amount", hold)
	set("parameters/dos/blend_amount", hold)
	motion.untwist = hold
	# En marchant il regarde où il va ; à l'arrêt, vers la caméra, mais au-delà de 100° il ne se dévisse pas le cou.
	motion.aiming = _aim > 0.0 or watching
	var aside := rad_to_deg(_skeleton.global_basis.z.angle_to(motion.aim * Vector3(1, 0, 1)))
	var glance := 1.0 if (motion.leads() or aside < 100.0) and (GAITS.has(state) or STILL.has(state) or state == &"RunStop") else 0.0
	if state == &"LookIdle":
		glance *= smoothstep(GLANCE_FROM.x, GLANCE_FROM.y, aside)
	_glance = move_toward(_glance, glance, delta * 4.0)
	motion.gaze = maxf(_aim, _glance * motion.head_follow)
	motion.eyes.share = maxf(_aim, _glance)
	motion.eyes.calm = STILL.has(state) and not motion.aiming
	motion.eyes.asleep = state == &"Down"
	motion.torsion = _glance * (1.0 - maxf(_aim, hold)) # les bras pris ou qui visent gardent leur buste


func _follow_throw(charge: float, big: bool, delta: float) -> void:
	if charge >= 0.0:
		_throw = &"ThrowHeavy" if big else &"ThrowLight"
		_throw_pace = 0.0
		_throw_at = (THROWS[_throw][0] as float) * (1.0 - pow(1.0 - charge, 2.0)) # il s'arme vite, puis de plus en plus lentement
	elif _throw == &"":
		return
	elif _throw_pace <= 0.0 or HANDS_BUSY.has(state) or ON_GROUND.has(state): # charge abandonnée
		cancel_throw()
		return
	else:
		_throw_at += _throw_pace * delta
		if _throw_at >= THROWS[_throw][1]:
			_throw_pace = FOLLOW_PACE
		if _throw_at >= THROWS[_throw][2]:
			cancel_throw()
			_thrown = true
			return
	var k := HOLDS.find(_throw)
	for clips: String in ["dos_tenir", "tenir"]:
		set("parameters/%s%d_moment/seek_request" % [clips, k], _throw_at)


## Joue la fin du lancer depuis l'élan en cours ; rend le temps avant que l'objet quitte la main.
func release_throw(big: bool, power: float) -> float:
	_throw = &"ThrowHeavy" if big else &"ThrowLight"
	_throw_at = (THROWS[_throw][0] as float) * (1.0 - pow(1.0 - clampf(power, 0.0, 1.0), 2.0))
	var wait := lerpf(LET_GO.x, LET_GO.y, clampf(power, 0.0, 1.0))
	_throw_pace = (THROWS[_throw][1] - _throw_at) / wait
	return wait


func cancel_throw() -> void:
	_throw = &""
	_throw_pace = 0.0


## Le geste est lancé, l'objet est encore en main.
func is_letting_go() -> bool:
	return _throw != &"" and _throw_pace > 0.0 and _throw_at < THROWS[_throw][1]


## En marchant, seul le haut du corps fait le geste.
func act(title: StringName, speed: float = 1.0) -> void:
	set("parameters/cadence/scale", speed)
	_act.filter_enabled = not String(state).ends_with("Idle")
	set("parameters/choix/transition_request", String(title))
	set("parameters/geste/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


func pace_act(speed: float) -> void:
	set("parameters/cadence/scale", speed)


## Temps entre l'appui et les mains sur l'objet.
static func grab_time(heavy: bool) -> float:
	return (GRAB_AT - 0.05) / GRAB_PACE[int(heavy)] # PickUp commence à 0,05


func stop_act() -> void:
	cancel_throw()
	set("parameters/geste/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)


static func is_work(title: StringName) -> bool:
	return WORKS.any(func(work: Array) -> bool: return work[0] == title)


## Durée d'un geste, ou INF s'il tourne en boucle.
func work_length(title: StringName) -> float:
	var clip := _player.get_animation("%s/%s" % [WORK_LIBRARY, title])
	return INF if clip.loop_mode != Animation.LOOP_NONE else clip.length


func is_on_ground() -> bool:
	return ON_GROUND.has(state)


## Milieu des deux mains, dans le monde.
func hands() -> Vector3:
	return _skeleton.global_transform * ((_skeleton.get_bone_global_pose(_left).origin + _skeleton.get_bone_global_pose(_right).origin) * 0.5)


## Main droite, au creux des doigts : c'est elle qui lance les petits objets.
func throwing_hand() -> Vector3:
	var hand := _skeleton.global_transform * _skeleton.get_bone_global_pose(_right)
	return hand.origin + hand.basis.y.normalized() * PALM
