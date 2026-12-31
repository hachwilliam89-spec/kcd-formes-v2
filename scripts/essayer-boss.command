#!/bin/bash
set -eu

# Le Finder ne reprend pas toujours le PATH du terminal.
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
moteur="${GODOT:-godot}"
projet="$(cd "$(dirname "$0")/../client-godot" && pwd)"

# Un lancement direct ne découvre pas les nouvelles classes après un changement de branche.
"$moteur" --headless --path "$projet" --import
exec "$moteur" --path "$projet" res://game/bench/EssaiSiege.tscn
