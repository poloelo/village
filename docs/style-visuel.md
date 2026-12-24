# Village : style visuel

Il n'existe pas encore de charte validée pour ce jeu. Cette fiche réunit ce que Paul a dit, ce que montre
le prototype au 23 décembre 2026, et des pistes. Ne pas présenter une piste comme une décision.

## Voulu par Paul

- **Animations :** à la WoW, cartoon, comme un dessin animé mature et adulte. Exagérées, mais pas enfantines.
- **Lieu :** un village forestier sombre, généré aléatoirement.
- **Réactions :** chaque geste a une réponse visible dans le monde (rebond, recul, étincelle, bruit), jamais un
  message « impossible ».

## Ce qui existe

| Élément | Aspect actuel |
|---|---|
| Corps des joueurs (`perso_meshy.glb`) | Un seul pour l'instant : un homme maigre et chauve, stylisé, surfaces lisses, texture peinte. Environ 13 300 triangles, 1,80 m. Bouche qui s'ouvre, dents et 7 expressions. En caleçon : pas encore de vêtements. |
| Loup (`perso.glb`) | Ancien villageois low poly, 1 256 triangles, texture pixel de 256 × 256, filtre au plus proche, teinté en rouge. Pas encore de vrai modèle de loup. |
| Décor (`main.tscn`) | Formes simples en couleurs unies, plein jour, ciel bleu. Décor de test, pas une direction artistique. |
| Village et forêt (`village.tscn`) | Maisons, arbres et textures de `decor/`. |
| Carte générée (`carte.tscn`) | En cours : terrain, falaises, forêt, passerelles ; roches provisoires, pas de bâtiments. |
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

- [ ] Ambiance : tendue et flippante, ou chaotique et drôle ?
- [ ] Rendu : textures peintes et lisses comme le corps des joueurs, ou pixel art low poly comme le loup actuel ?
- [ ] Couleurs du jour et de la nuit
- [ ] La charte du jeu « Royaume » (low poly rétro, textures pixel, couleurs terreuses) s'applique-t-elle ici ?
      Tant que Paul n'a pas répondu : non.
