class_name Settings
extends Resource
## Réglages communs à tous, dans `reglages.tres` : modifiables dans l'inspecteur ou au
## panneau F1 du test solo. En ligne, ce sont ceux de l'hôte qui comptent.

## [propriété, libellé, minimum, maximum, pas]
const SLIDERS: Array[Array] = [
	[&"walk_speed", "Marche (m/s)", 0.5, 4.0, 0.1],
	[&"run_speed", "Course (m/s)", 2.0, 9.0, 0.1],
	[&"sprint_speed", "Sprint (m/s)", 2.0, 10.0, 0.1],
	[&"sprint_time", "Sprint, durée (s)", 0.5, 20.0, 0.5],
	[&"sprint_rest", "Sprint, repos complet (s)", 1.0, 30.0, 0.5],
	[&"acceleration", "Accélération (m/s²)", 2.0, 40.0, 1.0],
	[&"start_boost", "Départ : nervosité (x)", 1.0, 4.0, 0.1],
	[&"steering", "Virage sans ralentir (°/s)", 0.0, 1080.0, 30.0],
	[&"jump_height", "Saut (m)", 0.4, 2.5, 0.05],
	[&"jump_cut", "Saut court si Espace relâché (x)", 1.0, 5.0, 0.1],
	[&"fall_factor", "Retombée plus rapide (x)", 1.0, 3.0, 0.05],
	[&"throw_factor", "Force de lancer (x)", 0.3, 2.5, 0.05],
	[&"wolf_speed", "Vitesse du loup (x)", 0.7, 1.8, 0.01],
	[&"stun_time", "Assommage (s)", 1.0, 12.0, 0.5],
	[&"braking", "Freinage (m/s²)", 2.0, 60.0, 1.0],
	[&"slide_time", "Glissade (s)", 0.2, 2.0, 0.05],
	[&"climb_speed", "Escalade (m/s)", 0.5, 4.0, 0.1],
	[&"climb_time", "Escalade max (s)", 0.2, 4.0, 0.1],
	[&"wolf_climb", "Loup qui grimpe (x)", 0.2, 1.5, 0.05],
	[&"wall_jump_height", "Saut mural, haut (m)", 0.3, 2.5, 0.05],
	[&"wall_jump_push", "Saut mural, élan (m/s)", 1.0, 8.0, 0.1],
	[&"big_fall", "Grosse chute dès (m)", 0.8, 6.0, 0.1],
	[&"fly_speed", "Vol (m/s)", 2.0, 40.0, 1.0],
	[&"look_after", "Attente animée après (s)", 0.0, 20.0, 0.5],
	[&"head_follow", "Tête : suit le regard", 0.0, 1.0, 0.05],
	[&"torso_follow", "Buste : torsion vers le regard", 0.0, 1.0, 0.05],
	[&"foot_lock", "Pieds : collés au sol", 0.0, 1.0, 0.05],
	[&"foot_ground", "Pieds : suivent la pente", 0.0, 1.0, 0.05],
	[&"body_weight", "Corps : poids (élan, réception)", 0.0, 2.0, 0.05],
	[&"back_curve", "Dos : courbe", 0.0, 2.0, 0.05],
	[&"camera_lag", "Caméra : souplesse (s)", 0.0, 0.3, 0.01],
	[&"camera_speed", "Caméra : recul au sprint (°)", 0.0, 20.0, 1.0],
	[&"dust", "Poussière sous les pieds", 0.0, 1.0, 0.1],
	[&"eye_follow", "Yeux : partent avant la tête", 0.0, 1.0, 0.05],
	[&"blink_every", "Yeux : cligne toutes les (s)", 0.0, 12.0, 0.5],
]
## Section « Mouvement secondaire » : ressorts de la tête et des mains.
const SPRINGS: Array[Array] = [
	[&"head_stiffness", "Tête : raideur", 0.0, 30.0, 0.5],
	[&"hand_stiffness", "Mains : raideur", 0.0, 30.0, 0.5],
	[&"head_drag", "Tête : frottement", 0.0, 1.0, 0.01],
	[&"hand_drag", "Mains : frottement", 0.0, 1.0, 0.01],
	[&"head_gravity", "Tête : gravité", 0.0, 10.0, 0.1],
	[&"hand_gravity", "Mains : gravité", 0.0, 10.0, 0.1],
]

@export var walk_speed: float = 1.4
@export var run_speed: float = 3.5
@export var sprint_speed: float = 5.6 ## villageois seulement, les mains vides
@export var sprint_time: float = 4.0 ## pour vider toute l'endurance
@export var sprint_rest: float = 7.0 ## pour la remplir
@export var acceleration: float = 12.0
@export var start_boost: float = 2.0 ## accélération multipliée à l'arrêt, revient à 1 à la vitesse voulue
@export var steering: float = 600.0 ## en virage, l'élan tourne au lieu de se perdre ; 0 : il se perd
@export var jump_height: float = 1.1
@export var jump_cut: float = 2.6 ## gravité pendant la montée une fois Espace relâché ; 1 : toujours le même saut
@export var fall_factor: float = 1.3 ## gravité en retombant d'un saut
@export var throw_factor: float = 1.0 ## multiplie la force de lancer de chaque objet
@export var wolf_speed: float = 1.15 ## multiplie la marche et la course du loup
@export var stun_time: float = 6.0
@export var braking: float = 14.0 ## plus fort que l'accélération
@export var slide_time: float = 0.7
@export var climb_speed: float = 1.8
@export var climb_time: float = 1.2 ## durée d'escalade avant de retoucher le sol
@export var wolf_climb: float = 0.5 ## vitesse du loup sur les murs et les rebords
@export var wall_jump_height: float = 1.1
@export var wall_jump_push: float = 4.0
@export var big_fall: float = 2.2 ## roulade ou réception appuyée à partir de cette hauteur
@export var fly_speed: float = 10.0 ## outil de test, en solo ; trois fois plus avec Maj
@export var look_after: float = 4.0 ## sans bouger, avant qu'il regarde autour de lui
@export var head_follow: float = 0.8 ## part du regard de la caméra prise par la tête et le cou
@export var torso_follow: float = 0.4 ## la même pour le dos ; plafonnée par BodyMotion.TORSION
@export var foot_lock: float = 1.0 ## 1 : ils ne glissent jamais mais tirent sur les jambes ; 0 : ils suivent l'animation
@export var foot_ground: float = 1.0 ## part de la pente et des marches suivie par les pieds
@export var body_weight: float = 1.0 ## penché au départ et au freinage, genoux qui plient à la réception
@export var back_curve: float = 1.0 ## dos rond qui se tasse et se déplie à chaque pas ; 0 : celui des clips
@export var camera_lag: float = 0.07 ## retard de la caméra sur le personnage ; nul en visant
@export var camera_speed: float = 7.0 ## degrés de champ ajoutés en sprintant
@export var dust: float = 1.0 ## 0 : aucune
@export var eye_follow: float = 1.0 ## part de l'écart entre la tête et la cible prise par les yeux
@export var blink_every: float = 4.0 ## en moyenne ; 0 : jamais
@export_group("Mouvement secondaire")
@export var secondary_motion: bool = true
@export var head_stiffness: float = 8.0
@export var head_drag: float = 0.3
@export var head_gravity: float = 0.2
@export var hand_stiffness: float = 14.0
@export var hand_drag: float = 0.3
@export var hand_gravity: float = 0.2


func values() -> PackedFloat32Array:
	var list := PackedFloat32Array()
	for slider: Array in SLIDERS + SPRINGS:
		list.append(get(slider[0]))
	list.append(float(secondary_motion))
	return list


func apply(list: PackedFloat32Array) -> void:
	var sliders := SLIDERS + SPRINGS
	for k: int in mini(list.size(), sliders.size()):
		if is_finite(list[k]):
			set(sliders[k][0], clampf(snappedf(list[k], 0.001), sliders[k][2], sliders[k][3]))
	if list.size() > sliders.size():
		secondary_motion = list[sliders.size()] > 0.5
