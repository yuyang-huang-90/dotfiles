#!/bin/bash

set -e

SCRIPT_DIR="$(CDPATH= cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

source "$SCRIPT_DIR/../lib/symlink.sh"

# Stage all four files before replacing any live symlink targets.
tmp="$(mktemp -d "$SCRIPT_DIR/.generated.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

for editor in vscode cursor; do
    jq -es 'if length == 2 and all(type == "object") then .[0] * .[1]
            else error("expected two settings objects") end' \
        "$SCRIPT_DIR/settings.shared.json" "$SCRIPT_DIR/settings.$editor.json" \
        > "$tmp/settings.$editor.generated.json"

    jq -es 'if length == 2 and all(type == "array") then .[0] + .[1]
            else error("expected two keybinding arrays") end' \
        "$SCRIPT_DIR/keybindings.shared.json" "$SCRIPT_DIR/keybindings.$editor.json" \
        > "$tmp/keybindings.$editor.generated.json"
done
mv "$tmp"/*.generated.json "$SCRIPT_DIR/"

# Symlink generated configs
mkdir -p ~/.config/Code/User
link_config "$SCRIPT_DIR/settings.vscode.generated.json" ~/.config/Code/User/settings.json
link_config "$SCRIPT_DIR/keybindings.vscode.generated.json" ~/.config/Code/User/keybindings.json

if [[ -n "${SSH_CONNECTION:-}" && -d ~/.cursor-server/data/Machine ]]; then
    link_config "$SCRIPT_DIR/settings.cursor.generated.json" ~/.cursor-server/data/Machine/settings.json
    echo "Cursor remote settings linked. Keybindings must be linked on the Cursor client."
else
    mkdir -p ~/.config/Cursor/User
    link_config "$SCRIPT_DIR/settings.cursor.generated.json" ~/.config/Cursor/User/settings.json
    link_config "$SCRIPT_DIR/keybindings.cursor.generated.json" ~/.config/Cursor/User/keybindings.json
fi

echo "Done! Generated configs and installed applicable symlinks."
