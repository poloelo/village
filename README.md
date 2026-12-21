# village : poursuite loup contre villageois

Prototype séparé de « royaume ». But : savoir si une poursuite à trois en ligne est amusante.

## Essayer seul, sur un PC
Dans Godot : Débogage > Personnaliser les instances > 3 instances, puis F5.
Une fenêtre clique « Héberger », les autres « Rejoindre » (adresse 127.0.0.1).
L'hôte choisit le loup, puis « Lancer la manche ». On ne peut pas rejoindre pendant une manche.
La latence simulée se choisit dans le menu de l'hôte, avant d'héberger ; elle s'applique dans les deux sens.

## Essayer à plusieurs PC
Même réseau local : les invités entrent l'adresse IP locale de l'hôte. Par Internet : l'hôte ouvre le port UDP 24567.

## Règles
- Loup : clic gauche pour frapper (1 PV). Il gagne s'il élimine les villageois.
- Villageois : 3 PV. Un objet lourd (bûche, marmite) lancé sur le loup l'assomme 4 s.
- Capture : les deux villageois maintiennent F 2 s près du loup assommé, dont un avec la corde en main.
- Les villageois gagnent aussi s'il en reste un après 2 min 30.

## Commandes
ZQSD marcher, Maj courir, Espace sauter, E prendre ou lâcher, clic droit maintenu puis relâché lancer,
F corde ou capture, Échap libère la souris.

## Réglages dans l'inspecteur
- `main.tscn`, nœud Round : durée, PV, vitesse et attaque du loup, assommage, capture, départs.
- `player/player.tscn` : marche, course, saut, ralentissement par un objet lourd.
- `props/*.tscn` : lourd, attachable, masse, force de lancer. Les autres propriétés n'ont pas encore d'effet.

## Fonctionnement
- `game/round.gd` : règles, décidées par l'hôte et diffusées à tous ; `game/round_hud.gd` : affichage.
- `net/session.gd` : connexion, demandes des invités, latence simulée ; `net/net_buffer.gd` : affichage lissé.
- `props/prop.gd` : script unique des objets ; l'invité anticipe ce qu'il prend, porte, pousse ou lance.
- `tools/round_check.gd` : test automatique à trois instances. `tools/net_check.gd` : ses outils ;
  ses propres scénarios à deux visaient l'ancienne pièce.
