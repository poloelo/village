# village : test d'objets physiques à deux

Projet séparé de « royaume ». But : vérifier que des objets physiques sont fluides et amusants à deux en ligne.

## Essayer seul, sur un PC
Dans Godot : Débogage > Personnaliser les instances > 2 instances, puis F5.
Une fenêtre clique « Héberger », l'autre « Rejoindre » (adresse 127.0.0.1).
La latence simulée se choisit dans le menu de l'hôte, avant d'héberger ; elle s'applique dans les deux sens.

## Essayer à deux PC
Même réseau local : l'invité entre l'adresse IP locale de l'hôte. Par Internet : l'hôte ouvre le port UDP 24567.

## Commandes
ZQSD marcher, Maj courir, Espace sauter, E prendre ou lâcher, clic droit maintenu puis relâché lancer,
F corde (la prendre, puis F sur deux objets attachables ; F mains libres pour détacher), Échap libère la souris.

## Réglages
Ouvrir une scène de `props/` : lourd, tranchant, inflammable, bruyant, attachable, masse, force de lancer.
Seuls « lourd » et « attachable » ont un effet pour l'instant.

## Fonctionnement
- `net/session.gd` : connexion, demandes de l'invité, décisions de l'hôte, latence simulée.
- `net/net_buffer.gd` : affichage lissé, 100 ms derrière l'état reçu.
- `props/prop.gd` : script unique des objets ; l'invité anticipe seulement ce qu'il porte ou lance.
- `tools/net_check.gd` : test automatique à deux instances (commandes en tête du fichier).
