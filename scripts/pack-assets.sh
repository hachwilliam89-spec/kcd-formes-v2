#!/usr/bin/env bash
# Seules les musiques privées nécessitent un transfert séparé.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="${1:-kcd-assets.tgz}"
PATHS=()
for m in frontend-web/public/sounds/music_*.mp3; do
  [ -e "$m" ] && PATHS+=("sounds/$(basename "$m")")
done

if [ "${#PATHS[@]}" -eq 0 ]; then
  echo "Aucune musique privée à transférer." >&2
  exit 1
fi
tar -czf "$OUT" -C frontend-web/public "${PATHS[@]}"
echo "OK → $OUT ($(du -h "$OUT" | cut -f1))"
echo "Contenu : ${PATHS[*]}"
echo "Transfère-le sur le serveur puis lance scripts/unpack-assets.sh là-bas."
