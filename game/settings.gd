class_name Settings
extends Resource
## Réglages communs à tous, dans `reglages.tres` : modifiables dans l'inspecteur ou au
## panneau F1 du test solo. En ligne, ce sont ceux de l'hôte qui comptent.

## [propriété, libellé, minimum, maximum, pas]
const SLIDERS: Array[Array] = [
	[&"walk_speed", "Marche (m/s)", 0.5, 4.0, 0.1],
	[&"run_speed", "Course (m/s)", 2.0, 9.0, 0.1],
	[&"acceleration", "Accélération (m/s²)", 2.0, 40.0, 1.0],
	[&"jump_height", "Saut (m)", 0.4, 2.5, 0.05],
	[&"throw_factor", "Force de lancer (x)", 0.3, 2.5, 0.05],
	[&"wolf_speed", "Vitesse du loup (x)", 0.7, 1.8, 0.01],
	[&"stun_time", "Assommage (s)", 1.0, 12.0, 0.5],
]

@export var walk_speed: float = 1.4
@export var run_speed: float = 4.0
@export var acceleration: float = 12.0
@export var jump_height: float = 1.1
@export var throw_factor: float = 1.0 ## multiplie la force de lancer de chaque objet
@export var wolf_speed: float = 1.15 ## multiplie la marche et la course du loup
@export var stun_time: float = 6.0


func values() -> PackedFloat32Array:
	var list := PackedFloat32Array()
	for slider: Array in SLIDERS:
		list.append(get(slider[0]))
	return list


func apply(list: PackedFloat32Array) -> void:
	for k: int in mini(list.size(), SLIDERS.size()):
		if is_finite(list[k]):
			set(SLIDERS[k][0], clampf(snappedf(list[k], 0.001), SLIDERS[k][2], SLIDERS[k][3]))
