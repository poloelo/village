# Personnages : 4 modèles de jeu, même squelette de 20 os

| Fichier | Pour | Animations |
|---|---|---|
| perso_meshy.glb | joueurs et bots, corps 0 | 67 |
| perso_jeune.glb | joueurs et bots, corps 1 | 67 |
| perso_rond.glb | joueurs et bots, corps 2 | 67 |
| perso.glb | le loup seulement, avec texture_*.png | 38 |

Animations sur place, avant vers +Z, 1 unité = 1 m. Les boucles sont réglées à l'import (noms sans « -loop » dans Godot).
Textures des trois corps : linéaires avec mipmaps. Celle du loup reste au plus proche.

## Vitesse du sol, mesurée au chargement
`player/gait_cycles.gd` mesure le recul des pieds posés ; rien n'est à régler ici. Mesures actuelles, en m/s :

| Clip | perso_meshy | perso_jeune | perso_rond | perso |
|---|---|---|---|---|
| Walk | 1,57 | 1,51 | 1,00 | 1,39 |
| Run | 3,21 | 2,26 | 2,06 | 3,77 |
| MocapDash | 4,24 | 4,09 | 3,77 | - |
| MocapWalkBack | 1,19 | 1,11 | 1,00 | - |
| MocapWalkLeft | 1,30 | 1,17 | 1,14 | - |
| MocapWalkRight | 1,16 | 1,08 | 1,00 | - |
| CarryWalk | 1,38 | 1,34 | 1,36 | 1,37 |
| CarryRun | 3,66 | 3,75 | 3,75 | 3,76 |
| HeavyWalk | 1,59 | 1,55 | 1,59 | 1,59 |
| WolfWalk | 1,58 | 1,54 | 1,56 | 1,53 |
| WolfRun | 4,39 | 4,46 | 4,39 | 4,44 |

Chaque clip est recopié en un cycle d'une seconde, pied gauche posé à 0 et pied droit à 0,5 : tous se mélangent sur
le même pied. Cadence = vitesse réelle / foulée du mélange. Le Run de perso_meshy contient plusieurs foulées :
une seule est gardée. Pour voir toutes les mesures, lancer le jeu avec `-- --cycles`.

## Qui joue quand
- Vers l'avant : Walk jusqu'à 1,5 m/s, Run vers 2,7, MocapDash dès 3,8 (`PlayerAnim.GAITS`).
- En armant un lancer, le corps regarde la cible et les jambes suivent le déplacement. MocapWalkLeft et
  MocapWalkRight sont des marches vers l'avant, bassin tourné de 80° : le buste compense. Les biais sont fabriqués à partir
  de ces clips, de Walk et de MocapWalkBack. Au-delà de 109°, le bassin passe de l'autre côté et le perso recule.
- Un pied posé ne bouge plus : la jambe se plie pour rattraper l'écart (`player/body_motion.gd`).
- Dans les fichiers, mais pas encore utilisées : MocapRunTired, MocapWalkNormal, MocapWalkTired, MocapWalkOld,
  MocapWalkProud, MocapWalkSad, MocapWalkGiant, MocapWalkHappy, MocapWalkNotConfident, CrouchIdle, CrouchWalk.

## Mouvement secondaire
SpringBoneSimulator3D sur Neck -> Head et LowerArm -> Hand, après l'AnimationTree. Réglable au panneau F1. Les ressorts ne
sentent que les changements de vitesse. Ajout maximal : 22° pour la tête, 28° pour une main. Ceux des mains s'effacent
quand elles portent, visent ou grimpent. Capsule de collision sur le torse, à l'épaisseur du corps.

## Boucles
Idle, CarryIdle, HeavyIdle, WolfIdle, CrouchIdle, Fall, Slide, Climb, Hang, ThrowReady, LassoSpin, Pull, Tied, Capture, Down, et toutes les Mocap*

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

## Clips Mixamo (dans les trois corps de joueurs, pas encore déclenchés en jeu)
Adaptés aux 20 os et aux proportions de chaque corps : pieds, genoux et mains recalés sur le sol. Sur place, avant vers +Z.
Pas d'os de doigts : les mains restent ouvertes. Le loup (perso.glb) ne les a pas.
- Boucles : IdleMixamo, JogForward, RunForward, CrouchIdleMixamo, SitIdle, WheelbarrowWalk, Digging, CowMilking.
- Une seule fois : SitDown (puis SitIdle), PullRope, PickFruit, PlantTree, Watering, ThrowObject, Dropping, TPose.

`perso_mixamo.glb` : le personnage Mixamo d'origine (65 os, 1,80 m, sans texture), source de ces 16 clips.
