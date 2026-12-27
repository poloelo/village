#!/bin/sh
# Sort le personnage seul en projet Godot prêt à ouvrir, sans le reste du jeu.
# sh tools/export_perso.sh DOSSIER_VIDE     (Git Bash sous Windows)
set -e
here=$(cd "$(dirname "$0")/.." && pwd)
out=${1:?donner un dossier de sortie}
if [ -e "$out" ] && [ -n "$(ls -A "$out")" ]; then echo "$out n'est pas vide"; exit 1; fi
mkdir -p "$out/game" "$out/net" "$out/props" "$out/solo" "$out/assets" "$out/tools"
cp -r "$here/player" "$out/"
cp -r "$here/assets/perso" "$out/assets/"
cp "$here"/game/settings.gd* "$out/game/"
cp "$here"/net/net_buffer.gd* "$out/net/"
cp "$here"/solo/course.gd* "$out/solo/"
cp "$here"/tools/perso_check.gd* "$here"/tools/import_cascadeur.gd* "$here"/tools/import_mixamo.gd* "$out/tools/"
cp "$here/reglages.tres" "$out/"
cp "$here/tools/perso_seul/prop.gd" "$out/props/"
cp "$here/tools/perso_seul/project.godot" "$here/tools/perso_seul/LISEZMOI.md" "$out/"
printf '.godot/\n' > "$out/.gitignore"
echo "Personnage seul : $out"
