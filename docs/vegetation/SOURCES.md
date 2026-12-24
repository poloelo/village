# Photos utilisées pour la végétation et les bâtiments

Toutes libres de droits (CC0 1.0, domaine public) : usage commercial permis, sans obligation de citer.
Licence du site : <https://docs.ambientcg.com/license/>. Texte : <https://creativecommons.org/publicdomain/zero/1.0/deed.fr>.

| Photo | Site | Licence | Sert à |
| --- | --- | --- | --- |
| [LeafSet016](https://ambientcg.com/view?id=LeafSet016), feuilles de chêne | ambientCG | CC0 1.0 | `ambiance/rameau_chene`, `ambiance/feuilles_chene`, `essais/feuilles_photo_*` |
| [LeafSet019](https://ambientcg.com/view?id=LeafSet019), rameaux de conifère | ambientCG | CC0 1.0 | `ambiance/branche_sapin` |
| [Bark001](https://ambientcg.com/view?id=Bark001), écorce crevassée | ambientCG | CC0 1.0 | `ambiance/ecorce_chene`, `essais/ecorce_photo_*` |
| [Bark014](https://ambientcg.com/view?id=Bark014), écorce de sapin | ambientCG | CC0 1.0 | `ambiance/ecorce_sapin` |
| [Ground037](https://ambientcg.com/view?id=Ground037), terre moussue | ambientCG | CC0 1.0 | `ambiance/sol_mousse`, `ambiance/sols` |
| [Ground023](https://ambientcg.com/view?id=Ground023), feuilles mortes | ambientCG | CC0 1.0 | `ambiance/sol_feuilles`, `ambiance/sols` |
| [Grass004](https://ambientcg.com/view?id=Grass004), herbe rase | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Grass003](https://ambientcg.com/view?id=Grass003), herbe rase | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Ground042](https://ambientcg.com/view?id=Ground042), terre et feuilles mortes | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Ground038](https://ambientcg.com/view?id=Ground038), terre et brindilles | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Ground083](https://ambientcg.com/view?id=Ground083), terre moussue | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Ground024](https://ambientcg.com/view?id=Ground024), mousse et terre | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Ground020](https://ambientcg.com/view?id=Ground020), terre de forêt | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Ground049C](https://ambientcg.com/view?id=Ground049C), sable et gravier | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Gravel022](https://ambientcg.com/view?id=Gravel022), gravier | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Rocks023](https://ambientcg.com/view?id=Rocks023), galets | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Ground050](https://ambientcg.com/view?id=Ground050), boue et flaques | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Ground051](https://ambientcg.com/view?id=Ground051), boue | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Ground029](https://ambientcg.com/view?id=Ground029), boue sèche | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Bark009](https://ambientcg.com/view?id=Bark009), écorce de bouleau | ambientCG | CC0 1.0 | `ambiance/ecorce_bouleau` |
| [Rock023](https://ambientcg.com/view?id=Rock023), roche | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Rock051](https://ambientcg.com/view?id=Rock051), roche | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Rock058](https://ambientcg.com/view?id=Rock058), roche | ambientCG | CC0 1.0 | `ambiance/sols` |
| [Plaster007](https://ambientcg.com/view?id=Plaster007), enduit | ambientCG | CC0 1.0 | `batiments/matieres/enduit` |
| [Wood049](https://ambientcg.com/view?id=Wood049), bois veiné | ambientCG | CC0 1.0 | `batiments/matieres/bois` |
| [Bricks075A](https://ambientcg.com/view?id=Bricks075A), mur de pierres | ambientCG | CC0 1.0 | `batiments/matieres/pierre` |
| [ThatchedRoof001A](https://ambientcg.com/view?id=ThatchedRoof001A), chaume | ambientCG | CC0 1.0 | `batiments/matieres/chaume` |
| [RoofingTiles003](https://ambientcg.com/view?id=RoofingTiles003), ardoises | ambientCG | CC0 1.0 | `batiments/matieres/tuile` |
| [Fabric030](https://ambientcg.com/view?id=Fabric030), toile | ambientCG | CC0 1.0 | `batiments/matieres/toile` |
| [Foliage001](https://ambientcg.com/view?id=Foliage001), brins d'herbe | ambientCG | CC0 1.0 | `essais/herbe_photo_*` |
| [Foliage002](https://ambientcg.com/view?id=Foliage002), épis | ambientCG | CC0 1.0 | `essais/herbe_photo_*` |

- Les originaux ne sont pas dans le dépôt : les scripts les téléchargent dans `sources/flore/` et refont les images.
- `tools/flore/ambiance.py` fait `decor/flore/ambiance/` : la photo est repeinte en grandes touches, puis désaturée. Les herbes et les fleurs sont dessinées sans photo.
- `tools/flore/sous_bois.py` fait `decor/flore/sous_bois/*.png` (fougère, ronce, lierre, fleurs) : dessinés sans photo, puis passés au même pinceau.
- `tools/village/matieres.py` fait `decor/batiments/matieres/` : même peinture, rendue grise ; la couleur vient des sommets.
- `tools/flore/textures.py` fait `decor/flore/essais/` : premier essai, pixelisé et très coloré, écarté.
