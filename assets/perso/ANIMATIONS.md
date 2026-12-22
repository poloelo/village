# perso.glb : 38 animations

Même modèle, même squelette, mêmes textures. Remplace res://assets/perso/perso.glb.
Animations sur place, avant vers +Z, 1 unité = 1 m. Les boucles sont réglées à l'import (noms sans « -loop » dans Godot).

## Vitesse du sol pour laquelle les pieds ne glissent pas
| Clip | m/s | Durée du cycle |
|---|---|---|
| Walk, CarryWalk | 1,4 | 1,00 s |
| Run, CarryRun | 4,0 | 0,62 s |
| HeavyWalk | 1,6 | 0,86 s |
| CrouchWalk | 1,3 | 0,96 s |
| WolfWalk | 1,6 | 1,05 s |
| WolfRun | 4,6 | 0,60 s |

Cadence = vitesse réelle / vitesse du tableau. Tous ces cycles commencent sur l'appui du pied gauche :
on peut mélanger marche et course à la même phase (BlendSpace1D synchronisé).

## Boucles
Idle, CarryIdle, HeavyIdle, WolfIdle, CrouchIdle, Fall, Slide, Climb, Hang, ThrowReady, LassoSpin, Pull, Tied, Capture, Down

## Une seule fois (durée, moment utile)
| Clip | Durée | À savoir |
|---|---|---|
| Jump | 0,42 | puis Fall ; l'impulsion part à 0 |
| Land | 0,38 | interruptible dès 0,10 si le joueur bouge |
| Roll | 0,62 | gros saut ; avancer d'environ 3,6 m/s |
| RunStop | 0,48 | dérapage ; 4 m/s à 0 en 0,30 s (0,60 m) ; interruptible |
| WallJump | 0,45 | dos au mur, le personnage regarde déjà vers la sortie |
| Vault | 0,50 | clôture de 1 m, 2 m parcourus, mains sur la barre au milieu |
| ClimbUp | 0,75 | voir ci-dessous |
| PickUp | 0,42 | l'objet vient en main à 0,13 |
| Throw | 0,55 | l'objet part à 0,14 |
| Attack | 0,55 | touche à 0,20 |
| WolfAttack | 0,55 | touche à 0,17 |
| LassoThrow | 0,50 | la corde part à 0,19 |
| Hit | 0,36 | |
| KnockBack | 0,62 | tombe en arrière, puis Down |
| GetUp | 0,98 | part de Down |

## Murs
- Le centre du personnage est à 0,30 m du mur (rayon de la capsule).
- Climb : monter à 1,79 m/s à cadence 1.
- Hang : les pieds sont 1,75 m sous le rebord.
- Vault : hauteur des pieds = 0,66 * sin(pi * t / 0,5) ^ 0,9 ; avance régulière de 2 m, clôture au milieu.
- ClimbUp : le code déplace le personnage pendant que les mains restent sur le rebord. Collisions coupées pendant ce temps.

| t | 0 | .05 | .10 | .15 | .20 | .25 | .30 | .35 | .40 | .45 | .50 | .55 | .60 | .65 | .70 | .75 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| haut | 0 | -.02 | -.04 | .064 | .313 | .615 | .877 | 1.032 | 1.143 | 1.254 | 1.412 | 1.595 | 1.70 | 1.726 | 1.744 | 1.75 |
| avant | 0 | 0 | 0 | .002 | .006 | .014 | .025 | .049 | .115 | .202 | .315 | .461 | .56 | .605 | .637 | .65 |
