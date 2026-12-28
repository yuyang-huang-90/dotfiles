#! /bin/bash
#
# install-plugin.sh
# Copyright (C) 2017 sigefried <sigefriedhyy@gmail.com>
#
# Distributed under terms of the MIT license.

set -eo pipefail

mkdir -p ~/bin

# Determine if sudo is needed
SUDO=""
if [ "$EUID" -ne 0 ]; then
  SUDO="sudo"
fi

# install fzf
if [ ! -e ~/.fzf ]
then
  echo "Installing fzf..."
  git clone --depth 1 https://github.com/junegunn/fzf.git ~/.fzf
  ~/.fzf/install --all
else
  echo "fzf already installed."
fi

# Check if cargo is available, install Rust if not
if ! command -v cargo &> /dev/null; then
  echo "Rust is not installed. Installing via rustup..."
  if curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y; then
    # Source environment (use correct location depending on shell)
    source "$HOME/.cargo/env"
  else
    echo "Error: Rust installation failed."
    exit 1
  fi
else
  # Ensure cargo is in PATH if already installed
  if [ -f "$HOME/.cargo/env" ]; then
    source "$HOME/.cargo/env"
  fi
fi

# cargo installs here; without rustup nothing has put it on PATH yet
export PATH="$HOME/.cargo/bin:$PATH"

echo "Installing cargo plugins..."

# Function to install cargo packages only if binary is missing
# Usage: install_cargo_component <package> [binary] [--force]
install_cargo_component() {
  local package=$1
  local binary=${2:-$1} # Default binary name is same as package
  local force=$3

  if [ "$force" = "--force" ] || ! command -v "$binary" &> /dev/null; then
    echo "Installing $package..."
    cargo install $force "$package"
  else
    echo "$package ($binary) is already installed. Skipping."
  fi
}

# install fnm for node management
install_cargo_component fnm

# Node.js: needed by the Neovim language servers and Copilot.
# Without --shell, fnm detects the shell that launched this script; from zsh it
# prints zsh code, which aborts Bash here.
eval "$(fnm env --shell bash)"
if ! command -v node &> /dev/null; then
  echo "Installing Node.js LTS via fnm..."
  fnm install --lts
else
  echo "Node.js is already installed. Skipping."
fi

# starship: A minimal, blazing-fast, prompt for any shell.
install_cargo_component starship

# alacritty: A fast, cross-platform, GPU-accelerated terminal emulator.
install_cargo_component alacritty

# bat: A cat(1) clone with syntax highlighting and Git integration. Example: bat <file>
install_cargo_component bat
# eza: A modern, feature-rich replacement for 'ls'. Example: eza -la
install_cargo_component eza
# tokei: A program that displays statistics about your code. Example: tokei .
install_cargo_component tokei
# ripgrep (rg): An extremely fast line-oriented search tool. Example: rg <pattern>
install_cargo_component ripgrep rg
# zoxide: A smarter 'cd' command that learns your habits. Example: z <directory>
install_cargo_component zoxide
# bottom (btm): A customizable system monitor. Example: btm
install_cargo_component bottom btm
# fd: A simple, fast alternative to 'find'. Example: fd <pattern>
install_cargo_component fd-find fd
# dust: A more intuitive version of 'du'. Example: dust
install_cargo_component du-dust dust
# tealdeer: A fast implementation of tldr, providing simplified man pages. Example: tldr tar
install_cargo_component tealdeer tldr
# tree-sitter-cli: A parser generator tool and incremental parsing library.
install_cargo_component tree-sitter-cli tree-sitter
# yazi: A blazing fast terminal file manager. yazi-build installs yazi-fm and yazi-cli.
install_cargo_component yazi-build yazi --force

echo "full install complete"
