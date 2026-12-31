#!/usr/bin/env bash
# Prépare les visuels du client Godot à partir du jeu web (source unique).
#
# 1. Copie les sprites sous licence utilisés par le combat (frontend-web/public/sprites,
#    alimenté par le bundle kcd-assets.tgz) dans client-godot/assets/sprites/, et les
#    sons (frontend-web/public/sounds) dans client-godot/assets/sounds/.
# 2. Exporte, depuis le VRAI GameScene web, le sol et le décor de chaque carte
#    (scripts/visual-export) dans client-godot/assets/baked/, plus la vague du banc
#    de charge (même générateur que scripts/perf-bench) pour l'écran « Banc de perf ».
# Tout est dans client-godot/assets/, ignoré par git — comme côté web, ces fichiers
# ne sont jamais versionnés. Sans eux, le client tourne avec des formes colorées.
#
# Prérequis (une fois) : cd frontend-web && npm ci ; cd scripts/visual-export && npm install ;
# Google Chrome installé (ou BENCH_CHROME=/chemin/vers/chrome).
# À chaque fois : backend lancé (docker compose up -d), qui sert la disposition des
# cartes ; autre adresse : API_URL=http://… ./scripts/sync-godot-assets.sh
# Usage : ./scripts/sync-godot-assets.sh   puis   godot --headless --path client-godot --import
set -euo pipefail
cd "$(dirname "$0")/.."

SRC="frontend-web/public/sprites"
DST="client-godot/assets/sprites"

if [ ! -d "$SRC" ]; then
  echo "Assets introuvables dans $SRC : lance d'abord ./scripts/unpack-assets.sh (bundle kcd-assets.tgz)." >&2
  exit 1
fi

# Les planches et leurs métadonnées doivent évoluer ensemble.
./scripts/visual-export/copier-planches.sh
rm -rf "$DST"
mkdir -p "$DST/enemies" "$DST/towers" "$DST/effects" "$DST/projectiles" "$DST/ui"
cp "$SRC"/enemies/*.png "$DST/enemies/"
for t in ARCHER BALLISTA CATAPULT; do
  cp "$SRC/towers/${t}_base.png" "$SRC/towers/${t}_weapon.png" "$DST/towers/"
done
cp "$SRC/towers/MAGE_sheet.png" "$SRC/towers/WALL.png" "$DST/towers/"
cp "$SRC"/effects/*.png "$DST/effects/"
cp "$SRC"/projectiles/*.png "$DST/projectiles/"
# Icônes du bandeau, du classement et du bilan solo (mêmes que le web).
for icone in gold heart trophy defeat star_gold; do
  cp "$SRC/ui/icon_$icone.png" "$DST/ui/"
done
echo "Sprites copiés dans $DST ($(find "$DST" -name '*.png' | wc -l | tr -d ' ') fichiers)."

# Bruitages et musiques (mêmes fichiers que le web, voir autoload/Sound.gd).
rm -rf client-godot/assets/sounds
mkdir -p client-godot/assets/sounds
cp frontend-web/public/sounds/*.mp3 client-godot/assets/sounds/
echo "Sons copiés dans client-godot/assets/sounds ($(ls client-godot/assets/sounds | wc -l | tr -d ' ') fichiers)."

if [ ! -d scripts/visual-export/node_modules ] || [ ! -d frontend-web/node_modules ]; then
  echo "Export du décor ignoré : lance d'abord 'cd frontend-web && npm ci' et 'cd scripts/visual-export && npm install'." >&2
  exit 0
fi
(cd scripts/visual-export && node export.mjs && node export.mjs --bench --maps desert)
node scripts/visual-export/verifier.mjs
echo "Étape suivante : godot --headless --path client-godot --import"
