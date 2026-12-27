# Personnage 3D prêt à reprendre (Godot 4.8)

Ouvrir `project.godot`, puis F5 : le terrain d'essai, avec pentes, escalier, clôtures, murs et toits. F1 : tous les réglages en direct.

## Le mettre dans un autre jeu
1. Copier dans le projet, aux mêmes chemins : `player/`, `assets/perso/`, `game/`, `net/`, `props/`, `solo/` et `reglages.tres`.
2. Glisser `player/player.tscn` dans un niveau et cocher `Alone` dans l'inspecteur. Il se joue tout de suite.
3. Dans les paramètres du projet : moteur Jolt et `physics_interpolation` activée. Le décor est sur la couche physique 1.

## Changer
- **Le ressenti** : F1 dans le terrain d'essai, puis « Enregistrer ». Tout est dans `reglages.tres`.
- **Les touches** : `player/keyboard.gd`. Il ne fait que remplir un `Intent` ; une manette ou une IA peut le remplir à sa place.
- **Le corps** : une autre scène dans `Player.BODIES`. Il lui faut les mêmes noms d'os et les mêmes noms de clips (`assets/perso/ANIMATIONS.md`).
- **Une animation** : `tools/import_cascadeur.gd` pour un clip fait dans Cascadeur, `tools/import_mixamo.gd` pour Mixamo. Commandes en tête de fichier.
- **La poussière** : `player/step_dust.gd`. Pour des bruits de pas, écouter les signaux `stepped` et `landed` de `anim.motion`.

Vérifier après un changement : `godot --headless --fixed-fps 60 --path . res://player/essai.tscn -- --check`

Avant de vendre un jeu avec : vérifier la licence de chaque clip (les `Mocap*` viennent d'une capture à part, voir leur source).
