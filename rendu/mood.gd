class_name Mood
extends Resource
## L'ambiance à un moment de la journée : ciel, astres, brouillard, touche finale. Deux ambiances se mélangent (`mix`).

## [propriété, texte, min, max, pas] : le panneau F4 s'en sert, et le mélange aussi.
const SLIDERS: Array[Array] = [
	[&"cloud_cover", "Nuages", 0.0, 1.0, 0.01],
	[&"stars", "Étoiles", 0.0, 1.0, 0.01],
	[&"sun_energy", "Soleil, force", 0.0, 4.0, 0.05],
	[&"moon_energy", "Lune, force", 0.0, 3.0, 0.02],
	[&"ambient_energy", "Lumière du ciel", 0.0, 2.0, 0.01],
	[&"lamp_energy", "Lanternes et feu", 0.0, 4.0, 0.05],
	[&"window_glow", "Fenêtres allumées", 0.0, 3.0, 0.05],
	[&"halo", "Halos des lampes", 0.0, 2.0, 0.05],
	[&"fog_start", "Brume, début (m)", 0.0, 60.0, 1.0],
	[&"fog_range", "Brume, portée (m)", 5.0, 200.0, 1.0],
	[&"fog_most", "Brume, opacité au plus", 0.0, 1.0, 0.01],
	[&"fog_sun", "Brume, lueur de l'astre", 0.0, 2.0, 0.05],
	[&"hollow_density", "Creux, densité", 0.0, 0.2, 0.002],
	[&"hollow_top", "Creux, hauteur (m)", -20.0, 20.0, 0.5],
	[&"hollow_fade", "Creux, fondu (m)", 0.5, 12.0, 0.5],
	[&"volume_forest", "Volume, forêt", 0.0, 0.2, 0.002],
	[&"volume_water", "Volume, eau et marais", 0.0, 0.3, 0.002],
	[&"volume_else", "Volume, ailleurs", 0.0, 0.05, 0.001],
	[&"exposure", "Exposition", 0.2, 3.0, 0.02],
	[&"contrast", "Contraste", 0.6, 2.0, 0.02],
	[&"saturation", "Vivacité", 0.0, 2.0, 0.02],
	[&"glow", "Éblouissement", 0.0, 2.0, 0.02],
	[&"vignette", "Vignette", 0.0, 1.0, 0.02],
	[&"grain", "Grain", 0.0, 0.2, 0.005],
	[&"rim", "Liseré des personnages", 0.0, 2.0, 0.02],
]
const COLORS: Array[Array] = [
	[&"sky_top", "Ciel, haut"], [&"sky_middle", "Ciel, milieu"], [&"sky_horizon", "Ciel, horizon"],
	[&"cloud_light", "Nuages, clair"], [&"cloud_shade", "Nuages, ombre"],
	[&"sun_color", "Soleil"], [&"moon_color", "Lune"], [&"ambient_color", "Lumière du ciel"],
	[&"fog_near", "Brume, de près"], [&"fog_far", "Brume, au loin"], [&"hollow_color", "Brume des creux"],
	[&"tint_shades", "Teinte des ombres"], [&"tint_lights", "Teinte des clairs"], [&"rim_color", "Liseré"],
]

@export_group("Ciel")
@export var sky_top := Color(0.2, 0.4, 0.55)
@export var sky_middle := Color(0.45, 0.6, 0.62)
@export var sky_horizon := Color(0.7, 0.75, 0.68)
@export var cloud_light := Color(0.95, 0.92, 0.84)
@export var cloud_shade := Color(0.45, 0.55, 0.62)
@export var cloud_cover: float = 0.45
@export var stars: float = 0.0
@export_group("Lumière")
@export var sun_color := Color(1.0, 0.95, 0.85)
@export var sun_energy: float = 1.4
@export var moon_color := Color(0.55, 0.7, 1.0)
@export var moon_energy: float = 0.0
@export var ambient_color := Color(0.6, 0.7, 0.75)
@export var ambient_energy: float = 0.7
@export var lamp_energy: float = 0.5
@export var window_glow: float = 0.1
@export var halo: float = 0.1
@export_group("Brouillard")
@export var fog_near := Color(0.6, 0.72, 0.72)
@export var fog_far := Color(0.6, 0.72, 0.72)
@export var fog_start: float = 10.0
@export var fog_range: float = 70.0
@export var fog_most: float = 0.95
@export var fog_sun: float = 0.3
@export var hollow_color := Color(0.7, 0.8, 0.8)
@export var hollow_density: float = 0.01
@export var hollow_top: float = -13.0 ## hauteur dans le monde ; le lac est vers -17
@export var hollow_fade: float = 3.0
@export var volume_forest: float = 0.04
@export var volume_water: float = 0.04
@export var volume_else: float = 0.003
@export_group("Touche finale")
@export var exposure: float = 1.0
@export var contrast: float = 1.1
@export var saturation: float = 1.0
@export var tint_shades := Color(0.5, 0.5, 0.5) ## gris moyen : neutre
@export var tint_lights := Color(0.5, 0.5, 0.5)
@export var glow: float = 0.4
@export var vignette: float = 0.2
@export var grain: float = 0.0
@export var rim_color := Color(0.8, 0.9, 1.0)
@export var rim: float = 0.2


## La même nuit sans feu : la réserve n'a pas payé. 0 : rien ne change ; 1 : le village est presque éteint. Le jour n'est pas touché.
func darkened(amount: float) -> Mood:
	var made := mix(self, 0.0)
	var a := clampf(amount, 0.0, 1.0) * clampf(1.0 - sun_energy, 0.0, 1.0)
	for row: Array in [[&"ambient_energy", 0.5], [&"moon_energy", 0.45], [&"lamp_energy", 0.55], [&"window_glow", 0.9], [&"halo", 0.5], [&"stars", 0.5],
			[&"fog_start", 0.7], [&"fog_range", 0.45], [&"saturation", 0.12]]:
		made.set(row[0], get(row[0]) * (1.0 - row[1] * a))
	for title: StringName in [&"fog_near", &"fog_far", &"hollow_color", &"sky_middle", &"sky_horizon", &"cloud_light"]:
		made.set(title, (get(title) as Color).darkened(0.55 * a))
	made.vignette = minf(vignette + 0.2 * a, 1.0)
	return made


## L'ambiance à mi-chemin : 0 celle-ci, 1 l'autre.
func mix(other: Mood, amount: float) -> Mood:
	var made := Mood.new()
	for row: Array in SLIDERS:
		made.set(row[0], lerpf(get(row[0]), other.get(row[0]), amount))
	for row: Array in COLORS:
		made.set(row[0], (get(row[0]) as Color).lerp(other.get(row[0]), amount))
	return made
