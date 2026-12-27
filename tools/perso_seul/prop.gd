class_name Prop
extends RigidBody3D
## Version courte, pour le personnage seul : ce dont Player a besoin pour porter, armer et bousculer un objet.
## Pour s'en servir : donner `held` et `carrying` au joueur, et écouter ses signaux (`grab_pressed`, `throw_released`…).

@export var lourd: bool = false ## se porte à deux mains et ralentit
@export var poignets := Vector3(0.18, -0.05, 0.0) ## m, place des poignets depuis le centre : de côté, en hauteur, vers l'avant

var holder: Player


func is_linked() -> bool:
	return false
