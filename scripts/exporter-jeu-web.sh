#!/usr/bin/env bash
# Exporte la version web de Godot et la range dans docker/jeu/export, d'où l'image
# `jeu` la sert sous /jouer/. Lancé par godot-ci.yml à chaque PR et avant chaque déploiement.
#
# Prérequis : ./scripts/sync-godot-assets.sh, Godot et ses modèles d'export web.
set -euo pipefail
cd "$(dirname "$0")/.."
# Sans ces fichiers, Godot exporte quand même le jeu, avec des formes colorées.
node scripts/visual-export/verifier.mjs
for police in Alegreya Grenze; do
  [ -f "client-godot/assets/hud/$police.woff2" ] || { echo "Police $police absente : compiler frontend-web, puis relancer la synchronisation." >&2; exit 1; }
done

sortie=client-godot/build/web
rm -rf "$sortie" && mkdir -p "$sortie"
touch client-godot/build/.gdignore
godot --headless --path client-godot --import
journal=$(mktemp)
godot --headless --path client-godot --export-release Web build/web/index.html 2>&1 | tee "$journal"
# Godot peut terminer avec succès après une erreur d'export.
if grep -qE '(SCRIPT ERROR|ERROR):' "$journal"; then echo "Export en erreur." >&2; exit 1; fi
rm -f "$journal"
for fichier in index.html index.js index.wasm index.pck; do
  [ -s "$sortie/$fichier" ] || { echo "Fichier absent de l'export : $fichier" >&2; exit 1; }
done

# Images de l'écran d'attente (web/page.html), affichées avant le téléchargement du jeu.
cp frontend-web/public/brand/logo.webp frontend-web/public/home/war-seasons.png \
  client-godot/ui/home/panorama/{chateau,rochers}.webp "$sortie/"
# Compressés une fois ici : le faire à chaque visite occuperait le processeur du serveur.
gzip -9 --keep "$sortie"/index.{html,js,wasm,pck}
rm -rf docker/jeu/export && mkdir -p docker/jeu/export
cp -R "$sortie/." docker/jeu/export/
du -h docker/jeu/export/index.{wasm,pck}{,.gz}
