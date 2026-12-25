# Village

Loup-garou 3D multijoueur sous **Godot 4.8** (GDScript, Forward+, Jolt). Projet de Paul : lui répondre en français, simplement.

Le jeu visé : 6 à 10 joueurs, parties de 30 à 40 minutes, en phases jour, nuit et vote. On travaille, on ment, on se poursuit
la nuit et on enferme les suspects. Les loups gagnent quand ils sont aussi nombreux que les villageois encore en vie.

Le dépôt contient aujourd'hui un **prototype plus petit** : une poursuite en ligne à trois, un loup contre deux villageois, avec
bots. Il n'a pas encore les phases jour et vote, les métiers, la prison ni les PNJ.

## Quoi lire, et quand

- `docs/gameplay.md` : avant de toucher à une règle, un rôle, un objet ou un lieu.
- `docs/style-visuel.md` : avant de toucher à un modèle, une animation, un décor, une lumière ou l'interface.
- `README.md` : règles et commandes du prototype, réglages, rôle de chaque script.
- `assets/perso/ANIMATIONS.md` : clips, durées, vitesses. Le lire avant de toucher aux personnages.

Si ces fiches se contredisent : ce que dit Paul maintenant, puis `docs/gameplay.md`. Le README décrit le prototype, pas le jeu final.

## Design : décidé ou pas

- Dans `docs/gameplay.md`, seules les listes « Voulu par Paul » et ce que le texte lui attribue sont décidés. Le reste est une proposition.
- Si une tâche dépend d'une proposition ou d'une question de « À décider », demander à Paul avant de coder la règle.
- Principes voulus : amusant, intuitif, réactif, sans tâches répétitives. Tout objet se prend, se lâche, se lance et se détourne.
  Un refus se montre par la physique (rebond, bruit, étincelle), jamais par un message « impossible ».
- « Villaj » et « Village Noir » sont d'anciens noms de ce jeu. « Royaume » (`kingdoms`) et « TD Royale » (`tw_royale`) sont
  d'autres jeux : ne rien en reprendre sans demande.

## Règles du code

- L'hôte décide de tout : objets, coups, capture, fin de manche. L'invité envoie une demande et anticipe seulement l'affichage.
  Chaque joueur simule son propre déplacement.
- Une nouvelle action passe par `Intent` : clavier et bots la remplissent, `Player` la lit. Les bots ne trichent pas.
- `simulated` = calculé sur cette machine ; `is_me` = ma caméra et mon écran. Ne pas les confondre.
- Un réglage de jeu se met dans `game/settings.gd` (avec sa ligne dans `SLIDERS`), pas en dur : il apparaît alors dans le panneau F1
  et part de l'hôte vers les invités.
- Un nouvel objet est une scène dans `props/` avec `prop.gd`, placée sous `Props` dans `main.tscn`, avec la place des mains dans `poignets`. `tranchant`, `inflammable` et
  `bruyant` n'ont pas encore d'effet.
- Couches physiques : 1 décor, 2 objets lourds, 3 joueurs, 4 objets légers.
- GDScript typé, noms du code surtout en anglais, commentaires et textes affichés en français. Garder les scripts courts.
- Versionner les fichiers `.uid` et `.import`, jamais `.godot/`.
- Une règle, une commande ou un clip change : mettre à jour le README ou `ANIMATIONS.md` dans le même commit.

## Tester

Remplacer `godot` par le chemin de Godot 4.8 s'il n'est pas dans le PATH, et `DOSSIER` par un dossier existant hors du dépôt.
Après un clone, lancer d'abord `godot --headless --path . --import`.

```
godot --headless --fixed-fps 60 --path . -- --part=solo --check=DOSSIER
godot --headless --fixed-fps 60 --path . -- --part=mouvements --check=DOSSIER
godot --headless --fixed-fps 60 --path . -- --part=ressenti --minutes=1 --check=DOSSIER
godot --headless --fixed-fps 60 --path . -- --solo=4 --part=bots --rounds=2 --check=DOSSIER
```

- Les trois premiers finissent par `TOUT EST BON` ou `ÉCHECS` ; celui des bots affiche le score de chaque manche.
- Mouvement touché : `mouvements` et `ressenti`. Règles ou bots : `solo` et `bots`.
- Animation ou pieds touchés : aussi `virages`, `marche`, `visee`, `gestes`, et `tremble` avec `--fixed-fps 144`.
- Carte générée touchée : `tools/mapgen_check.gd`.
- Réseau touché : `tools/body_check.gd` (deux instances) et `tools/round_check.gd` (trois). Commandes en tête de fichier.
- Les tests ne disent pas si c'est amusant : finir par ce que Paul doit essayer avec F5, et dans quelle situation.
