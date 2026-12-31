#!/bin/bash
# Finder ne transmet pas nécessairement les chemins Homebrew au nouvel éditeur.
set -eu
cd "$(dirname "$0")/../client-godot"
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
if [[ ! -f addons/godot_mcp/plugin.cfg ]]; then
    echo "Extension locale absente. Voir docs/CLIENT_GODOT.md §7." >&2
    exit 1
fi
# Un éditeur qui a perdu la course au port reste ouvert sans serveur.
port=$(sed -n 's|^server/port=\([0-9][0-9]*\)$|\1|p' project.godot)
if [[ -z "$port" ]]; then
    echo "Port MCP absent de project.godot. Vérifier la configuration locale." >&2
    exit 1
fi
processus=$(ps -axww -o pid=,command=)
ecoute=$(lsof -nP -t -iTCP:"$port" -sTCP:LISTEN || true)
while read -r pid commande; do
    case "$commande" in
        godot\ *|Godot\ *|*/MacOS/Godot\ *|*/bin/godot\ *) ;;
        *) continue ;;
    esac
    [[ " $commande " == *" --editor "* || " $commande " == *" -e "* ]] || continue
    [[ " $commande " == *" --path $PWD "* || " $commande " == *" $PWD/project.godot "* ]] || continue
    if [[ "$ecoute" == "$pid" ]]; then
        echo "War Seasons est déjà ouvert et écoute sur le port $port."
        exit 0
    fi
    echo "War Seasons est déjà ouvert sans écoute MCP. Attendre la fin du démarrage ou enregistrer, fermer et relancer cet éditeur." >&2
    exit 1
done <<< "$processus"
if [[ -n "$ecoute" ]]; then
    echo "Le port MCP $port est déjà occupé. Aucun éditeur supplémentaire ouvert." >&2
    exit 1
fi
if command -v brew >/dev/null; then
    export PATH="$PATH:$(brew --prefix coreutils)/libexec/gnubin"
fi
if ! command -v timeout >/dev/null; then
    echo "Installer GNU timeout avec brew install coreutils pour les tests MCP." >&2
fi
exec godot --editor --path "$PWD"
