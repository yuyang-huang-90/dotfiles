#! /bin/bash
#
# install-plugin.sh
# Copyright (C) 2025 sigefried <sigefriedhyy@gmail.com>
#
# Distributed under terms of the MIT license.

set -e

FONT_NAME="JetBrainsMono"
FONT_VERSION="3.0.2"
ZIP_URL="https://github.com/ryanoasis/nerd-fonts/releases/download/v$FONT_VERSION/$FONT_NAME.zip"
# Two steps, so a failed mktemp stops here instead of making TMP_DIR the current directory
TMP_DIR="$(mktemp -d)"
TMP_DIR="$(CDPATH= cd -- "$TMP_DIR" && pwd)"
trap 'rm -rf "$TMP_DIR"' EXIT
FONT_DIR="$HOME/.local/share/fonts"

cd "$TMP_DIR"

echo "Downloading $FONT_NAME Nerd Font..."
curl -fLO "$ZIP_URL"

echo "Unzipping font archive..."
unzip -q "$FONT_NAME.zip" -d "$TMP_DIR"

echo "Installing fonts to $FONT_DIR..."
mkdir -p "$FONT_DIR"
# Replace existing symlinks instead of writing through them
find . -name "*.ttf" -exec cp --remove-destination -t "$FONT_DIR" {} +

echo "Refreshing font cache..."
fc-cache -f -v > /dev/null

echo "$FONT_NAME Nerd Font installed successfully."
