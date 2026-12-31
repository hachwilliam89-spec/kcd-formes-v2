#!/usr/bin/env bash
# Seules les planches du jeu Phaser actuel sont synchronisées.
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/visual-export/copier-planches.sh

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
