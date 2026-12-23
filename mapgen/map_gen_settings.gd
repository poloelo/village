class_name MapGenSettings
extends Resource
## Réglages de la carte générée. L'hôte les envoie avec la graine : chacun fabrique la même carte.
## Valeurs de départ : la carte compacte à strates. `web_page()` donne celle de `docs/mapgen/gen.js`.

## Nom de chaque réglage dans gen.js et gen_strates.js.
const JS_NAMES: Dictionary[StringName, String] = {
	&"width": "W", &"height": "H", &"forest": "forest", &"deep_forest": "deep", &"forest_start": "forestStart", &"forest_full": "forestFull",
	&"near_forest_max": "nearForestMax", &"glades": "glades", &"mountain": "mountain", &"relief": "relief", &"vertical": "height",
	&"cliffs": "cliffs", &"strata": "strata", &"strata_step": "strataStep", &"ridges": "ridges", &"uphill": "uphill",
	&"scale": "scale", &"center": "center", &"terrace": "village", &"spread": "spread", &"work_min": "workMin", &"work_max": "workMax",
	&"fields_min": "fieldsMin", &"fields_max": "fieldsMax", &"walnut_min": "walnutMin", &"walnut_max": "walnutMax",
	&"far_min": "farMin", &"far_max": "farMax", &"house_spacing": "houseSpacing", &"homes_center": "homesCenter",
	&"homes_hamlet": "homesHamlet", &"homes_isolated": "homesIsolated", &"lanterns": "lanterns", &"lantern_gap": "lanternGap",
	&"natural_posts": "naturalPosts", &"far_posts": "farPosts", &"post_eye": "postEye", &"far_post_eye": "farPostEye",
	&"post_near_min": "postNearMin", &"post_far_min": "postFarMin", &"post_far2_min": "postFar2Min",
	&"road_speed": "roadSpeed", &"round_min": "roundMin", &"round_max": "roundMax", &"leg_min": "legMin", &"loops": "loops", &"cliff_width": "cliffWidth"}
const WEIGHTS: Dictionary[String, float] = {"foret": 1.0, "degrade": 1.2, "clairieres": 0.8, "relief": 1.0, "angles": 1.0, "rondes": 1.5,
	"isolement": 1.2, "sombre": 0.8, "traversee": 1.3, "carrefours": 1.0, "guet": 1.0, "lanternes": 0.6, "prison": 0.4, "maisons": 1.0}

@export var map_seed: int = 26
@export_group("Taille")
@export_range(40, 240) var width: int = 92 ## cases de 5 m
@export_range(36, 200) var height: int = 74
@export_range(0.3, 1.2, 0.01) var scale: float = 0.6 ## rapproche tous les lieux
@export_range(0.5, 1.5, 0.01) var center: float = 1.0 ## étendue du centre du village
@export_range(-1.0, 1.5, 0.1) var uphill: float = 0.7 ## place du village : vers la vallée ou vers la montagne
@export_group("Forêt")
@export_range(0.5, 0.98, 0.01) var forest: float = 0.92 ## part visée sur la terre ferme
@export_range(0.0, 0.9, 0.01) var deep_forest: float = 0.45
@export_range(0.0, 20.0, 0.5) var forest_start: float = 4.0 ## cases (x échelle) avant les premiers arbres
@export_range(5.0, 50.0, 0.5) var forest_full: float = 18.0 ## cases (x échelle) où elle se referme
@export_range(0.2, 1.0, 0.01) var near_forest_max: float = 0.8 ## part acceptée près du village, pour la note
@export_range(0.0, 4.0, 0.1) var glades: float = 1.6 ## clairière autour de chaque bâtiment, en cases
@export_group("Relief")
@export_range(0.0, 1.0, 0.05) var mountain: float = 0.3
@export_range(0.4, 2.0, 0.05) var relief: float = 1.0
@export_range(0.4, 2.0, 0.05) var vertical: float = 1.1 ## dénivelé total
@export_range(0.0, 2.0, 0.1) var cliffs: float = 0.3 ## petites falaises, plateaux et creux
@export_range(0.0, 1.0, 0.05) var strata: float = 1.0 ## 0 : pente continue ; 1 : plateaux étagés
@export_range(6.0, 30.0, 1.0) var strata_step: float = 20.0 ## m entre deux plateaux
@export_range(0.05, 0.6, 0.01) var cliff_width: float = 0.14 ## part de chaque strate prise par sa falaise : plus grand, plus doux
@export_range(0, 6) var ridges: int = 3 ## murs de roche qui traversent la vallée
@export_group("Lieux")
@export_range(16.0, 60.0, 1.0) var work_min: float = 32.0 ## cases (x échelle)
@export_range(30.0, 90.0, 1.0) var work_max: float = 58.0
@export_range(15.0, 60.0, 1.0) var fields_min: float = 28.0
@export_range(20.0, 80.0, 1.0) var fields_max: float = 40.0
@export_range(15.0, 60.0, 1.0) var walnut_min: float = 32.0
@export_range(20.0, 80.0, 1.0) var walnut_max: float = 44.0
@export_range(20.0, 80.0, 1.0) var far_min: float = 46.0 ## prairie reculée
@export_range(30.0, 100.0, 1.0) var far_max: float = 62.0
@export_range(0, 2) var loops: int = 0 ## croisements : sentiers d'un lieu de travail à l'autre
@export_range(0.0, 2.0, 0.1) var spread: float = 0.4 ## écarte les lieux de travail entre eux
@export_group("Village")
@export_range(0.4, 2.0, 0.05) var terrace: float = 0.8 ## zone plate autour de la place
@export_range(0.5, 2.0, 0.05) var house_spacing: float = 1.0
@export_range(0, 6) var homes_center: int = 2
@export_range(1, 6) var homes_hamlet: int = 3
@export_range(0, 6) var homes_isolated: int = 3
@export_range(0, 40) var lanterns: int = 12
@export_range(2.0, 12.0, 0.5) var lantern_gap: float = 6.0 ## cases entre deux lanternes
@export_group("Guet")
@export_range(0, 2) var natural_posts: int = 1 ## 0 : n'importe où ; 1 : au pied d'un à-pic ; 2 : en haut, au bord d'une falaise
@export_range(0, 2) var far_posts: int = 2
@export_range(1.7, 30.0, 0.1) var post_eye: float = 3.0 ## m au-dessus du sol
@export_range(1.7, 40.0, 0.1) var far_post_eye: float = 3.0
@export var post_near_min: float = 0.06 ## part des lieux vus, pour la note
@export var post_far_min: float = 0.06
@export var post_far2_min: float = 0.05
@export_group("Temps")
@export_range(1.0, 8.0, 0.1) var road_speed: float = 4.0 ## m/s sur route
@export var day_length: float = 360.0 ## s, durée d'une manche ; celle de l'hôte compte
@export var round_min: float = 90.0 ## s, ronde visée
@export var round_max: float = 180.0
@export var leg_min: float = 30.0 ## s, premier trajet visé
@export_group("Note")
@export var weights: Dictionary[String, float] = WEIGHTS.duplicate()


## Les réglages de gen.js : mêmes graines, mêmes cartes que la page web.
static func web_page() -> MapGenSettings:
	var made := MapGenSettings.new()
	made.from_js({"W": 160, "H": 136, "forest": 0.88, "deep": 0.45, "relief": 1.0, "village": 1.0, "mountain": 0.5, "cliffs": 1.0,
		"houseSpacing": 1.0, "scale": 1.0, "center": 1.0, "height": 1.0, "strata": 0.0, "strataStep": 9.0, "ridges": 0, "naturalPosts": 0,
		"postNearMin": 0.12, "postFarMin": 0.2, "postFar2Min": 0.15, "spread": 0.0, "uphill": -1.0, "glades": 0.0, "nearForestMax": 0.5,
		"forestStart": 8.0, "forestFull": 24.0, "workMin": 32.0, "workMax": 58.0, "fieldsMin": 30.0, "fieldsMax": 40.0, "walnutMin": 32.0,
		"walnutMax": 44.0, "farMin": 56.0, "farMax": 70.0, "homesCenter": 3, "homesHamlet": 3, "homesIsolated": 2, "lanterns": 12,
		"lanternGap": 6.0, "farPosts": 2, "postEye": 6.0, "farPostEye": 22.0, "roadSpeed": 5.0, "roundMin": 150.0, "roundMax": 240.0, "legMin": 50.0, "loops": 0, "cliffWidth": 0.14})
	made.map_seed = 385
	return made


func copy() -> MapGenSettings:
	return duplicate(true)


func take(other: MapGenSettings) -> void:
	for property: StringName in JS_NAMES:
		set(property, other.get(property))
	map_seed = other.map_seed
	day_length = other.day_length
	weights = other.weights.duplicate()


## Tout ce qui décide de la carte, pour l'envoyer aux invités.
func pack() -> Array:
	var values: Array = [map_seed]
	for property: StringName in JS_NAMES:
		values.append(get(property))
	return values


## Une carte démesurée figerait l'invité : la taille reste dans les bornes des curseurs.
static func unpack(values: Array) -> MapGenSettings:
	var made := MapGenSettings.new()
	if values.size() == JS_NAMES.size() + 1:
		made.map_seed = int(values[0])
		for k: int in JS_NAMES.size():
			var property: StringName = JS_NAMES.keys()[k]
			made.set(property, type_convert(values[k + 1], typeof(made.get(property))))
	made.width = clampi(made.width, 40, 240)
	made.height = clampi(made.height, 36, 200)
	return made


func from_js(values: Dictionary) -> void:
	for property: StringName in JS_NAMES:
		if values.has(JS_NAMES[property]):
			set(property, type_convert(values[JS_NAMES[property]], typeof(get(property))))


func to_js() -> Dictionary:
	var values := {}
	for property: StringName in JS_NAMES:
		var value: Variant = get(property)
		values[JS_NAMES[property]] = int(value) if value is bool else value
	return values
