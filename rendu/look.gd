class_name Look
extends Resource
## Un look complet : une ambiance par moment de la journée, et la façon de peindre, qui ne change pas avec l'heure.

enum Phase { DAWN, DAY, DUSK, NIGHT }

const PHASES: Array[String] = ["Aube", "Jour", "Crépuscule", "Nuit"]
## Quelle ambiance à quelle heure ; entre deux, elles se fondent.
const HOURS: Array[Array] = [[0.0, Phase.NIGHT], [4.8, Phase.NIGHT], [6.4, Phase.DAWN], [8.5, Phase.DAY], [16.5, Phase.DAY], [19.3, Phase.DUSK], [21.0, Phase.NIGHT], [24.0, Phase.NIGHT]]
const SLIDERS: Array[Array] = [
	[&"light_steps", "Marches de lumière (0 : lisse)", 0.0, 5.0, 1.0],
	[&"step_blur", "Marches, fondu", 0.0, 1.0, 0.05],
	[&"texture_pixels", "Pixels de texture par mètre (0 : lisses)", 0.0, 128.0, 4.0],
	[&"lines", "Lignes d'image (0 : toutes)", 0.0, 720.0, 10.0],
	[&"color_levels", "Niveaux par couleur (0 : tous)", 0.0, 64.0, 1.0],
	[&"dither", "Tramage", 0.0, 1.0, 0.05],
	[&"ground_vivid", "Sols, vivacité", 0.0, 2.0, 0.05],
	[&"leaf_vivid", "Feuillages, vivacité", 0.0, 2.0, 0.05],
]
const COLORS: Array[Array] = [[&"ground_tint", "Sols, teinte"], [&"leaf_tint", "Feuillages, teinte"]]

@export var title: String = "Look"
@export var dawn: Mood
@export var day: Mood
@export var dusk: Mood
@export var night: Mood
@export_group("Peinture")
@export var light_steps: float = 0.0 ## 0 : éclairage normal ; 2 ou 3 : paliers doux
@export var step_blur: float = 0.5
@export var texture_pixels: float = 0.0 ## la même taille de pixel sur tout le décor ; 0 : textures lisses
@export var lines: float = 0.0 ## hauteur de l'image avant agrandissement sans lissage
@export var color_levels: float = 0.0
@export var dither: float = 0.0
@export var ground_tint := Color.WHITE
@export var ground_vivid: float = 1.0
@export var leaf_tint := Color.WHITE
@export var leaf_vivid: float = 1.0
@export_group("Moteur")
@export_enum("Linéaire", "Reinhard", "Filmique", "ACES", "AgX") var tonemap: int = 2
@export var volumetric: bool = true ## brouillard en volume, avec les rayons du soleil
@export var contact_shadows: bool = true ## SSAO
@export var smooth_edges: bool = true ## anticrénelage


func mood(phase: Phase) -> Mood:
	return [dawn, day, dusk, night][phase]


func mood_at(hour: float) -> Mood:
	for k: int in HOURS.size() - 1:
		var from: float = HOURS[k][0]
		var to: float = HOURS[k + 1][0]
		if hour <= to:
			if HOURS[k][1] == HOURS[k + 1][1]:
				return mood(HOURS[k][1])
			return mood(HOURS[k][1]).mix(mood(HOURS[k + 1][1]), smoothstep(0.0, 1.0, (hour - from) / (to - from)))
	return night


## Le moment le plus proche de cette heure.
static func phase_at(hour: float) -> Phase:
	var best := HOURS[0]
	for row: Array in HOURS:
		if absf(hour - row[0]) < absf(hour - best[0]):
			best = row
	return best[1]
