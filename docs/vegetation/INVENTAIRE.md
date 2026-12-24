# Végétation : état des lieux

Mesuré sur `carte.tscn` (graine 52) et `village.tscn`, avant toute nouvelle plante. Planche : `planche_avant.png`.

- Refaire la planche : ouvrir `tools/flore/planche.tscn`, F6 (1 à 6 : changer de rangée).
- Refaire les mesures : `godot --headless --path . --script res://tools/flore/inventaire.gd -- --out DOSSIER`
- Images par seconde : ouvrir `tools/flore/mesure.tscn`, F6. Résultat à l'écran et dans `user://mesure.txt`.

## Tout ce qui existe

Hauteur hors sol, avant agrandissement : la carte agrandit les arbres de 0,95 à 1,4 en forêt claire, de 1,45 à 1,95 en forêt profonde
(encore 1,15 de plus pour les feuillus).

| Nom | Fichier | Triangles | Hauteur | Matières (texture) | Posés sur la carte | Posés dans `village.tscn` |
| --- | --- | --- | --- | --- | --- | --- |
| `bouleau_1` | `decor/arbres/bouleau_1.res` | 270 | 8,2 m | `ecorce_bouleau` (paille.png), `feuilles_bouleau` (feuilles_bouleau.png) | 74 | 60 |
| `bouleau_2` | `decor/arbres/bouleau_2.res` | 270 | 8,7 m | `ecorce_bouleau` (paille.png), `feuilles_bouleau` (feuilles_bouleau.png) | 63 | 54 |
| `bouleau_3` | `decor/arbres/bouleau_3.res` | 270 | 7,5 m | `ecorce_bouleau` (paille.png), `feuilles_bouleau` (feuilles_bouleau.png) | 51 | 56 |
| `buisson_1` | `decor/arbres/buisson_1.res` | 32 | 1,3 m | `feuilles_chene` (feuilles_chene.png) | 145 | 150 |
| `buisson_2` | `decor/arbres/buisson_2.res` | 32 | 1,5 m | `feuilles_chene` (feuilles_chene.png) | 160 | 65 |
| `chene_1` | `decor/arbres/chene_1.res` | 362 | 6,5 m | `ecorce` (paille.png), `feuilles_chene` (feuilles_chene.png) | 128 | 106 |
| `chene_2` | `decor/arbres/chene_2.res` | 362 | 7,3 m | `ecorce` (paille.png), `feuilles_chene` (feuilles_chene.png) | 109 | 108 |
| `chene_3` | `decor/arbres/chene_3.res` | 412 | 6,0 m | `ecorce` (paille.png), `feuilles_chene` (feuilles_chene.png) | 119 | 93 |
| `chene_4` | `decor/arbres/chene_4.res` | 412 | 6,4 m | `ecorce` (paille.png), `feuilles_chene` (feuilles_chene.png) | 119 | 105 |
| `sapin_1` | `decor/arbres/sapin_1.res` | 728 | 8,1 m | `ecorce` (paille.png), `feuilles_sapin` (branche_sapin.png) | 439 | 88 |
| `sapin_2` | `decor/arbres/sapin_2.res` | 976 | 10,5 m | `ecorce` (paille.png), `feuilles_sapin` (branche_sapin.png) | 380 | 93 |
| `sapin_3` | `decor/arbres/sapin_3.res` | 784 | 8,4 m | `ecorce` (paille.png), `feuilles_sapin` (branche_sapin.png) | 395 | 92 |
| `sapin_4` | `decor/arbres/sapin_4.res` | 784 | 8,4 m | `ecorce` (paille.png), `feuilles_sapin` (branche_sapin.png) | 403 | 93 |
| `bouleau_loin` | `decor/carte/bouleau_loin.res` | 77 | 7,7 m | `loin` | 188 | 0 |
| `chene_loin` | `decor/carte/chene_loin.res` | 77 | 6,2 m | `loin` | 467 | 0 |
| `falaise_1` | `decor/carte/falaise_1.tscn` | 154 | 3,8 m | `roche` | 27 | 0 |
| `falaise_2` | `decor/carte/falaise_2.tscn` | 146 | 4,6 m | `roche` | 27 | 0 |
| `falaise_3` | `decor/carte/falaise_3.tscn` | 152 | 4,4 m | `roche` | 22 | 0 |
| `falaise_4` | `decor/carte/falaise_4.tscn` | 152 | 4,4 m | `roche` | 27 | 0 |
| `rocher_1` | `decor/carte/rocher_1.tscn` | 44 | 1,3 m | `roche` | 16 | 0 |
| `rocher_2` | `decor/carte/rocher_2.tscn` | 22 | 1,2 m | `roche` | 17 | 0 |
| `rocher_3` | `decor/carte/rocher_3.tscn` | 44 | 1,2 m | `roche` | 25 | 0 |
| `sapin_loin` | `decor/carte/sapin_loin.res` | 50 | 8,9 m | `loin` | 5 922 | 0 |
| `epis` | `decor/epis.res` | 6 | 0,9 m | `ble` (ble.png) | 639 | 806 |
| `touffe` | `decor/touffe.res` | 6 | 0,4 m | `herbe` (herbe.png) | 3 141 | 7 398 |

Aucune plante n'a été importée d'un logiciel 3D : `tools/village/tree_maker.gd` les fabrique, `tools/village/textures.gd` peint les images,
`tools/mapgen_assets.gd` fait les roches et les silhouettes. Tout est utilisé, rien ne traîne.

**Végétation noyée dans des lieux** (formes simples, couleur unie) : roseaux dans `etang.tscn`, souches et grumes dans `coupe.tscn`,
billot et tas de bois dans `lisiere.tscn` ; `noyeraie.tscn` reprend les chênes.

**`decor/lots/`** : 152 fichiers, les plantes déjà réparties de `village.tscn`. La carte générée ne s'en sert pas.

### Textures

| Image | Taille | Couleurs | Sert à |
| --- | --- | --- | --- |
| `feuilles_chene.png` | 64 px | 5 | chênes et buissons |
| `feuilles_bouleau.png` | 64 px | 5 | bouleaux |
| `branche_sapin.png` | 64 px | 6 | sapins |
| `herbe.png` | 32 px | 4 | touffe |
| `ble.png` | 32 px | 4 | épis |
| `paille.png` | 32 px, gris | 4 | toits de chaume, et toutes les écorces |
| `grain.png` | 32 px, gris | 3 | murs et bois des bâtiments |
| `sol.png` | 1280 px | 33 | sol peint de `village.tscn` seulement |

Le sol, les falaises et les rochers de la carte générée n'ont **aucune texture** : une couleur par biome et un bruit calculé (`terrain.gdshader`, `roche.gdshader`).

## Ce qui ne va pas

1. **Variantes trop proches.** Les 4 chênes ont la même silhouette, les 4 sapins aussi (`sapin_1`, `sapin_3`, `sapin_4` se confondent), les 3 bouleaux aussi,
   les 2 buissons aussi. Même recette, seul le hasard change. `rocher_1` et `rocher_3` sont presque jumeaux.
2. **Écorce : la texture de la paille des toits**, teintée en brun. Pas d'UV sur les troncs.
3. **Grain inégal.** 34 pixels par mètre sur les sapins, 44 sur les chênes, 56 sur les bouleaux, 72 sur l'herbe, avant agrandissement.
   Un sapin de forêt profonde descend à 20 : ses pixels sont quatre fois plus gros que ceux de l'herbe à son pied.
4. **Sapins à étages réguliers**, comme une arête de poisson, et tronc droit. Le bas des branches forme un plafond plat vu d'en dessous.
5. **Feuillages des chênes et bouleaux** : quelques cartes dépassent de profil et font des lames.
6. **Silhouettes de loin** en facettes lisses et unies : le changement à 75 m se voit, le sapin change de forme.
7. **Couleurs** : tout tire vers le même vert moyen. La forêt profonde n'est qu'un vert assombri, sans bleu ni violet.
8. **Très peu de verdure.** 3 141 touffes pour 55 000 m², soit une pour 17 m². La plus haute herbe fait 60 cm. En forêt profonde, le sol est nu.
9. **Le marais et la rivière n'ont aucune plante à eux** ; les roseaux de l'étang sont neuf bâtons.

Ce qui est sain : aucune normale nulle, aucun triangle plat, normales des feuillages en boule (bon éclairage), vent, tri par morceaux de 40 m.

## Réglages

- `generate_lods` : le piège ne touche **aucune plante aujourd'hui**, puisqu'aucune n'est importée ; aucune n'a de LOD. Les deux seuls modèles
  importés sont des personnages (`perso.glb`, `perso_meshy.glb`), avec `generate_lods=true`. Toute plante importée plus tard devra être à `false`.
- Images : sans perte, avec mipmaps. `preserve_alpha_test_coverage` est à `false` partout : à activer, sinon le feuillage maigrit de loin
  (le shader compense à la main).
- Filtre `nearest` avec mipmaps et alpha scissor : déjà en place dans `feuillage.gdshader`.
- **Alpha to coverage** : absent, et sans effet tant que l'anticrénelage MSAA est coupé. Il l'est (aucun réglage de rendu dans `project.godot`).
  Il faudra au moins MSAA 2x, dont le coût est à mesurer.

## Proposition

| Garder | Refaire | Ajouter |
| --- | --- | --- |
| Le placement par graine et par morceau, le vent, l'éclairage en boule | Les sapins : 4 silhouettes, 8 à 18 m | Hautes herbes, herbe de prairie, fleurs |
| Le blé, repeint avec la nouvelle palette | Les feuillus : chêne, hêtre, bouleau, arbre mort | Fougères, ronces, lierre, champignons |
| Les formes des falaises et des rochers | Écorces (une par essence), buissons | Souches, troncs couchés, feuilles mortes, mousse |
| `village.tscn` et ses `lots`, intacts | Silhouettes de loin, tirées des nouveaux arbres | Roseaux, joncs, nénuphars, galets |
| | Roches : une texture peinte et de la mousse | Textures de sol : prairie, sous-bois, forêt profonde, berge, marais |

- Une seule finesse de pixel pour toute la végétation : **64 pixels par mètre** à l'échelle finale.
- Les nouvelles plantes vont dans un nouveau dossier, `decor/flore/`. Les anciens fichiers restent : `village.tscn` s'en sert encore.
