class_name BotProfile
extends Resource
## Niveau d'un bot : ses limites humaines. Il n'a aucun autre avantage ni handicap.

@export var reaction_min: float = 0.25 ## s entre voir et réagir
@export var reaction_max: float = 0.32
@export var aim_error: float = 3.0 ## degrés (écart type)
@export var turn_rate: float = 340.0 ## degrés par seconde
@export var view_half_angle: float = 55.0 ## degrés de part et d'autre du regard
@export var view_range: float = 30.0 ## m
@export var strike_pause: float = 0.2 ## s d'hésitation en plus entre deux coups
@export var dodges: bool = true ## le loup zigzague devant un villageois armé
