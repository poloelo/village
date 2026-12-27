class_name Intent
extends RefCounted
## Ce que veut faire un personnage. Rempli par le clavier ou par un bot, lu par Player :
## le personnage ne sait pas qui le commande.

var direction := Vector3.ZERO ## à plat, dans le monde, longueur 0-1
var run: bool = false
var sprint: bool = false ## maintenu ; sans endurance, il court
var short_jump: bool = false ## saut relâché : la montée est écourtée
var yaw: float = 0.0 ## visée, en radians
var pitch: float = -0.22
var charge: bool = false ## maintenu : arme le lancer, ou fixe la visée les mains vides ; relâché : lance
var use: bool = false ## F maintenu
var crouch: bool = false ## maintenu : accroupi ; en vol, descendre
var rise: bool = false ## maintenu, en vol : monter
# Impulsions : remises à faux par le personnage une fois lues.
var jump: bool = false
var grab: bool = false
var strike: bool = false
var slide: bool = false ## glisser ; suspendu à un rebord : lâcher


func stop() -> void:
	direction = Vector3.ZERO
	run = false
	sprint = false
	charge = false
	use = false
	crouch = false
	rise = false
	clear_pulses()


func clear_pulses() -> void:
	jump = false
	grab = false
	strike = false
	slide = false


## Vecteur visé.
func aim() -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.RIGHT, pitch).rotated(Vector3.UP, yaw)


func look_along(where: Vector3) -> void:
	yaw = atan2(-where.x, -where.z)
	pitch = atan2(where.y, Vector2(where.x, where.z).length())
