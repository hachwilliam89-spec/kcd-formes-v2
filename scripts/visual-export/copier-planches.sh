#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
for groupe in bestiary fortifications duchies hud; do
  mkdir -p "client-godot/assets/$groupe"
  cp "frontend-web/public/$groupe/"*.png "client-godot/assets/$groupe/"
done
cp frontend-web/public/ui-pixel/crests.png frontend-web/public/ui-pixel/btn-crimson*.png client-godot/assets/hud/
for groupe in bestiary fortifications; do
  cp "frontend-web/components/game/$groupe.json" "client-godot/assets/$groupe/"
done
cp frontend-web/public/home/duches.png client-godot/assets/hud/
# Illustration peinte, montrée en vignette : compressée avec une perte invisible, elle pèse
# quatre fois moins dans le jeu. Godot complète ce fichier à l'import.
printf '%s\n' '[remap]' 'importer="texture"' '[params]' 'compress/mode=1' 'compress/lossy_quality=0.9' \
  > client-godot/assets/hud/duches.png.import
mkdir -p client-godot/assets/accueil
cp frontend-web/public/home/{war-seasons,pennant,sword}.png \
  frontend-web/public/brand/logo.webp \
  frontend-web/public/ui-pixel/{frame-screen,icons,divider-ornate,panel-slate,btn-slate}.png \
  client-godot/assets/accueil/
mkdir -p client-godot/assets/bilan_solo
cp frontend-web/public/home/{tresor,fort,atelier}.png client-godot/assets/bilan_solo/
node scripts/visual-export/cinematique.mjs
cp frontend-web/app/fonts/Alegreya.woff2 client-godot/assets/hud/
# Grenze vient de la compilation Next, vérifiée sur le site en production.
for css in frontend-web/.next/static/chunks/*.css; do
  [[ -f "$css" ]] || continue
  fichier=$(grep -oE "font-family:Grenze;[^}]+woff2[^}]+unicode-range:U\+\?\?" "$css" | grep -oE '[a-zA-Z0-9.-]+\.woff2' | head -1 || true)
  if [[ -n "$fichier" ]]; then
    cp "frontend-web/.next/static/media/$fichier" client-godot/assets/hud/Grenze.woff2
  fi
done
