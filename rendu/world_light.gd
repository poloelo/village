class_name WorldLight
extends Node3D
## Le rendu du monde : à partir d'un look et d'une heure, il règle le soleil, la lune, le ciel, le brouillard, les matières
## et la touche finale. `look` vide : la scène telle qu'elle était. Rien n'est écrit dans les assets.

signal look_changed
signal refreshed ## l'ambiance vient d'être réglée

const SHADERS: String = "res://rendu/shaders/"
const NOISE: String = "res://decor/flore/matieres/bruit.tres"
const SUN_UP: float = 5.0 ## heures
const SUN_DOWN: float = 21.0
const LOWEST: float = 20.0 ## degrés : plus bas, les ombres n'en finissent plus, et coûtent cher en forêt
const MOON_LOWEST: float = 44.0 ## degrés : la lune dessinée est basse, mais une lumière rasante ferait passer toute la forêt dans son ombre

@export var look: Look
@export_range(0.0, 24.0, 0.05) var hour: float = 13.0
@export var day_minutes: float = 0.0 ## durée d'un jour entier ; 0 : l'heure ne bouge pas
@export_range(0.0, 1.0, 0.01) var gloom: float = 0.0 ## la réserve n'a pas payé : la nuit est plus noire. Aucune règle ne s'en sert encore
@export var sun_turn: float = 200.0 ## degrés : où le soleil est à midi
@export var moon_turn: float = 232.0 ## degrés : où la lune est à minuit

var mood: Mood ## l'ambiance du moment, déjà mélangée

var _environment := Environment.new()
var _sky := ShaderMaterial.new()
var _moon := DirectionalLight3D.new()
var _veil := MeshInstance3D.new()
var _fog := FogVolume.new()
var _final := ColorRect.new()
var _halos := MultiMeshInstance3D.new()
var _halo_paint := ShaderMaterial.new()
var _water := ShaderMaterial.new()
var _rim := ShaderMaterial.new()
var _materials := WorldMaterials.new()
var _lamps: Array[Array] = [] ## [lumière, force d'origine, seuil : à quel point il doit faire soir pour qu'elle s'allume]
var _halo_of: Array[int] = [] ## la lampe de chaque halo ; au-delà de la dernière, les feux de la place
var _mist: StandardMaterial3D
var _mist_color: Color
var _first_environment: Environment
var _first_sun: Array = []
var _on: bool = false

@onready var _ambiance: WorldEnvironment = $"../Ambiance"
@onready var _sun: DirectionalLight3D = $"../Soleil"
@onready var _map: MapWorld = $"../Carte"
@onready var _players: Node = get_node_or_null("../Players")
@onready var _fires: SquareFires = get_node_or_null("../Feux")


func _ready() -> void:
	_first_environment = _ambiance.environment
	_first_sun = [_sun.transform, _sun.light_color, _sun.light_energy, _sun.directional_shadow_mode, _sun.directional_shadow_max_distance]
	_build_sky()
	_build_veil()
	_build_final()
	_moon.name = "Lune"
	_moon.shadow_enabled = true
	_moon.shadow_blur = 1.4
	add_child(_moon)
	_halo_paint.shader = load(SHADERS + "halo.gdshader")
	_halo_paint.render_priority = 2
	_halos.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_halos)
	_water.shader = load(SHADERS + "eau.gdshader")
	_water.set_shader_parameter(&"bruit", load(NOISE))
	_rim.shader = load(SHADERS + "lisere.gdshader")
	_fog.size = Vector3.ONE
	add_child(_fog)
	if _players != null:
		_players.child_entered_tree.connect(func(player: Node) -> void: outline.call_deferred(player))
	_map.finished.connect(_dress)
	if _map.is_ready:
		_dress()
	set_look(look)


func _process(delta: float) -> void:
	if day_minutes > 0.0:
		hour = fposmod(hour + delta * 24.0 / (day_minutes * 60.0), 24.0)
		refresh()


func _exit_tree() -> void:
	_materials.restore() # les matières sont partagées : la scène suivante les retrouve comme avant


func set_hour(value: float) -> void:
	hour = fposmod(value, 24.0)
	refresh()


## Change de look ; `null` remet la scène d'origine.
func set_look(value: Look) -> void:
	look = value
	_on = look != null
	if _on:
		_ambiance.environment = _environment
		_materials.dress(_map)
		if get_node_or_null("../Props") != null:
			_materials.dress($"../Props")
	else:
		_give_back()
	for part: Node3D in [_veil, _halos, _fog, _moon]:
		part.visible = _on
	_final.visible = _on
	if _map.is_ready:
		_paint_water()
	if _players != null:
		for player: Node in _players.get_children():
			outline(player)
	refresh()
	look_changed.emit()


## Remet tout à jour après un changement d'heure, de look ou de réglage.
func refresh() -> void:
	if not _on:
		return
	mood = look.mood_at(hour)
	if gloom > 0.0:
		mood = mood.darkened(gloom)
	_set_style()
	_set_lights()
	_set_sky()
	_set_fog()
	_set_final()
	refreshed.emit()


# --- Construction ------------------------------------------------------------

func _build_sky() -> void:
	_sky.shader = load(SHADERS + "ciel.gdshader")
	_sky.set_shader_parameter(&"bruit", load(NOISE))
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	_environment.ssao_radius = 1.2
	_environment.ssao_intensity = 2.0
	_environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	_environment.glow_hdr_threshold = 1.0
	_environment.glow_strength = 0.9
	_environment.volumetric_fog_length = 70.0
	_environment.volumetric_fog_density = 0.0 # tout vient de la boîte
	_environment.volumetric_fog_ambient_inject = 0.6
	_environment.volumetric_fog_sky_affect = 0.0


func _build_veil() -> void:
	var paint := ShaderMaterial.new()
	paint.shader = load(SHADERS + "voile.gdshader")
	paint.render_priority = Material.RENDER_PRIORITY_MIN # avant l'eau et les halos, qui calculent leur propre brume
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2, 2)
	sheet.material = paint
	_veil.name = "Voile"
	_veil.mesh = sheet
	_veil.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_veil)


func _build_final() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Image"
	layer.layer = -10 # sous l'interface
	var paint := ShaderMaterial.new()
	paint.shader = load(SHADERS + "image.gdshader")
	_final.material = paint
	_final.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_final.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_final)
	add_child(layer)


## La carte vient d'être posée : ses matières, ses lampes, son eau, et où la brume s'accumule.
func _dress() -> void:
	if _on:
		_materials.dress(_map)
	find_lamps()
	_paint_water()
	_build_fog_map()
	refresh()


## Les lampes de la scène, sauf les feux qui se règlent seuls. Un objet qu'on porte éclaire, mais n'a pas de halo fixe.
func find_lamps() -> void:
	_lamps.clear()
	_halo_of.clear()
	var spots: Array[Array] = []
	for node: Node in get_parent().find_children("*", "OmniLight3D", true, false):
		var lamp := node as OmniLight3D
		if _fires != null and _fires.is_ancestor_of(lamp):
			continue
		if not lamp.has_meta(&"base"):
			lamp.set_meta(&"base", lamp.light_energy)
		var held := lamp.get_parent() is Prop
		var at := lamp.global_position
		_lamps.append([lamp, lamp.get_meta(&"base"), 0.0 if held else lerpf(0.08, 0.62, fposmod(at.x * 0.37 + at.z * 0.61, 1.0))])
		if held:
			continue
		if lamp.get_parent().name.begins_with("Lampions"):
			for k: int in 5:
				spots.append([lamp.global_transform * Vector3((k - 2) * 1.3, 0.15 + 0.12 * absf(k - 2), 0), 0.6])
				_halo_of.append(_lamps.size() - 1)
		else:
			spots.append([at, 1.2])
			_halo_of.append(_lamps.size() - 1)
	if _fires != null:
		spots.append_array(_fires.spots())
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	var sheet := QuadMesh.new()
	sheet.material = _halo_paint
	many.mesh = sheet
	many.instance_count = spots.size()
	for k: int in spots.size():
		many.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * float(spots[k][1])), spots[k][0]))
		many.set_instance_color(k, Color(1.0, 0.52, 0.18))
	_halos.multimesh = many
	_halos.custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)
	_mist = null
	var mist := _map.get_node_or_null("Brume")
	if mist != null and mist.get_child_count() > 0:
		_mist = (mist.get_child(0) as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0) as StandardMaterial3D
		_mist_color = _mist.albedo_color


func _paint_water() -> void:
	var water := _map.get_node_or_null("Eau") as MeshInstance3D
	if water != null:
		water.material_override = _water if _on else null


## Une image vue de dessus : forêt profonde, hauteur du sol, eau et marais.
func _build_fog_map() -> void:
	var shape := _map.shape
	var map := _map.map
	var heights := PackedFloat32Array()
	var low := INF
	var high := -INF
	for i: int in map.n:
		@warning_ignore("integer_division")
		var y := shape.ground(shape.world_x(i % map.w), shape.world_z(i / map.w))
		if map.water[i] == MapBase.Water.LAKE:
			y = shape.lake_level
		heights.append(y)
		low = minf(low, y)
		high = maxf(high, y)
	var image := Image.create_empty(map.w, map.h, false, Image.FORMAT_RGB8)
	for i: int in map.n:
		@warning_ignore("integer_division")
		image.set_pixel(i % map.w, i / map.w, Color(1.0 if map.bio[i] == MapBase.Bio.DEEP else (0.35 if map.bio[i] == MapBase.Bio.FOREST else 0.0),
			(heights[i] - low) / (high - low), 1.0 if map.water[i] != 0 or map.bio[i] == MapBase.Bio.MARSH else 0.0))
	var step := MapBase.CELL_M
	var corner := Vector2(shape.world_x(0), shape.world_z(0)) - Vector2.ONE * step * 0.5
	var size := Vector2(map.w, map.h) * step
	var paint := ShaderMaterial.new()
	paint.shader = load(SHADERS + "brume_volume.gdshader")
	paint.set_shader_parameter(&"carte", ImageTexture.create_from_image(image))
	paint.set_shader_parameter(&"bruit", load(NOISE))
	paint.set_shader_parameter(&"cadre", Vector4(corner.x, corner.y, size.x, size.y))
	paint.set_shader_parameter(&"hauteurs", Vector2(low, high - low))
	_fog.material = paint
	_fog.size = Vector3(size.x, high - low + 30.0, size.y)
	_fog.position = Vector3(corner.x + size.x * 0.5, (low + high) * 0.5 + 12.0, corner.y + size.y * 0.5)


## Le liseré d'un personnage.
func outline(player: Node) -> void:
	if not is_instance_valid(player):
		return
	for node: Node in player.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).material_overlay = _rim if _on else null


func _give_back() -> void:
	_materials.restore()
	_ambiance.environment = _first_environment
	_sun.transform = _first_sun[0]
	_sun.light_color = _first_sun[1]
	_sun.light_energy = _first_sun[2]
	_sun.directional_shadow_mode = _first_sun[3]
	_sun.directional_shadow_max_distance = _first_sun[4]
	_sun.visible = true
	for row: Array in _lamps:
		if is_instance_valid(row[0]):
			(row[0] as OmniLight3D).light_energy = row[1]
	if _mist != null:
		_mist.albedo_color = _mist_color
	if _fires != null:
		_fires.heat = 0.0
	var view := get_viewport()
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = 1.0
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	view.msaa_3d = ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d")


# --- Réglages ----------------------------------------------------------------

static func _global(title: StringName, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(title, value)


static func _vector(color: Color, last: float) -> Vector4:
	var made := color.srgb_to_linear()
	return Vector4(made.r, made.g, made.b, last)


func _set_style() -> void:
	_global(&"rendu_paliers", look.light_steps)
	_global(&"rendu_fondu", look.step_blur)
	_global(&"rendu_pixels", look.texture_pixels)
	_global(&"rendu_sol", _vector(look.ground_tint, look.ground_vivid))
	_global(&"rendu_feuille", _vector(look.leaf_tint, look.leaf_vivid))
	_global(&"rendu_lueur", mood.window_glow)
	var view := get_viewport()
	var high := view.get_visible_rect().size.y * view.get_screen_transform().get_scale().y
	var block := maxf(1.0, roundf(high / look.lines)) if look.lines > 0.0 else 1.0 # un compte rond : tous les pixels ont la même taille
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST if block > 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = 1.0 / block
	view.msaa_3d = Viewport.MSAA_2X if look.smooth_edges else Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if look.smooth_edges else Viewport.SCREEN_SPACE_AA_DISABLED # les feuilles sont découpées net
	(_final.material as ShaderMaterial).set_shader_parameter(&"bloc", block)
	_environment.tonemap_mode = look.tonemap as Environment.ToneMapper
	_environment.ssao_enabled = look.contact_shadows
	_environment.volumetric_fog_enabled = look.volumetric
	_fog.visible = look.volumetric


## Vers l'astre : d'abord à l'est, haut au milieu de sa course, puis à l'ouest.
static func _path(part: float, middle: float, sweep: float, height: float) -> Vector3:
	var turn := deg_to_rad(middle + (clampf(part, 0.0, 1.0) - 0.5) * sweep)
	var up := deg_to_rad(maxf(sin(clampf(part, 0.0, 1.0) * PI) * height, 0.0))
	return Vector3(sin(turn) * cos(up), sin(up), cos(turn) * cos(up))


func _set_lights() -> void:
	var to_sun := _path((hour - SUN_UP) / (SUN_DOWN - SUN_UP), sun_turn, 190.0, 56.0)
	var to_moon := _path(fposmod(hour - 18.5, 24.0) / 11.5, moon_turn, 70.0, 27.0)
	for row: Array in [[_sun, to_sun, mood.sun_color, mood.sun_energy, LOWEST, 55.0], [_moon, to_moon, mood.moon_color, mood.moon_energy, MOON_LOWEST, 45.0]]:
		var light: DirectionalLight3D = row[0]
		var way: Vector3 = row[1]
		way.y = maxf(way.y, Vector2(way.x, way.z).length() * tan(deg_to_rad(row[4])))
		light.basis = Basis.looking_at(-way.normalized())
		light.light_color = row[2]
		light.light_energy = row[3]
		light.visible = row[3] > 0.01
		light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		light.directional_shadow_max_distance = row[5]
		light.light_volumetric_fog_energy = 2.2
	var by_day := mood.sun_energy > mood.moon_energy
	var way := to_sun if by_day else to_moon
	_global(&"rendu_soleil", Vector4(way.x, way.y, way.z, mood.fog_sun))
	_global(&"rendu_brume_soleil", _vector(mood.sun_color if by_day else mood.moon_color, 1.0))
	_sky.set_shader_parameter(&"vers_soleil", to_sun)
	_sky.set_shader_parameter(&"vers_lune", to_moon)
	_environment.ambient_light_color = mood.ambient_color
	_environment.ambient_light_energy = mood.ambient_energy
	for row: Array in _lamps:
		if is_instance_valid(row[0]):
			var lamp := row[0] as OmniLight3D
			lamp.light_energy = float(row[1]) * mood.lamp_energy * _lit(row[2])
			lamp.visible = lamp.light_energy > 0.02
	if _fires != null:
		_fires.power = mood.lamp_energy * 0.5
		_fires.heat = clampf(mood.halo, 0.0, 1.0)
	_set_halos()
	_halo_paint.set_shader_parameter(&"force", mood.halo)
	_halos.visible = mood.halo > 0.02
	_rim.set_shader_parameter(&"teinte", _vector(mood.rim_color, 1.0))
	_rim.set_shader_parameter(&"force", mood.rim)


## Les lampes s'allument une à une à la tombée du soir, et s'éteignent de même à l'aube.
func _lit(threshold: float) -> float:
	return 1.0 if threshold <= 0.0 else smoothstep(threshold, threshold + 0.06, mood.halo + gloom * 0.5)


func _set_halos() -> void:
	var many := _halos.multimesh
	if many == null:
		return
	for k: int in many.instance_count:
		var lit := _lit(_lamps[_halo_of[k]][2]) if k < _halo_of.size() else _fires.level(k - _halo_of.size())
		many.set_instance_color(k, Color(1.0, 0.52, 0.18) * lit)


func _set_sky() -> void:
	for row: Array in [[&"haut", mood.sky_top], [&"milieu", mood.sky_middle], [&"horizon", mood.sky_horizon], [&"nuage", mood.cloud_light],
			[&"nuage_ombre", mood.cloud_shade], [&"couvert", mood.cloud_cover], [&"etoiles", mood.stars], [&"soleil", mood.sun_color],
			[&"soleil_force", clampf(mood.sun_energy, 0.0, 1.2)], [&"lune", mood.moon_color.lerp(Color(1.0, 0.97, 0.88), 0.55)], [&"lune_force", clampf(mood.stars, 0.0, 1.0)],
			[&"marches", 26.0 if look.color_levels > 0.0 else 0.0]]:
		_sky.set_shader_parameter(row[0], row[1])
	_water.set_shader_parameter(&"ciel", mood.sky_horizon.lerp(mood.sky_middle, 0.6))
	var light := clampf(mood.ambient_energy + mood.sun_energy * 0.35, 0.12, 1.2)
	_water.set_shader_parameter(&"fond", Color(0.03, 0.17, 0.22) * light)
	_water.set_shader_parameter(&"bord", Color(0.12, 0.38, 0.38) * light)


func _set_fog() -> void:
	_global(&"rendu_brume_proche", _vector(mood.fog_near, 1.0))
	_global(&"rendu_brume_loin", _vector(mood.fog_far, 1.0))
	_global(&"rendu_brume_mesure", Vector4(mood.fog_start, mood.fog_range, mood.fog_most, 1.35))
	_global(&"rendu_creux", _vector(mood.hollow_color, mood.hollow_density))
	_global(&"rendu_creux_mesure", Vector4(mood.hollow_top, mood.hollow_fade, 0, 0))
	var paint := _fog.material as ShaderMaterial
	if paint != null:
		paint.set_shader_parameter(&"teinte", mood.hollow_color)
		paint.set_shader_parameter(&"foret", mood.volume_forest)
		paint.set_shader_parameter(&"eau", mood.volume_water)
		paint.set_shader_parameter(&"ailleurs", mood.volume_else)
	if _mist != null: # les nappes de sous-bois ne prennent pas la lumière : on les teinte
		_mist.albedo_color = Color(mood.hollow_color, _mist_color.a)


func _set_final() -> void:
	_environment.tonemap_exposure = mood.exposure
	_environment.glow_enabled = mood.glow > 0.01
	_environment.glow_intensity = mood.glow
	var paint := _final.material as ShaderMaterial
	for row: Array in [[&"teinte_ombres", Vector3(mood.tint_shades.r, mood.tint_shades.g, mood.tint_shades.b)], [&"teinte_clairs", Vector3(mood.tint_lights.r, mood.tint_lights.g, mood.tint_lights.b)],
			[&"contraste", mood.contrast], [&"vivacite", mood.saturation], [&"vignette", mood.vignette], [&"grain", mood.grain],
			[&"couleurs", look.color_levels], [&"trame", look.dither]]:
		paint.set_shader_parameter(row[0], row[1])
