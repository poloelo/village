# village : poursuite loup contre villageois

Prototype séparé de « royaume ». But : savoir si une poursuite en ligne est amusante.

## Test solo, avec des bots
Le menu règle le nombre de joueurs, loup compris (3 à 7, ou `--joueurs=7`) ; bac à sable et capture ont leur propre effectif.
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
- `carte_decoree.tscn` (l'ouvrir puis F6) : la même carte générée, habillée, graine 2096. Réglages : `carte_decoree_reglages.tres`. Voir « Décor » plus bas.
- `carte_rendu.tscn` (l'ouvrir puis F6) : la carte décorée avec le nouveau rendu : heures du jour, brume, pixels. F4 : le panneau. Voir « Rendu » plus bas.
- `decor/` : textures, arbres et maisons, à glisser dans une scène. Les PNG de `decor/textures/` se repeignent à la main.
- Les fichiers de départ (Blender, Cascadeur, Mixamo) ne sont pas dans le projet : ils sont sur le PC de Paul, `Bureau/projet village`.
- `tools/village/` : fabrique tout cela (`layout.gd` est le plan). Relancer `build.gd` écrase `village.tscn`.

## Carte générée
`mapgen/` fabrique la carte à partir d'une graine et de `MapGenSettings`. Même graine et mêmes réglages, même carte sur chaque PC.
- Modèles du calcul : `docs/mapgen/gen.js` (la page web) et `gen_strates.js` (carte compacte, strates, crêtes, passerelles).
- Pièces à remplacer par de vrais modèles, dans `decor/carte/` : `falaise_1` à `falaise_4` (8 m de large, 8 m de haut, 6 m de
  profondeur, origine au milieu, +z vers le vide), `rocher_1` à `rocher_3`. La passerelle (tronçon de 2 m le long de z) est dans `decor/batiments/`.
  Garder un `MeshInstance3D` et des `CollisionShape3D` dans la scène : la carte les reprend tels quels, étirés à la taille de l'à-pic.
- Maisons, taverne, église et mobilier de la place : `decor/batiments/` ; lieux de travail : `decor/batiments/lieux/`. Façade vers +z, sol à y = 0.
  La liste « lieu, scène » est en haut de `mapgen/map_sites.gd`. La carte mesure chaque modèle et aplanit le sol à sa taille ;
  une pièce qui doit déborder (roue du moulin) s'appelle `Deborde...`. `lanterne.tscn` contient sa lumière.
- Ils sont fabriqués par `tools/village/batiments.gd` puis `tools/mapgen_sites.gd` (relancer les écrase ; pour quelques lieux : `-- --only forge,prison`).
  Formes et couleurs : `tools/village/cottage_maker.gd`. Les anciens, dans `decor/maisons/` et `decor/lieux/`, ne servent plus qu'à `village.tscn`.
- Matières des bâtiments : `decor/batiments/matieres/`, refaites par `python3 tools/village/matieres.py`. Saleté au pied des murs, relief et couleur
  se règlent dans l'inspecteur (`bati.gdshader`).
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

## Végétation (en cours)
État des lieux, défauts et proposition : `docs/vegetation/INVENTAIRE.md`. À ouvrir puis F6 : `tools/flore/planche.tscn` (planche contact),
`tools/flore/mesure.tscn` (images par seconde dans quatre biomes).
Captures en jeu : `docs/vegetation/carte.png`, bâtiments : `docs/vegetation/maisons.png`.
Style visé : réaliste mais peint, à la Valve, vert éteint. À voir dans `tools/flore/ambiance.tscn` (ZQSD et souris ; 1 jour couvert, 2 soir, 3 nuit).
Herbes et sols des cinq milieux : `tools/flore/herbes.tscn`. L'herbe se couche au passage avec `decor/flore/grass_bend.gd` (`follow(personnage, rayon)`),
les sols se mélangent dans `decor/flore/sols.gdshader`.
Feuillus : `FloreMaker.broadleaf(hauteur, tronc nu, envergure, branches)` dans `tools/flore/flore_maker.gd`, avec de vrais rameaux au bout des branches.
Sur la carte, `tools/flore/fabrique.gd` fabrique les arbres (complet, `_moyen` de loin, `_loin` en silhouette), leurs matières dans
`decor/flore/` ; `mapgen/map_grass.gd` sème l'herbe de chaque milieu à 46 m autour du joueur, inclinée selon la pente.
Touffes : `decor/flore/duvet/`, dessinées par `python3 tools/flore/duvet.py`, mises en forme (tailles et couleurs en tête) par `tools/flore/duvet_maker.gd`.
Les anciennes, en brins fins, restent dans `decor/flore/herbes/` (`HERBS`, dans `map_grass.gd`). Lumière et brume : nœuds `Soleil` et `Ambiance` de `carte.tscn`.
Images refaites par `python3 tools/flore/ambiance.py` (couleurs et grosseur du pinceau en tête), photos citées dans `docs/vegetation/SOURCES.md`.
Premiers essais, pixelisés et écartés : `tools/flore/essais.tscn`.

## Décor
`Decorated`, sur le nœud `Carte`, habille n'importe quelle graine : coché dans `carte_decoree.tscn`, décoché dans `carte.tscn`. Captures : `docs/decor/`.
- `mapgen/map_decor.gd` pose tout. En tête du fichier : `SCENES` (la petite scène autour de chaque lieu), `YARDS` (les cours des maisons), `SQUARE` (la place),
  `SOWN` (combien de fougères, ronces, champignons, troncs couchés... par milieu). Rien sur les chemins ni devant les portes ; un objet sans place se décale, ou manque.
- Même décor sur chaque PC, il dépend de la graine. Les maisons de la place (`Decor1`, `Decor2`...) ne sont à personne.
- Objets à glisser dans une scène : `decor/objets/` (banc, table, linge, potager, barque...), faits par `tools/village/objets.gd`, formes dans `objets_maker.gd`.
- Plantes et bois mort : `decor/flore/sous_bois/`, faits par `tools/flore/sous_bois.gd` ; leurs images sont dessinées par `python3 tools/flore/sous_bois.py`.
  Relancer ces outils écrase les modèles.
- Contrôle : `godot --headless --path . --script res://tools/mapgen_check.gd -- --seeds 2096 --settings res://carte_decoree_reglages.tres --decorated`

## Rendu
`carte_rendu.tscn` s'ouvre sur un point de vue fixe. **F4** : look, moment ou heure, points de vue, « Jouer » pour revenir au menu, curseurs,
enregistrement, comparaison avant / après, mesure des images par seconde. Captures : `docs/rendu/`.
- Un look = un fichier de `rendu/looks/` (`Look` : la peinture ; quatre `Mood` : aube, jour, crépuscule, nuit). `WorldLight` fond d'un moment à l'autre selon l'heure.
  Quatre looks : A peint et brumeux, B PS2, C conte sombre, D peint en pixels (celui de départ).
- Pixels : « Pixels de texture par mètre » (la même taille sur tout le décor) et « Lignes d'image » (0 : toutes).
- Les shaders de `rendu/shaders/` remplacent ceux du décor le temps de la partie (`WorldMaterials`) : aucun fichier du décor n'est modifié, « Avant » remet tout.
- `SquareFires` : feu et torches de la place. Trois lanternes (ponton, mine, forêt) sont ajoutées par `LookViews`, pour juger la nuit.
- L'heure suit la partie (`DayClock`) : 8 h au départ, la nuit quand le chrono arrive à zéro. Elle se calcule du chrono de l'hôte, donc
  elle est la même chez tous. Bouger l'heure dans F4 la détache ; « L'heure suit la partie » la rattache. « Le temps passe » : un jour en 2 minutes.
- Le soir : à 17 h 24 (il reste environ 1 min 30), la cloche sonne six coups et des corbeaux s'envolent du clocher (`Belfry`). Puis le grand feu, les quatre
  torches et les lanternes s'allument l'un après l'autre. Le son est fabriqué par `python3 tools/village/cloche.py`.
- La fumée du charbonnier (`Smoke`) monte au-dessus de la forge et se voit par-dessus la forêt, de jour comme de nuit.
- « Nuit, réserve vide » (F4, `gloom` de `WorldLight`) assombrit toute la nuit. Aucune règle ne s'en sert : la réserve n'existe pas encore.
- Reste à faire : brouillard, sols, feuillages, eau, touche finale, puis niveaux de qualité.
- Test en ligne de l'heure : les commandes en tête de `tools/map_net_check.gd`, avec `carte_rendu.tscn` à la place de `carte.tscn`.

## Règles
- Rondes (`carte.tscn` seulement) : deux par villageois, tirées pour tout le village. Trois étapes chacune : aller au lieu indiqué,
  les mains vides, et maintenir F 8 s. La ronde d'un mort revient aux autres, là où elle en était. Toutes faites, les villageois gagnent ;
  si la nuit tombe avant (6 min, « day_length »), le loup gagne. Métiers et gestes : `game/patrol.gd` ; nombre et durée : nœud Round.
- Sept joueurs au plus : un loup et six villageois (`MAX_PLAYERS` dans `net/session.gd`).
- Loup : clic gauche pour frapper (1 PV). Il gagne s'il élimine les villageois.
- Villageois : 3 PV. Un objet lourd (bûche, marmite) lancé sur le loup l'assomme 6 s.
- Répit : un villageois touché ne peut pas être refrappé pendant 3 s et court plus vite que le loup. Il luit en bleu. Durée et vitesse : nœud Round.
- Capture : deux villageois maintiennent F 2 s près du loup assommé, dont un avec la corde en main.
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

## Commandes
ZQSD marcher, Maj courir, Z deux fois (garder appuyé) sprinter tant qu'il reste de l'endurance, Espace sauter, Ctrl s'accroupir ou glisser, E prendre ou lâcher, clic droit maintenu puis relâché lancer,
F corde, capture ou travail, Échap libère la souris.

## Réglages dans l'inspecteur
- `reglages.tres` (ou panneau F1) : marche, course, accélération, saut, lancer, vitesse du loup, assommage,
  freinage, glissade, escalade, saut mural, grosse chute, et la section « Mouvement secondaire »
  (raideur, frottement, gravité de la tête et des mains, case pour tout couper).
  En ligne, ceux de l'hôte s'appliquent à tous.
- `main.tscn`, nœud Round : durée, PV, attaque du loup, capture, départs.
- `bots/facile.tres`, `bots/normal.tres` : réaction, visée, vue des bots.
- `props/*.tscn` : lourd, attachable, masse, force de lancer. Les autres propriétés n'ont pas encore d'effet.

## Fonctionnement
- `player/player.gd` obéit à un `Intent`, rempli par `keyboard.gd` ou par `bots/bot.gd`.
- `player/moves.gd` : clôture, glissade, escalade, saut mural, réception ; `player/player_anim.gd` : l'AnimationTree.
- `player/gait_cycles.gd` mesure la foulée de chaque corps au chargement ; `player/body_motion.gd` garde les pieds
  posés à leur place et ajoute les ressorts de la tête et des mains ; `player/wall_grips.gd` : prises de l'escalade.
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
- `tools/shake_check.gd` : tremblements et sauts du corps, à la cadence d'un écran 144 Hz.
- `tools/work_check.gd` : chaque geste Mixamo, pour chaque corps.
- `tools/body_check.gd` : deux instances en ligne, même corps pour le même joueur sur chaque écran.
- `tools/map_net_check.gd` : trois instances de `carte.tscn` (sept avec `--guests=6`), chacun reçoit la carte de l'hôte et voit les mêmes rondes.
- `tools/round_check.gd` : trois instances en ligne. `tools/net_check.gd` : ses outils ;
  ses propres scénarios à deux visaient l'ancienne pièce.
