# Village : style visuel

La direction est donnée par Paul (ci-dessous). Le look D, « peint en pixels », choisi par Paul le 26 décembre 2026, la met en œuvre dans `carte_rendu.tscn`.
Cette fiche réunit ce que Paul a dit, ce que montre le prototype au 25 décembre 2026, et des pistes.
Ne pas présenter une piste comme une décision.

## Voulu par Paul

- **Animations :** à la WoW, cartoon, comme un dessin animé mature et adulte. Exagérées, mais pas enfantines.
- **Lieu :** un village forestier sombre, généré aléatoirement.
- **Réactions :** chaque geste a une réponse visible dans le monde (rebond, recul, étincelle, bruit), jamais un
  message « impossible ».

- **Monde (25 décembre 2026) :** un style années PS2, textures peintes à la main dans l'esprit de World of Warcraft période
  classique. L'ambiance de Dredge : un jour calme et coloré, une nuit inquiétante. Sombre mais joli, couleurs franches :
  pas tout en marron et vert terne, et pas trop sérieux.
- **Lumière :** elle protège, mais elle révèle. La nuit fait peur et reste lisible : on voit les lanternes, le feu de la
  place, et les silhouettes qui passent devant. La portée d'une lanterne est claire à l'écran : c'est une règle du jeu.
- **Pixels (25 décembre 2026) :** l'image et les textures elles-mêmes sont en pixels, « un bon entre-deux, pas trop dégueu et
  pas trop réaliste ». Aimés : les arbres en pixels, l'eau et son écume en pixels, animées.
- **Herbe :** duveteuse, en touffes pleines, posée dans le sens de la pente. Pas de brins effilochés ni de plans visibles.
- **Lisibilité :** un personnage se lit à 30 m le jour, et en silhouette devant une lumière la nuit.
- **Avant cela, sur la végétation et les maisons :** Team Fortress modernisé, réaliste mais peint, jamais « lollipop ».

## Ce qui existe

| Élément | Aspect actuel |
|---|---|
| Corps des joueurs (`perso_meshy.glb`) | Un seul pour l'instant : un homme maigre et chauve, stylisé, surfaces lisses, texture peinte. Environ 10 900 triangles, 1,80 m. En caleçon : pas encore de vêtements. |
| Loup (`perso.glb`) | Ancien villageois low poly, 1 256 triangles, texture pixel de 256 × 256, filtre au plus proche, teinté en rouge. Pas encore de vrai modèle de loup. |
| Décor (`main.tscn`) | Formes simples en couleurs unies, plein jour, ciel bleu. Décor de test, pas une direction artistique. |
| Village et forêt (`village.tscn`) | Maisons, arbres et textures de `decor/`. |
| Carte générée (`carte.tscn`) | Terrain, falaises, forêt, passerelles, bâtiments ; roches du mont provisoires. |
| Carte décorée (`carte_decoree.tscn`) | La même, habillée : sous-bois, objets de village. |
| Essais de rendu (`carte_rendu.tscn`) | Look D (peint en pixels), choisi ; trois autres pour comparer. L'heure suit la partie ; cloche, torches et fumée le soir. Panneau F4. |
| Objets (`props/`) | Formes simples en couleurs unies. |
| Interface | Texte blanc à contour sombre, presque rien à l'écran. |

Le corps des joueurs et le loup n'ont donc pas le même style. Celui des joueurs est le plus récent : s'aligner sur lui
pour un nouveau personnage, sauf demande contraire de Paul.

## En attendant une charte

- Silhouettes exagérées et lisibles de loin ; poses franches, avec anticipation et suivi du geste.
- Un objet qu'on peut prendre se distingue du décor par son volume et une couleur un peu plus claire.
- 1 unité = 1 m, personnage d'environ 1,80 m, face avant vers +Z.
- Pour un test de gameplay, des formes simples suffisent : ne pas produire de décor final sans demande.

## Pistes plus anciennes, non validées

- **Juillet 2024 (Villaj) :** coloré, un peu Disney, beaucoup de feuillage, proportions non réalistes, très peu d'éléments
  à l'écran.
- **Mars 2026 (Village Noir) :** dark fantasy médiévale européenne, entre cartoon et réalisme. Proportions légèrement
  exagérées, couleurs désaturées le jour, fort contraste entre feu et ombre la nuit. Références : Darkest Dungeon,
  The Forest, Fable. Le son porte la tension de la nuit : feu, vent, branches, hurlements lointains.

## À décider par Paul

- [ ] Le loup, qui reste en pixel art low poly à côté d'un monde peint
- [ ] La charte du jeu « Royaume » (low poly rétro, textures pixel, couleurs terreuses) s'applique-t-elle ici ?
      Tant que Paul n'a pas répondu : non.
