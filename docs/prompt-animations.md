# Prompt pour Claude Code sur le PC : animations et transitions du perso

À coller dans Claude Code, ouvert dans le dossier du jeu, avec Cascadeur lancé.

```text
BUT : revoir les animations de déplacement de perso_meshy avec le MCP de Cascadeur, et ajouter celles qui manquent aux transitions. Style : poids et exagération à la World of Warcraft, réactif comme Zelda, adulte, pas enfantin.

AVANT DE COMMENCER
- git status. Si j'ai du travail non commité, dis-le-moi et attends. Sinon : git fetch, puis git switch claude/perso (le nouveau contrôleur y est).
- Lis CLAUDE.md, assets/perso/ANIMATIONS.md, docs/style-visuel.md et l'en-tête de tools/import_cascadeur.gd.
- Liste ce que le MCP de Cascadeur sait vraiment faire (ouvrir, poser une clé, changer l'interpolation, AutoPhysics, exporter en FBX). S'il manque une action, dis laquelle et donne-moi le geste à faire à la main. N'invente pas de résultat.
- Mes fichiers sont dans Bureau/projet village, surtout « animation refreshed ». Ne modifie jamais un original : travaille sur une copie nommée _v2.

CE QUE LE CODE FAIT DÉJÀ : ne le mets pas dans les clips
Pieds collés au sol et posés sur les pentes, buste penché au départ, au freinage et en virage, genoux qui plient à la réception, tête qui annonce le virage, retard des mains et de la tête.
Donc : clips sur place, bassin sans avance, pas d'inclinaison de virage, pas de grosse flexion de réception (8 cm sont déjà ajoutés par le code).

ÉTAPE 1 : REGARDER, SANS RIEN CHANGER
Lance player/essai.tscn (F6) et ouvre chaque clip dans Cascadeur. Pour Idle, LookIdle, Walk, JogForward, RunForward, RunStop, Jump, Fall et Land, dis-moi en une ligne : ce qui va, ce qui cloche, garder ou reprendre. Vérifie le bassin (monte et descend, passe au-dessus du pied d'appui), l'opposition épaules/bassin, le retard des bras et la raideur des mains. Compare aussi la dernière pose de chaque clip à la première du suivant.
Déjà vu en jeu, image par image :
- Jump : bras tendus vers le ciel et pieds joints, même en pleine course. C'est le pire défaut.
- Fall : bras tendus devant, comme un zombie.
- Réception en courant : aucun clip, il passe d'un coup de Fall à la course.
- RunStop : il finit jambes très écartées, puis rejoint Idle d'un bloc.
Arrête-toi ici et attends mon accord.

ÉTAPE 2 : LES CLIPS, UN PAR UN, DANS CET ORDRE
1. RunJumpLeft : saut en courant, appui sur le pied gauche, genou droit qui monte, bras opposés aux jambes. 0,30 s. L'impulsion est à l'image 0 : aucune préparation, le jeu décolle dès l'appui.
2. RunJumpRight : le même en miroir.
3. RunFall : en l'air après un saut en courant, jambes en ciseaux, bras écartés pour l'équilibre. Boucle.
4. RunLand : reprise de course sur un pied, 0,20 s, dernière pose = une pose de JogForward.
5. Jump (sur place) : bras à hauteur d'épaule au plus, une épaule en avance sur l'autre.
6. Fall : coudes pliés, bras sur les côtés, jambes décalées, petit mouvement. Boucle.
7. RunStop : garder le dérapage, mais finir sur la première pose d'Idle.
8. Seulement si on en est d'accord après l'étape 1 : Walk, JogForward ou RunForward. Garde le pied gauche posé au début de la boucle.
Méthode : poses clés d'abord, puis interpolation, puis AutoPhysics léger, sans changer la durée. Montre-moi une image des poses clés avant de finir chaque clip.
Import : tools/import_cascadeur.gd, avec le même --repos que les clips déjà faits. Après chaque import, vérifie que les clips déjà dans cascadeur_meshy.res sont toujours là.

ÉTAPE 3 : LES BRANCHER
- Dans player/player_anim.gd et player/moves.gd : en sautant à plus de 2,5 m/s, jouer RunJumpLeft ou RunJumpRight selon le pied au sol, puis RunFall, puis RunLand. Sinon Jump, Fall, Land.
- Ajoute les nouveaux états à la FIN de PlayerAnim.STATES (leur numéro passe par le réseau), et ceux en l'air à AIRBORNE.
- Le loup n'a pas ces clips : il garde Jump et Fall.
- RunLand s'interrompt dès qu'on tourne ou qu'on ressaute. Aucune animation ne doit retarder une touche.
- Revois ensuite les durées de fondu (FADE, QUICK_FADE, STOP_FADE) à l'œil, au ralenti x0,25.

VÉRIFIER
- godot --headless --fixed-fps 60 --path . res://player/essai.tscn -- --check
- puis --part=mouvements, ressenti, virages, marche, fidele, et tremble avec --fixed-fps 144.
Ne change pas un seuil de test pour le faire passer : dis-moi ce qui dépasse et pourquoi.
Mets à jour ANIMATIONS.md. Un commit par clip validé, sur claude/perso. Ne touche pas à main.
À la fin de chaque clip : dis-moi quoi essayer en jeu, et attends mon avis.
```
