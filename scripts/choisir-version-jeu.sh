#!/usr/bin/env bash
# Choisit le jeu ouvert sur ordinateur, « godot » ou « phaser ». À lancer sur le serveur ;
# le workflow « Version du jeu » le fait depuis GitHub.
set -euo pipefail
cd "$(dirname "$0")/.."
version="${1:-}"
case "$version" in
  godot|phaser) ;;
  *) echo "Usage : $0 godot|phaser" >&2; exit 1 ;;
esac
[ -f .env ] || { echo "Fichier .env absent." >&2; exit 1; }

# Réécriture du contenu, et non du fichier : ses droits d'accès sont conservés.
autres_reglages=$(sed '/^JEU_ORDINATEUR=/d' .env)
printf '%s\nJEU_ORDINATEUR=%s\n' "$autres_reglages" "$version" > .env
docker compose -f docker-compose.prod.yml --env-file .env up -d --no-deps --no-build frontend
echo "Jeu sur ordinateur : $version"
