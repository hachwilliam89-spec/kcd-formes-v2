#!/bin/bash
# Finder ne transmet pas nécessairement les chemins Homebrew au nouvel éditeur.
set -eu
cd "$(dirname "$0")/../client-godot"
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
if [[ ! -f addons/godot_mcp/plugin.cfg ]]; then
    echo "Extension locale absente. Voir docs/CLIENT_GODOT.md §7." >&2
    exit 1
fi
if command -v brew >/dev/null; then
    export PATH="$PATH:$(brew --prefix coreutils)/libexec/gnubin"
fi
if ! command -v timeout >/dev/null; then
    echo "Installer GNU timeout avec brew install coreutils pour les tests MCP." >&2
fi
exec godot --editor --path "$PWD"
