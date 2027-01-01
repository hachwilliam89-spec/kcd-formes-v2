#!/usr/bin/env bash
# Prépare les ressources dont les tests Godot ont besoin, à partir du dépôt et du
# backend seulement : ni sprites sous licence, ni navigateur. Utilisé par la CI et
# après un clone ; pour jouer avec les vrais visuels, voir sync-godot-assets.sh.
#
# Prérequis : backend lancé ; autre adresse : API_URL=http://… (voir lib/catalog.mjs).
# Usage : ./scripts/preparer-tests-godot.sh   puis   node scripts/tester-godot.mjs
set -euo pipefail
cd "$(dirname "$0")/.."
./scripts/visual-export/copier-planches.sh
node scripts/visual-export/placement.mjs
