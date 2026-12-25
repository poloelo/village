> Copie du document « Village : gameplay » (21 décembre 2026), vérifiée le 23 décembre : https://claude.ai/artifact/TiSBL1qirpzeLV1Ha3QPRH
> C’est la référence du design. Seul « Voulu par Paul » est décidé ; tout ce qui est marqué « proposition » reste à valider.

# Village : gameplay

Dec 21, 2026 · @Paul

## Le jeu en bref

Village est un loup-garou 3D multijoueur où l’on vit vraiment la partie : on travaille, on ment, on se poursuit la nuit et on enferme les suspects.

### Voulu par Paul

- Un jeu fun et interactif, avec de l’action et des moments compétitifs, sans tâches répétitives
- 6 à 10 joueurs, sous Godot, dans un village forestier sombre généré aléatoirement
- Des parties de 30 à 40 minutes, en trois phases : jour, nuit, vote
- Un camp donné au départ, loup-garou ou villageois, et la victoire de son camp comme objectif principal
- Deux ou trois ressources au maximum, dont le bois contre le froid et la nourriture pour les PV
- Environ trois métiers par ressource, avec des outils différents
- Des rôles amusants en plus, mais pas pour tout le monde
- Des rôles d’influence, comme une nomination de roi ou de duc
- Des villageois PNJ, que les loups peuvent manger et que les joueurs peuvent rallier pour le vote
- Un rôle solo que les joueurs peuvent autoriser : réunir trois artefacts pour gagner contre tous
- Du troc, des braseros à alimenter et que les loups peuvent saboter
- Une prison où le vote envoie un joueur, qu’un autre loup peut libérer

* Un monde réactif où tout se teste : prendre, lâcher, lancer et détourner les objets
* Plusieurs formes de skill : mouvement, adresse, gestion, observation
* Des loups qui chassent, piègent et prévoient ; des villageois qui repèrent et travaillent
* La victoire des loups quand ils sont aussi nombreux que les villageois encore en vie

Tout ce qui est marqué « Proposition » dans la suite vient de Claude et reste à valider.

## Une manche

Chaque phase prépare la suivante : le jour fournit les moyens, la nuit crée les indices, le vote remplit la prison. Les durées et le principe des phases viennent de Paul ; le détail des actions est une proposition.

| Phase | Durée | Villageois | Loups |
| --- | --- | --- | --- |
| Jour | 4 min | Travailler, troquer, couper du bois, rendre service aux PNJ | Faire semblant de travailler, saboter, repérer une cible |
| Nuit | 2 min 30 | Garder le feu, surveiller la prison, sauver un joueur attaqué | Chasser, éteindre les feux, libérer un allié |
| Vote | 2 min | Accuser, se défendre, utiliser ses soutiens | Détourner les soupçons |

Une manche dure 8 min 30. Proposition : cinq manches au maximum, soit environ 42 minutes, pour garder le côté épopée voulu par Paul.

## Ressources et métiers

Deux ressources suffisent : le bois tient le village au chaud, la nourriture donne des PV. Les ressources viennent de Paul ; les effets et les métiers ci-dessous sont des propositions.

- **Bois :** la réserve commune se vide chaque soir. S’il en manque, tout le monde a froid et court moins vite cette nuit-là.
- **Nourriture :** un joueur nourri a 3 PV, un joueur affamé en a 2.

| Métier | Ressource | Moment d’action | Outil pour la nuit | Coup tordu d’un loup |
| --- | --- | --- | --- | --- |
| Chasseur | Nourriture | Traquer un cerf, esquiver un sanglier | Couteau | Une flèche « perdue » |
| Fermier | Nourriture | Rattraper des poules échappées | Fourche | Ouvrir l’enclos |
| Cuisinier | Nourriture | Servir la soupe avant la nuit | Repas qui rend 1 PV | Empoisonner la marmite |
| Bûcheron | Bois | Abattre un arbre sans écraser personne | Hache | Faire tomber l’arbre sur quelqu’un |
| Charpentier | Bois | Réparer avant la tombée de la nuit | Barricade | Laisser une planche fragile |
| Facteur d’arcs | Bois | Tester ses armes au tir à la cible | Arc et torches | Livrer un arc qui casse |

Un métier se prend en ramassant son outil et peut changer chaque jour. Il ne dit donc rien du camp du joueur. Contre la répétition, une tâche dure moins d’une minute et peut mal tourner.

## PNJ et victoire

Les PNJ donnent des proies aux loups sans éliminer un joueur chaque nuit. Leur présence est voulue par Paul ; les règles suivantes sont des propositions.

- Le village compte toujours 12 habitants, et les PNJ complètent : 6 PNJ à 6 joueurs, 4 à 8 joueurs, 2 à 10 joueurs.
- Chaque PNJ mangé affaiblit le village : il produisait un peu de bois ou de nourriture.
- Trois PNJ influents, l’aubergiste, le prêtre et la doyenne, ont une voix au vote. Ils soutiennent le joueur qui les a le plus aidés.
- Manger un PNJ influent supprime sa voix, mais laisse plus d’indices.

### Conditions de victoire

- **Village :** tous les loups sont morts ou exilés, ou le village tient jusqu’à la fin de la cinquième manche.
- **Loups :** ils sont aussi nombreux que les villageois encore en vie, joueurs et PNJ compris.

Avec 2 loups et 10 villageois, les loups doivent faire disparaître 8 habitants en cinq nuits. À une victime par loup et par nuit, ils ont droit à deux échecs, et chaque innocent exilé par le vote les aide.

## Rôles

Le camp est donné au départ, le rôle se découvre en jouant. Un loup peut aussi obtenir un rôle : l’avoir ne prouve donc pas qu’on est innocent. La liste est une proposition, et chaque rôle peut être activé ou non avant la partie.

| Rôle | Comment on l’obtient | Ce qu’il permet |
| --- | --- | --- |
| Sorcière | Trouver le grimoire au cimetière | Une potion qui soigne, une qui empoisonne |
| Voyante | Aider le prêtre deux fois | Connaître le camp d’un joueur, une fois par partie |
| Geôlier | Récupérer la clé de la prison | Interroger le détenu en privé, ouvrir sans bruit |
| Duc | Être nommé par les PNJ influents au deuxième jour | Une voix double, mais tout le monde le sait |

### Rôle solo : le Profanateur

Il gagne seul contre tous s’il réunit trois artefacts, puis termine un rituel d’une minute au cimetière.

- Chaque artefact pris laisse un signe visible, comme des corbeaux au-dessus du lieu.
- Le rituel sonne la cloche : loups et villageois peuvent venir l’arrêter.
- S’il est enfermé, ses artefacts retournent sur la carte.
- Il est désactivé par défaut et conseillé à partir de 8 joueurs.

### Inspirations

- [Les Loups-Garous de Thiercelieux](https://fr.vikidia.org/wiki/Les_Loups-garous_de_Thiercelieux) : Sorcière, Voyante, Capitaine et Joueur de Flûte, un solitaire
- [Town of Salem](https://gamersdecide.com/articles/town-of-salem-roles) : un geôlier, un maire et un bouffon qui gagne s’il est exécuté
- [Dread Hunger](https://www.unrealengine.com/en-US/developer-interviews/dread-hunger-combines-survival-horror-with-asymmetrical-multiplayer) : survie et traîtres dans la même partie

En France, [l’idée d’un mécanisme n’est pas protégeable](https://www.eurojuris.fr/user_/articles/droit-creations-ludiques-regles-jeu-10323.htm), mais les textes et les images le sont. Village doit donc avoir son nom, ses textes et ses visuels propres. Ce point est à faire vérifier avant une sortie commerciale.

## La prison

La prison remplace l’élimination immédiate et donne à chaque nuit un lieu à attaquer ou à défendre.

### Proposition de règles

1. Le joueur désigné par le vote est enfermé, sans que son camp soit révélé.
2. Il reste en cellule pendant le jour et la nuit qui suivent. Il peut parler à ceux qui s’approchent.
3. La nuit, un autre joueur peut forcer la serrure en 10 secondes. Le bruit s’entend dans tout le village.
4. S’il est libéré, il redevient jouable, mais tout le village sait qu’il s’est échappé.
5. S’il est encore en cellule au vote suivant, il est exilé et son camp est révélé.

N’importe qui peut forcer la serrure, pas seulement un loup. Sinon, une évasion prouverait que le prisonnier est un loup, et le bluff disparaîtrait.

### Cas à prévoir

- **Dernier loup enfermé :** personne ne peut l’aider. Proposition : il a droit à une seule tentative d’évasion en solo, plus lente et tout aussi bruyante.
- **Prisonnier qui s’ennuie :** depuis sa cellule, il voit une partie de la place et peut négocier son aide ou ses informations.
- **Village qui campe devant la prison :** les braseros et les autres joueurs restent alors sans défense.

## Objets et physique

Tout objet se prend, se lâche, se lance et peut servir à autre chose que son métier. Le principe vient de Paul ; les règles et les exemples sont des propositions.

Quelques propriétés communes suffisent à créer beaucoup de situations :

- **Lourd :** assomme si on le lance, ralentit si on le porte
- **Tranchant :** blesse, coupe les cordes
- **Inflammable :** prend feu et éclaire, mais disparaît
- **Bruyant :** attire l’attention quand il tombe
- **Attachable :** se relie à une corde

| Objet | Usage normal | Usage détourné | Risque |
| --- | --- | --- | --- |
| Faux | Récolter le blé | Frapper large et repousser un loup | Lente, touche aussi les alliés |
| Bûche | Alimenter le feu | La lancer ou la faire rouler dans une pente | Bois perdu pour la réserve |
| Corde | Attacher une charge | Faire trébucher, ligoter un loup assommé | Un loup peut s’en servir aussi |
| Marmite | Cuire la soupe | Casque, ou alarme quand elle tombe | On ne voit presque plus rien |
| Poule | Donner des œufs | La lancer pour distraire, l’entendre paniquer près d’un loup | Elle trahit aussi ta cachette |
| Lanterne | S’éclairer | La jeter sur de la paille pour créer un mur de feu | Le feu se propage |

### Le monde répond toujours

Principe voulu par Paul : le jeu doit être amusant, intuitif et réactif. Chaque geste a une réponse visible dans le monde, et le jeu n’affiche jamais « impossible ». Une pelle qui ne peut pas creuser rebondit sur la pierre avec une étincelle ; une corde lancée devient un lasso.

Proposition de règles :

- **Trois gestes pour tout :** prendre ou lâcher (E), utiliser l’objet tenu (clic gauche), lancer (clic droit maintenu). Chaque objet donne son propre sens à ces trois gestes.
- **Des surfaces qui réagissent :** terre, pierre, bois, paille, eau. Un même outil fait un effet différent sur chacune.
- **Une prise souple :** l’objet tenu suit la main avec du retard. Il balance, cogne les murs et peut toucher quelqu’un. Plus il est lourd, plus il traîne.
- **Un refus physique plutôt qu’un message :** rebond, recul, bruit, étincelle.

| Objet | Utiliser | Lancer | Intérêt dans une partie |
| --- | --- | --- | --- |
| Corde | Attacher deux objets | Lasso : la cible est ralentie et doit se débattre | Capturer le loup, ramener un objet, piéger un innocent |
| Pelle | Creuser un trou dans la terre, le reboucher | Projectile lourd | Piège la nuit, cacher une preuve ; rebondit sur la pierre |
| Seau | Se remplit à l’eau, puis se verse | Trempe ce qu’il touche | Éteindre un feu, mouiller le bois pour saboter |
| Planche | Barricader une porte, faire un pont | Projectile qui fait tomber | Se protéger la nuit, raccourci vers les toits |
| Poule | La porter | Vole un peu, atterrit doucement | Panique quand un loup transformé approche : alarme vivante |
| Torche | Éclairer, repousser le loup | Tombe et reste allumée | Plus tard : met le feu à la paille |
| Sac de farine | Le crever pour répandre la farine | Nuage blanc à l’impact | Révèle les traces de pas et marque celui qui passe |
| Échelle | La poser contre un mur | Trop lourde | Accès aux toits pour tous, même chargé |
| Piège à mâchoires | Le poser, le désarmer | Se referme sur ce qu’il touche | Immobilise 5 s, que ce soit un loup ou un villageois |
| Cloche à main | Sonner l’alerte | Sonne en tombant | Appeler à l’aide, mais révèle sa position |

## Jouer villageois

Le villageois a un but par phase : préparer le jour, survivre la nuit, convaincre au vote. Le détail est une proposition.

| Moment | But | Ce qu’il fait | Skill |
| --- | --- | --- | --- |
| Début du jour | Comprendre la nuit | Suivre des traces, comparer les alibis, examiner un corps | Observation |
| Jour | Remplir les réserves | Travailler, troquer, tenter une mission risquée | Adresse et gestion |
| Fin du jour | Préparer sa défense | Placer des objets, tendre une corde, choisir où dormir | Anticipation |
| Nuit | Tenir et repérer | Garder le feu, fuir, assommer, sauver un allié | Mouvement |
| Vote | Faire enfermer un loup | Montrer ses preuves, utiliser ses soutiens | Persuasion |

### Face au loup

1. **Éviter :** se cacher, éteindre sa lumière, marcher sans bruit.
2. **Fuir :** sauter une clôture, glisser sous une charrette, fermer une porte derrière soi.
3. **Ralentir :** renverser une étagère, lancer un objet, utiliser le feu.
4. **Capturer :** assommer le loup, puis le ligoter à deux avant qu’il se relève. Il redevient humain et part en prison.

Seul, on peut donc s’échapper, mais pas battre un loup. La capture est l’exploit de la partie, et les loups peuvent encore attaquer la prison.

### Lieux et missions à skill

- **Toits du village :** un parcours rapide, avec un risque de chute bruyante
- **Rivière :** des rochers glissants, un raccourci vers la forêt
- **Vieille mine :** du matériel rare, mais il fait noir et une seule lampe éclaire
- **Sanglier :** à piéger à plusieurs, pour nourrir tout le village une nuit

## Jouer loup

Le loup prépare sa chasse le jour et l’exécute la nuit. Le détail est une proposition.

- **Le jour, prévoir :** repérer qui dort où, affaiblir une porte, déplacer un objet utile, se créer un alibi.
- **La nuit, chasser :** suivre les odeurs et les bruits, isoler une proie, la rabattre vers l’autre loup.
- **Tendre des pièges :** imiter un appel à l’aide, lâcher les poules pour faire sortir quelqu’un, couper un pont.
- **Avant l’aube, effacer :** cacher le corps, laver le sang, remettre les objets en place.

Transformé, le loup ne peut pas utiliser d’outils. Il est fort, mais il doit reprendre forme humaine pour manipuler une corde ou une serrure, et risque alors d’être reconnu.

## Action

L’action vient surtout de la nuit, la compétition surtout du jour. Tout ce qui suit est une proposition.

### La nuit, des poursuites

- Le loup se transforme : il est plus rapide, mais bruyant et reconnaissable comme loup.
- Chaque attaque retire 1 PV et laisse la victime s’échapper. Un allié a donc le temps d’intervenir.
- Le villageois peut fuir, repousser le loup avec une torche, poser un piège ou sonner la cloche.
- Un loup touché garde une trace jusqu’au matin, comme une brûlure à cacher ou à expliquer.

### Le jour, des défis

- Bras de fer à la taverne, chasse au cerf en forêt, concours de tir à l’atelier
- Le gagnant obtient un objet rare ou le soutien d’un PNJ au vote
- Un loup peut gagner aussi, mais il s’expose aux regards

## Carte et lieux d’intérêt

Un lieu mérite sa place s’il sert le jour, la nuit et aux loups. La place, la forêt, les maisons, l’église et le cimetière viennent de Paul, comme la prison ; les autres lieux et les usages sont des propositions.

| Lieu | Le jour | La nuit | Pour un loup |
| --- | --- | --- | --- |
| Place et brasero | Troc, vote, réserve de bois | Zone éclairée à défendre | Voler ou mouiller le bois |
| Prison | Interroger le détenu | Garder ou forcer la cellule | Libérer un allié |
| Forêt | Bois et chasse | Très dangereuse | Se transformer sans témoin |
| Atelier | Barricades, arcs, torches | Fermé, mais on peut y voler | Livrer un objet défectueux |
| Ferme | Récolte et poules | Isolée, avec des PNJ à protéger | Ouvrir l’enclos, manger un PNJ |
| Taverne | Soupe, défis, services aux PNJ | Refuge bruyant | Empoisonner la marmite |
| Église et cimetière | Soigner, examiner un corps, chercher le grimoire | Cloche d’alarme | Couper la corde de la cloche |
| Maisons | Stocker ses objets | Se barricader | Fouiller ou cacher une preuve |

### Règles de génération proposées

- Tous les lieux existent à chaque partie ; seuls leur position et les chemins changent.
- La place reste au centre et la forêt entoure le village.
- La prison est visible depuis la place, avec un accès arrière plus discret.
- Chaque lieu a au moins deux sorties, pour éviter les poursuites sans issue.
- On traverse le village en 30 à 40 secondes, pour se croiser souvent.

## Tensions et questions à trancher

### Ce qui peut se contredire

- **Beaucoup de possibilités et peu de contenu :** six métiers, quatre rôles et des PNJ font déjà un gros jeu. Chaque ajout demande des animations et des sons.
- **Action et bluff :** si le loup gagne tous ses combats, la discussion ne sert plus. S’il est trop faible, la nuit ne fait plus peur.
- **PNJ trop faciles à manger :** les loups pourraient ignorer les joueurs. Les PNJ doivent donc rester groupés près du feu et crier quand ils sont attaqués.
- **Influence trop forte :** un duc soutenu par trois PNJ pèserait cinq voix. Proposition : un joueur ne dépasse jamais trois voix.

* **Physique en ligne :** synchroniser des objets lancés entre 6 à 10 joueurs est la partie technique la plus risquée. Il faut la tester avant tout le reste, avec peu d’objets actifs à la fois.

### À décider

- [ ] Ambiance : tendue et flippante, ou chaotique et drôle ?
- [ ] Fin de partie : le village gagne-t-il s’il tient cinq manches ?
- [ ] Prison : exil au vote suivant, ou détention sans limite ?
- [ ] Évasion : ouverte à tous, ou réservée aux loups ?
- [ ] Rôles : découverts en jouant, ou donnés au départ ?
- [ ] Métier : pris sur place avec son outil, choisi, ou tiré au sort ?

## Premier prototype proposé

Le premier test doit répondre à une question : est-ce drôle d’enfermer quelqu’un, puis de se battre pour sa cellule ?

Avant ce test, une étape plus petite vérifie la technique : deux joueurs en ligne, une pièce, et cinq objets à prendre, lancer et attacher (bûche, corde, marmite, lanterne, poule).

- **Carte :** fixe, en formes simples, avec la place, la prison, la forêt et l’atelier
- **Joueurs :** 6, dont 2 loups, et 6 PNJ très simples
- **Métiers :** bûcheron et chasseur, soit un par ressource
- **Actions :** couper du bois, chasser, alimenter le feu, attaquer, voter, forcer la cellule
- **Plus tard :** génération aléatoire, autres métiers, rôles, influence et Profanateur

Le prototype est réussi si les joueurs veulent relancer une partie sans qu’on le leur propose.
