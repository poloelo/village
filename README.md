# village : poursuite loup contre villageois

Prototype séparé de « royaume ». But : savoir si une poursuite à trois en ligne est amusante.

## Test solo, avec des bots
F5, puis choisir le niveau des bots et une situation : bac à sable, un loup me chasse, je suis le loup,
capture, bots seuls. **F1** ouvre le panneau : réglages en direct, ralenti, figer les bots, voler (F3 : traverse tout, Espace monte, Ctrl descend, Maj accélère), remettre à zéro,
enregistrer. « Enregistrer » écrit `reglages.tres`, relu à chaque lancement, en ligne aussi.

Les bots n'ont que des moyens humains : ils voient devant eux et pas à travers les murs, réagissent en
0,25 à 0,4 s, visent avec une erreur et passent par les mêmes contrôles que les joueurs.

## Essayer en ligne, sur un seul PC
Dans Godot : Débogage > Personnaliser les instances > 3 instances, puis F5.
Une fenêtre clique « Héberger », les autres « Rejoindre » (adresse 127.0.0.1).
L'hôte choisit le loup, puis « Lancer la manche ». On ne peut pas rejoindre pendant une manche.
La latence simulée se choisit dans le menu de l'hôte, avant d'héberger ; elle s'applique dans les deux sens.

## Essayer à plusieurs PC
Même réseau local : les invités entrent l'adresse IP locale de l'hôte. Par Internet : l'hôte ouvre le port UDP 24567.

## Les cartes
- `main.tscn` (F5) : la cour de test. Les tests automatiques s'y déroulent.
- `village.tscn` (l'ouvrir puis F6) : le village et sa forêt, mêmes menus et mêmes règles.
  En ligne, tout le monde doit lancer la même scène.
- `carte.tscn` (l'ouvrir puis F6) : la carte générée, en cours. F2 : panneau de réglages. Valeurs enregistrées : `carte_reglages.tres`.
  Voir « Carte générée » plus bas. `village.tscn` reste la carte de référence tant que celle-ci n'est pas validée.
- `decor/` : textures, arbres et maisons, à glisser dans une scène. Les PNG de `decor/textures/` se repeignent à la main.
- Les fichiers de départ (Blender, Cascadeur, Mixamo) ne sont pas dans le projet : ils sont sur le PC de Paul, `Bureau/projet village`.
- `tools/village/` : fabrique tout cela (`layout.gd` est le plan). Relancer `build.gd` écrase `village.tscn`.

## Carte générée
`mapgen/` fabrique la carte à partir d'une graine et de `MapGenSettings`. Même graine et mêmes réglages, même carte sur chaque PC.
- Modèles du calcul : `docs/mapgen/gen.js` (la page web) et `gen_strates.js` (carte compacte, strates, crêtes, passerelles).
- Pièces à remplacer par de vrais modèles, dans `decor/carte/` : `falaise_1` à `falaise_4` (8 m de large, 8 m de haut, 6 m de
  profondeur, origine au milieu, +z vers le vide), `rocher_1` à `rocher_3`, `passerelle` (tronçon de 2 m le long de z).
  Garder un `MeshInstance3D` et des `CollisionShape3D` dans la scène : la carte les reprend tels quels, étirés à la taille de l'à-pic.
- Bâtiments et lieux, dans `decor/lieux/` : modèles provisoires à remplacer, façade vers +z, sol à y = 0. Maisons, taverne et église viennent
  de `decor/maisons/`. La liste « lieu, scène » est en haut de `mapgen/map_sites.gd`. La carte mesure chaque modèle et aplanit le sol à sa taille ;
  une pièce qui doit déborder (roue du moulin) s'appelle `Deborde...`. `lanterne.tscn` contient sa lumière.
- `tools/mapgen_sites.gd` a fabriqué ces modèles. Le relancer les écrase, sauf avec `-- --only forge,prison`.
- Roche du mont : pas de terrain dessous. Mettre sa scène dans `Massif Scene` du nœud `Carte` ; vide, une masse provisoire la remplace.
- `tools/mapgen_assets.gd` a fabriqué ces pièces et `carte.tscn`. Le relancer les écrase.
- Panneau (F2, au menu ou en solo) : curseurs, graine (R : au hasard), note de chaque critère, lieux sans place, vue d'ensemble (V).
  « Enregistrer ces réglages » écrit `carte_reglages.tres`, qui sert à chaque lancement.
- Meilleures graines : `godot --headless --path . --script res://tools/mapgen_search.gd -- --count 300`
- Contrôle (collision, pente des chemins, rien en travers, chaque bâtiment posé et accessible à pied) : `godot --headless --path . --script res://tools/mapgen_check.gd -- --seeds 26,42`
- Export JSON : `godot --headless --path . --script res://tools/mapgen_export.gd -- --seeds 385,169 --out DOSSIER`
  (`--reference` pour les réglages de la page web), puis `node docs/mapgen/compare.js DOSSIER gen.js` pour chercher un écart.
- En ligne : l'hôte choisit sa carte au menu (F2) puis héberge. Il envoie graine et réglages ; chaque invité fabrique la même carte,
  vérifie qu'elle est identique, puis entre. La manche ne part pas tant que quelqu'un charge. Le panneau reste fermé en ligne.
  `-- --host --graine=42` : héberger directement avec cette graine.
- Taille en cours : 250 x 220 m, graine 52. `Croisements` relie les lieux de travail entre eux ; `Falaises en pente` les adoucit ;
  `Place des guets` 2 les met en haut, au bord d'une falaise.
- `mapgen/map_footpath.gd` taille un sentier praticable jusqu'à chaque lieu de ronde.
- Combien de fois les villageois se croisent : `godot --headless --path . --script res://tools/mapgen_meet.gd -- --seeds 52,63 --games 200`
- Les bots marchent, travaillent et fuient sur cette carte, sans sauter ni grimper.

## Règles
- Rondes (`carte.tscn` seulement) : deux par villageois, tirées pour tout le village. Trois étapes chacune : aller au lieu indiqué,
  les mains vides, et maintenir F 8 s. La ronde d'un mort revient aux autres, là où elle en était. Toutes faites, les villageois gagnent ;
  si la nuit tombe avant (6 min, « day_length »), le loup gagne. Métiers et gestes : `game/patrol.gd` ; nombre et durée : nœud Round.
- Loup : clic gauche pour frapper (1 PV). Il gagne s'il élimine les villageois.
- Villageois : 3 PV. Un objet lourd (bûche, marmite) lancé sur le loup l'assomme 6 s.
- Capture : les deux villageois maintiennent F 2 s près du loup assommé, dont un avec la corde en main.
- Sur les cartes sans rondes, les villageois gagnent aussi s'il en reste un après 2 min 30.

## Se déplacer
- Clôture : elle se franchit toute seule en courant dessus.
- Glissade : Ctrl en courant.
- Accroupi : tenir Ctrl, à l'arrêt ou en marchant (1 m/s). Visuel seulement : la hauteur de collision ne change pas.
- Escalade : sauter en avançant contre un mur (1,2 s au plus). Au rebord, continuer d'avancer pour se hisser,
  reculer ou Ctrl pour lâcher. Les toits qui dépassent s'attrapent aussi.
- Saut mural : Espace contre un mur en l'air, une fois par mur avant de retoucher le sol.
- Grosse chute : roulade si l'on avance, réception appuyée sinon.
- Un objet lourd empêche tout cela, sauf la roulade. Le loup court plus vite, grimpe deux fois moins vite
  et n'a pas le saut mural. Le mur d'enceinte ne se grimpe pas.
- Bac à sable : le parcours est derrière le mur sud, ouvert dans cette situation seulement.

- Virage : l'élan tourne avec le perso au lieu de se perdre. Demi-tour en courant : il freine d'abord.
- Saut : appui bref, petit saut ; Espace tenu, saut entier. Il retombe plus vite qu'il ne monte.
- Marches et pierres jusqu'à 32 cm (`Player.STEP_HIGH`) : elles se montent sans sauter.

## Le personnage seul
- `player/essai.tscn` (l'ouvrir puis F6) : terrain d'essai sans réseau ni manche, avec pentes, escalier et parcours. F1 : tous les réglages.
- Dans n'importe quelle scène : glisser `player/player.tscn` et cocher `Alone`.
- Pour un autre jeu : `sh tools/export_perso.sh DOSSIER_VIDE` en fait un projet Godot à part (Git Bash sous Windows).
- Test : `godot --headless --fixed-fps 60 --path . res://player/essai.tscn -- --check`

## Commandes
ZQSD marcher, Maj courir, Z deux fois (garder appuyé) sprinter tant qu'il reste de l'endurance, Espace sauter, Ctrl s'accroupir ou glisser, E prendre ou lâcher, clic droit maintenu puis relâché lancer (les mains vides : il garde les yeux sur la visée et court de côté ou à reculons),
F corde, capture ou travail, Échap libère la souris.

## Réglages dans l'inspecteur
- `reglages.tres` (ou panneau F1) : marche, course, accélération, saut, lancer, vitesse du loup, assommage,
  freinage, départ, virage, saut court, retombée, pieds sur la pente, poids du corps, caméra, poussière, glissade, escalade, saut mural, grosse chute, et la section « Mouvement secondaire »
  (raideur, frottement, gravité de la tête et des mains, case pour tout couper).
  En ligne, ceux de l'hôte s'appliquent à tous.
- `main.tscn`, nœud Round : durée, PV, attaque du loup, capture, départs.
- `bots/facile.tres`, `bots/normal.tres` : réaction, visée, vue des bots.
- `props/*.tscn` : lourd, attachable, masse, force de lancer. Les autres propriétés n'ont pas encore d'effet.

## Fonctionnement
- `player/player.gd` obéit à un `Intent`, rempli par `keyboard.gd` ou par `bots/bot.gd`.
- `player/moves.gd` : clôture, glissade, escalade, saut mural, réception ; `player/player_anim.gd` : l'AnimationTree.
- `player/gait_cycles.gd` mesure la foulée de chaque corps au chargement ; `player/body_motion.gd` garde les pieds
  posés à leur place et ajoute les ressorts de la tête et des mains ; `player/wall_grips.gd` : prises de l'escalade ;
  `player/eyes.gd` : les yeux partent avant la tête et clignent (`eye_follow`, `blink_every`).
- Plein écran 1920×1080 ; F11 passe en fenêtre. Deux instances côte à côte : ajouter `--windowed`.
- Un seul corps de villageois, `perso_meshy.glb` ; en ajouter un à `Player.BODIES` suffit pour que l'hôte tire au sort. Le loup garde `perso.glb`.
  Vitesses et durées des clips : `assets/perso/ANIMATIONS.md`.
- `simulated` = calculé sur cette machine ; `is_me` = ma caméra et mon écran.
- `bots/` : `bot.gd` voit, se souvient et marche ; `wolf_mind.gd` et `villager_mind.gd` décident ;
  `yard_map.gd` sait où l'on peut marcher, sauter, grimper et redescendre.
- `solo/` : les situations, le panneau F1 et le parcours (`course.gd`).
- `game/round.gd` : règles, décidées par l'hôte et diffusées à tous ; `game/round_hud.gd` : affichage.
- `net/session.gd` : connexion, demandes, latence simulée ; `net/net_buffer.gd` : affichage lissé.
- `props/prop.gd` : script unique des objets ; l'invité anticipe ce qu'il prend, porte, pousse ou lance.

## Tests automatiques (commandes en tête de chaque fichier)
- `tools/bot_check.gd` : manches de bots en accéléré, avec le score.
- `tools/solo_check.gd` : les cinq situations et le panneau.
- `tools/village_check.gd` : la carte du village, toits, portes, lisière, objets.
- `tools/move_check.gd` : chaque mouvement, les toits, et 5 minutes de touches au hasard.
- `tools/feel_check.gd` : glisse des pieds, ressorts, et 15 minutes de touches au hasard, pour chaque corps.
- `tools/turn_check.gd` : marche et course en virage, rotation sur place : glisse, pivot et croisement des pieds.
- `tools/idle_check.gd` : attente du joueur, regards, petits pas, (`--part=attente`).
- `tools/eye_check.gd` : yeux avant la tête, clignements, assommé, loup sans yeux animés (`--part=yeux`).
- `tools/throw_check.gd` : fin d'un lancer, bras qui reviennent et jambes dans le sens de la course (`--part=lancer`).
- `tools/clip_check.gd` : trot affiché comparé os par os au clip de Cascadeur (`--part=fidele`).
- `tools/leg_check.gd` : ce que le jeu change aux genoux par rapport à l'animation, et cadence des clips (`--part=jambes`).
- `tools/look_check.gd` : tête et buste vers la direction, gauche-droite rapide, clic droit les mains vides (`--part=regard`).
- `tools/import_cascadeur.gd` : convertit une animation de Cascadeur pour `perso_meshy`.
- `tools/shake_check.gd` : tremblements et sauts du corps, à la cadence d'un écran 144 Hz.
- `tools/work_check.gd` : chaque geste Mixamo, pour chaque corps.
- `tools/body_check.gd` : deux instances en ligne, même corps pour le même joueur sur chaque écran.
- `tools/map_net_check.gd` : trois instances de `carte.tscn`, chacun reçoit la carte de l'hôte et voit les mêmes rondes.
- `tools/round_check.gd` : trois instances en ligne. `tools/net_check.gd` : ses outils ;
  ses propres scénarios à deux visaient l'ancienne pièce.
