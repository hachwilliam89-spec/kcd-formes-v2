#!/usr/bin/env bash
# Ignorer les anciens dossiers graphiques, même dans une archive historique.
set -euo pipefail
cd "$(dirname "$0")/.."
archive="${1:-kcd-assets.tgz}"
tar -tzf "$archive" | grep -E '^sounds/music_[a-zA-Z0-9_-]+[.]mp3$' |
  tar -xzf "$archive" -C frontend-web/public -T -
