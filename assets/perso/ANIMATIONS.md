# Personnages : 2 modèles, même squelette de 20 os (plus la mâchoire pour perso_meshy)

| Fichier | Pour | Animations |
|---|---|---|
| perso_meshy.glb | joueurs et bots, corps 0 | 51 |
| perso.glb | le loup seulement, avec texture_*.png | 38 |

Animations sur place, avant vers +Z, 1 unité = 1 m. Les boucles sont réglées à l'import (noms sans « -loop » dans Godot).
perso_meshy a trois surfaces : 0 la peau et le fond de bouche (`corps`, 2048), 1 les yeux, 2 les dents. Source : `perso_rig_yeux.blend` (chez Paul, pas dans le dépôt). Clips inchangés.
Il a trois os de plus, enfants de Head, qu'aucun clip n'anime : `Jaw` (mâchoire), `LeftEye` et `RightEye` (tournés par `player/eyes.gd`, 26° de côté et 12° en hauteur au plus). Au repos la bouche est entrouverte de 2,25° ; tourner `Jaw` en X de 2 à 12° de plus pour parler.
Il a 7 expressions (blend shapes) : Eye_closed, Eyebrow_left_up, mouth_left_edge_up, mouth_right_edge_up, sime_upside_down, Angry_eyebrows, Scared_eyebrows. Le jeu ne se sert que d'`Eye_closed`, pour cligner.
Huit essais (parler, colère, peur, menteur, surprise, tristesse, rire, neutre) : `Bureau/projet village/visage/perso_visage.blend` et `visage.mp4`. `Eye_closed` à -1 écarquille les yeux.
Yeux : iris et pupille creusés dans le globe ; reflet peint dans la texture et un peu lumineux (`perso_meshy_reflet.png`) pour rester visible la nuit.
Texture de perso_meshy : linéaire avec mipmaps. Celle du loup reste au plus proche.

## Vitesse du sol, mesurée au chargement
`player/gait_cycles.gd` mesure le recul des pieds posés ; rien n'est à régler ici. Mesures actuelles, en m/s :

| Clip | perso_meshy | perso |
|---|---|---|
| Walk | 1,53 | 1,39 |
| Run | 3,10 | 3,77 |
| JogForward | 2,40 | 2,34 |
| MocapWalkBack | 1,15 | - |
| MocapWalkLeft | 1,26 | - |
| MocapWalkRight | 1,12 | - |
| CarryWalk | 1,38 | 1,37 |
| CarryRun | 3,66 | 3,76 |
| HeavyWalk | 1,59 | 1,59 |
| WolfWalk | 1,58 | 1,53 |
| WolfRun | 4,39 | 4,44 |

Chaque clip est recopié en un cycle d'une seconde, pied gauche posé à 0 et pied droit à 0,5 : tous se mélangent sur
le même pied. Cadence = vitesse réelle / foulée du mélange. Le Run de perso_meshy contient plusieurs foulées :
une seule est gardée. Pour voir toutes les mesures, lancer le jeu avec `-- --cycles`.

## Qui joue quand
- Vers l'avant : Walk jusqu'à 1,5 m/s, JogForward (pour perso_meshy, celui fait dans Cascadeur ; pour le loup, le trot Mixamo de `mixamo_*.res`) de 2,7 à 4,2, puis RunForward (`Run Forward.fbx`) dès 5,2 pour le sprint (`PlayerAnim.GAITS`). Run et MocapDash ne servent plus au déplacement.
- En armant un lancer, le corps regarde la cible et les jambes suivent le déplacement. MocapWalkLeft et
  MocapWalkRight sont des marches vers l'avant, bassin tourné de 80° : le buste compense. Les biais sont fabriqués à partir
  de ces clips, de Walk et de MocapWalkBack. Au-delà de 109°, le bassin passe de l'autre côté et le perso recule.
- Un pied posé ne bouge plus : la jambe se plie pour rattraper l'écart (`player/body_motion.gd`).
- En marchant, un pied se pose au plus 2 cm plus loin de l'autre que dans l'animation (`BodyMotion.WIDER`) : après un virage, ils se rapprochent vite.
- Objet porté : les mains le suivent (`BodyMotion._hold_object`), à la place donnée par `poignets` sur chaque objet. Cadences dans `PlayerAnim.GRAB_PACE` et `LIFT_PACE`.
- Dans les fichiers, mais pas encore utilisées : MocapRunTired, MocapWalkNormal, MocapWalkTired, MocapWalkOld,
  MocapWalkProud, MocapWalkSad, MocapWalkGiant, MocapWalkHappy, MocapWalkNotConfident, CrouchWalk, Climb (remplacé par ClimbWall).
- Accroupi : CrouchIdle à l'arrêt, CrouchedWalk (Mixamo) en marchant, foulée de 1,24 m.

## Gestes Mixamo
`mixamo_*.res` : 21 clips par corps, convertis du squelette Mixamo vers nos 20 os (les doigts sont perdus).
Joués sur place par `Player.start_work()`, liste dans `PlayerAnim.WORKS` ; bouger ou agir les arrête. À essayer en solo :
F1 > « Jouer un geste… ». Pour les refaire depuis un nouveau GLB :
`godot --headless --path . --script tools/import_mixamo.gd -- --source=CHEMIN/perso_mixamo.glb --clip="SitTalking-loop:CHEMIN/Sitting Talking.fbx" --clip="CrouchedWalk-loop:CHEMIN/Crouched Walking.fbx"`
`--garder` ne touche pas aux autres clips et n'ajoute que ceux de `--clip`. Les fichiers de départ sont dans `Bureau/projet village`.
`--clip` ajoute ou remplace un clip. Trot vient du GLB : `Jog Forward.fbx` seul donne une pose cassée.
Creuser, Traire, Pousser une brouette, Accroupi, Marche accroupie, Assis, Assis discuter, Attente, Trot, Course et Envie pressante bouclent ; S'asseoir enchaîne sur Assis.
`i_need_to_pee_animation` (« Envie pressante ») est une blague : l'essai de marche à jambes serrées, figé en geste.
Il ne vient pas de Mixamo : sans `--garder`, l'import le perdrait.

## Clips faits par Paul dans Cascadeur
`cascadeur_meshy.res` : clips ajoutés au chargement à ceux de `perso_meshy.glb` (même nom : ils le remplacent). Sources (.casc et .fbx) dans
`Bureau/projet village/animation refreshed`. Pour refaire l'attente après une retouche (exporter les os en FBX depuis Cascadeur) :
`godot --headless --path . --script tools/import_cascadeur.gd -- --repos=CHEMIN/perso_cascadeur.fbx --clip=LookIdle:CHEMIN/Idle.fbx --debut=180`
- JogForward : 24 images, 11 poses ; le poids passe d'une jambe à l'autre : le bassin (2 cm) puis la poitrine (7 cm) vont au-dessus de la jambe d'appui, et le dos se courbe. `Jogging.fbx` contient trois foulées : `--debut=24 --images=24`. À la course (3,5 m/s) il est joué 1,46 fois plus vite. Fidélité au clip : `--part=fidele`.
- Pour ces clips de course faits à la main, le jeu ne redresse pas le pied en l'air (`GaitCycles._handmade`).
- Walk : 28 images, 9 poses, pieds presque sur une ligne, bras serrés, épaules à l'opposé du bassin. `Marche.fbx` contient trois foulées
  de suite : importer celle du milieu avec `--clip=Walk:CHEMIN/Marche.fbx --debut=28 --images=28`, la boucle y est exacte.
  `GaitCycles` ne tend pas ses jambes et ne relève pas ses orteils, contrairement aux clips capturés.
- LookIdle : 16 s en boucle, regarde devant, à gauche puis à droite. Joué après `look_after` secondes sans bouger (4 par défaut, panneau F1) ;
  avant, et en tournant sur place, c'est Idle. Dans Cascadeur il commence à droite ; `--debut=180` le fait commencer de face.
- Ses petits pas sont notés dans le clip (`left_step`, `right_step`) : `BodyMotion` ne retient pas ce pied au sol pendant ce temps.
- Pendant LookIdle, la tête ne suit la caméra que si elle est à plus de 10° sur le côté (`GLANCE_FROM`) : sinon elle garde ses propres regards.
- Mesure : `--headless --fixed-fps 60 --path . -- --part=attente --check=DOSSIER`.

## Tête et buste vers la direction
- En marchant, la tête part vers la nouvelle direction, puis le buste se tord, puis le bassin tourne (`BodyMotion.way`, `LEAD_*`).
  À l'arrêt, tête et buste suivent la caméra. Les bras qui portent ou visent gardent leur buste.
- Réglages F1 : « Tête : suit le regard » et « Buste : torsion vers le regard » ; plafond `TORSION`.
- Tout passe par un ressort sans rebond (`GAZE_PACE`, `TORSION_PACE`) : en gauche-droite rapide, la tête et le dos ne sursautent pas.
- Clic droit les mains vides (`Player.is_watching`) : le corps reste vers la visée, les jambes courent de côté ou à reculons.
- Mesure : `--headless --fixed-fps 60 --path . -- --part=regard --check=DOSSIER`.

## Visée et retouches
- `player/pose_fixes.gd` : retouche les mains et le dos au passage du rebord, au chargement. Les .glb ne changent pas.
- Lancer : ThrowLight (`Throw Object.fbx`, objets légers, main droite) et ThrowHeavy (`Throw In.fbx`, objets lourds, deux mains),
  haut du corps seulement (`UPPER` dans `tools/import_mixamo.gd`) : les jambes restent à la marche.
  La jauge fait avancer l'élan ; relâcher joue la suite, et l'objet part 0,14 s (pleine charge) à 0,22 s après (`PlayerAnim.THROWS`, `LET_GO`).
  L'objet parti, les bras reviennent en 0,32 s (`THROW_FADE`) sans attendre la fin du clip, où ils restent immobiles ; les jambes
  gardent la direction de la course pendant que le corps s'y tourne. Test : `--part=lancer`.
  Pour les refaire : `--garder --clip="ThrowHeavy@60:CHEMIN/Throw In.fbx" --clip="ThrowLight@60:CHEMIN/Throw Object (petits objets).fbx"`.
- La torsion des pas de côté est retirée par étage : bassin 50 %, bas du dos 20 %, haut du dos 20 % (`BodyMotion.UNTWIST`).
- Regard : deux LookAtModifier3D, RegardNeck (35 %) et RegardHead (75 %) : la cible en visant, sinon la direction ou la caméra ; 0,12 s de retard à l'arrêt ou en visant.
- Mesure : `--headless --fixed-fps 60 --path . -- --part=visee --check=DOSSIER [--corps=0]`.

## Marche et demi-tour
- Dans les clips capturés (Walk, Run, Mocap*), le pied posé pique du nez de 15°, orteils sous le sol. `GaitCycles` relève le pied
  (`TOES`), puis remonte le bassin jusqu'à ce que la jambe d'appui soit presque tendue (`UPRIGHT`). Les .glb ne changent pas.
- Demi-tour en courant (`Moves.pivoting`) : il freine face à sa course avec RunStop, puis se retourne vite. Pas pour le loup, ni en
  visant ou en portant lourd. Réglages : `PIVOT_FROM`, `PIVOT_END`, `PIVOT_TIME`, `PIVOT_GRIP` dans `player/moves.gd`.
- Mesure : `--headless --fixed-fps 60 --path . -- --part=marche --check=DOSSIER [--corps=0]`.

## Trot et sprint
- Trot et sprint gardent les clés Mixamo d'origine : seul le placement des pieds est corrigé (appuis, hauteur). Ni lissage ni jambes redressées.
- `LANDING` : le pied prend la vitesse du sol avant de se poser.

## Escalade
- ClimbWall (Mixamo « Climbing Up Wall ») boucle en 2 s, prises à 0,5 m/s. `WallGrips.prepare` le rapproche du mur et note les prises.
- En jeu, un membre qui tient ne bouge plus ; chaque nouvelle prise est décalée au hasard (`HANDS`, `FEET`).
- Rebord (`PoseFixes`) : `GRIPS` tourne les mains doigts vers le haut ; `LEDGE_*` relève le bassin et le dos, pour que la cuisse
  ne colle pas à la poitrine.

## Mouvement secondaire
SpringBoneSimulator3D sur Neck -> Head et LowerArm -> Hand, après l'AnimationTree. Réglable au panneau F1. Les ressorts ne
sentent que les changements de vitesse. Ajout maximal : 22° pour la tête, 28° pour une main. Ceux des mains s'effacent
quand elles portent, visent ou grimpent. Capsule de collision sur le torse, à l'épaisseur du corps.

## Boucles
Idle, CarryIdle, HeavyIdle, WolfIdle, CrouchIdle, Fall, Slide, Climb, Hang, ThrowReady (ne sert plus), LassoSpin, Pull, Tied, Capture, Down, et toutes les Mocap*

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
| Throw | 0,55 | ne sert plus, voir ThrowLight et ThrowHeavy |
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

## Virages et rotation sur place
- Aucun clip en plus : tout est calculé par-dessus dans `player/body_motion.gd`, donc aussi chez les autres joueurs.
- Le pied posé garde sa place et son orientation ; le pied en l'air vise déjà la nouvelle direction (`STANCE`, `MAX_LEAD`)
  et ne se pose pas en travers de l'autre (`APART`). Le buste part en premier et penche dans le virage (`TURN_AHEAD`, `LEAN`).
- Un pied reste à 16 cm au plus de sa place normale (`MAX_SLIP`), 20 cm le temps d'un pas ; au bord il se lève et se repose
  (`CATCH_TIME`, `CATCH_HIGH`) au lieu d'étirer la jambe.
- Immobile, le villageois se tourne vers la caméra à partir de 60° d'écart (`STILL_GAP` dans `player.gd`), par petits pas
  (`STEP_AT`, `STEP_TIME`, `STEP_HIGH`). La tête suit la caméra avant le corps.
- Mesure : `--headless --fixed-fps 60 --path . -- --part=virages --check=DOSSIER`.

## Pas de tremblement
- Le bassin descend par un ressort (`DROP_SPEED`) et le genou se tend en douceur (`SOFT`), dans `body_motion.gd`.
- `Run` porte le bassin 26 cm derrière les autres clips : `GaitCycles` recentre chaque cycle au chargement. Les .glb ne changent pas.
- Le mélange des allures avance à chaque image affichée (`PlayerAnim._process`), jamais par pas physique.
- Un geste qui en coupe un autre en plein fondu repart de la pose affichée (`BodyMotion.settle`).
- Mesure : `--headless --fixed-fps 144 --path . -- --part=tremble --check=DOSSIER`. À 60 images/s, une partie des défauts ne se voit pas.

## Sol, poids et poussière
Calculés par-dessus les clips dans `player/body_motion.gd`, donc aussi chez les autres joueurs. Ne pas les mettre dans les clips.
- Pente et marches : un rayon sous la cheville et un sous la pointe donnent la hauteur de chaque pied ; le bassin descend vers le plus bas (`SLOPE_DROP`).
  Un pied resté plus de 27 cm plus bas (`TOO_LOW`) se lève. Hors sol (`PlayerAnim.AIRBORNE`), rien n'est cherché.
- Poids : penché au départ et au freinage (`PUSH_LEAN`), genoux pliés à la réception (`LAND_DIP`), marches avalées par le bassin (`RISE_PACE`).
- Dos (essai) : courbe ajoutée os par os sur Spine, Chest, Neck et Head (`CURVE_*`), plus ronde quand le bassin descend, dépliée quand il monte. F1 : « Dos : courbe », 0 pour revoir les clips seuls.
- Signaux `stepped` et `landed` : `player/step_dust.gd` en fait de la poussière ; des bruits de pas peuvent s'y brancher.
- À faire dans Cascadeur : voir `docs/prompt-animations.md`.
