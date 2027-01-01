#!/bin/bash
set -eu
# Scène témoin de la refonte en 2D HD. Copie les planches originales du web, sans
# serveur ni export, puis ouvre la scène.
racine="$(cd "$(dirname "$0")/.." && pwd)"
for groupe in bestiary fortifications duchies hud; do
  mkdir -p "$racine/client-godot/assets/$groupe"
  cp "$racine/frontend-web/public/$groupe/"*.png "$racine/client-godot/assets/$groupe/"
done
for groupe in bestiary fortifications; do
  cp "$racine/frontend-web/components/game/$groupe.json" "$racine/client-godot/assets/$groupe/"
done
exec /bin/bash "$racine/scripts/lib/essai-godot.sh" TemoinHd
