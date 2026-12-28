#!/bin/bash
#
# install-low-end.sh
# Minimal setup for low-end devices (Raspberry Pi 3B: 1GB RAM, 16GB SD).
#
# Bash + Starship only. No zsh, no zinit or plugins, no Neovim, no Node/fnm,
# no tree-sitter. Everything comes from apt except starship, which has no apt
# package and is installed as a pre-built binary. Nothing compiles.
# All shell configuration lives in a single ~/.bashrc.
#
# Copyright (C) 2026 sigefried <sigefriedhyy@gmail.com>
#
# Distributed under terms of the MIT license.
#

set -eo pipefail

if [ $# -ge 2 ]; then
  echo "Usage: $0 [TARGET_DIR]"
  exit 1
fi

TARGET_DIR=~
if [ $# -eq 1 ]; then
  TARGET_DIR=${1:?Target directory cannot be empty}
  echo "Target directory is ${TARGET_DIR}"
fi

if [[ "$(uname)" == "Darwin" ]]; then
  echo "Error: this script is for Linux only. Use lib/install-config.sh on Mac."
  exit 1
fi

echo "=========================================="
echo " Low-end install (bash + starship)"
echo "=========================================="

BASE="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
LOCAL_BIN="$HOME/.local/bin"
mkdir -p "$LOCAL_BIN"
export PATH="$LOCAL_BIN:$PATH"

# --------------------------------------------------------------------------
# Packages
# --------------------------------------------------------------------------
if ! command -v apt-get &> /dev/null; then
  echo "Error: apt not found. This script targets Debian/Raspberry Pi OS."
  exit 1
fi

# Install a package only if its command is missing; never abort the script
apt_need() {
  local cmd="$1" pkg="${2:-$1}"
  if command -v "$cmd" &> /dev/null; then
    echo "  $cmd: already installed"
    return 0
  fi
  echo "  $cmd: installing $pkg..."
  sudo apt-get install -y --no-install-recommends "$pkg" >/dev/null 2>&1 \
    || echo "  $cmd: apt could not install '$pkg' (not in this release?)"
}

echo ""
echo "Updating package lists..."
sudo apt-get update

echo "Installing packages..."
apt_need git
apt_need curl
apt_need vim
apt_need tmux
apt_need htop
apt_need unzip
apt_need rg     ripgrep
apt_need fdfind fd-find     # Debian binary is fdfind; .bashrc shims it to fd
apt_need batcat bat         # Debian binary is batcat; .bashrc shims it to bat
apt_need fzf
apt_need zoxide
apt_need eza

# bash-completion installs no binary of its own
if [ -f /usr/share/bash-completion/bash_completion ]; then
  echo "  bash-completion: already installed"
else
  echo "  bash-completion: installing..."
  sudo apt-get install -y --no-install-recommends bash-completion >/dev/null 2>&1 || true
fi

# starship has no apt package: pre-built binary, ~2MB
if command -v starship &> /dev/null; then
  echo "  starship: already installed"
else
  echo "  starship: installing..."
  curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b "$LOCAL_BIN" \
    || echo "  starship: install failed (.bashrc falls back to a plain prompt)"
fi

# --------------------------------------------------------------------------
# Config files
# --------------------------------------------------------------------------
source "$BASE/lib/symlink.sh"
mkdir -p "${TARGET_DIR}/.config"

echo ""
echo "Linking dotfiles..."
for file in .bashrc .gitconfig .tmux.conf; do
  [ -e "$BASE/$file" ] || continue
  link_config "$BASE/$file" "${TARGET_DIR}/$file"
  echo "  $file: linked"
done

if [ -e "$BASE/starship.toml" ]; then
  link_config "$BASE/starship.toml" "${TARGET_DIR}/.config/starship.toml"
  echo "  starship.toml: linked"
fi

# .gitconfig sets core.editor = nvim and there is no Neovim here, so point
# nvim at vim. A symlink (not a shell alias) so git and scripts find it too.
if ! command -v nvim &> /dev/null && command -v vim &> /dev/null; then
  ln -sfn "$(command -v vim)" "$LOCAL_BIN/nvim"
  echo "  nvim -> $(command -v vim)"
fi

# Login shells (ssh, tty) read .bash_profile or .profile, not .bashrc
if [ -f "${TARGET_DIR}/.bash_profile" ]; then
  PROFILE_FILE="${TARGET_DIR}/.bash_profile"
else
  PROFILE_FILE="${TARGET_DIR}/.profile"
fi
if ! grep -qs 'bashrc' "$PROFILE_FILE"; then
  echo "Making $(basename "$PROFILE_FILE") source ~/.bashrc..."
  printf '\n[ -n "$BASH_VERSION" ] && [ -f "$HOME/.bashrc" ] && . "$HOME/.bashrc"\n' >> "$PROFILE_FILE"
fi

if LOGIN_SHELL="$(getent passwd "$UID" 2>/dev/null | cut -d: -f7)" &&
   [ -n "$LOGIN_SHELL" ] && [ "${LOGIN_SHELL##*/}" != "bash" ]; then
  echo ""
  echo "Note: your login shell is $LOGIN_SHELL. Switch with:  chsh -s /bin/bash"
fi

echo ""
echo "=========================================="
echo " Done. Run:  exec bash -l"
echo "=========================================="
