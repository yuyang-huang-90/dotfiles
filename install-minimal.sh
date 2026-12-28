#!/bin/bash
#
# install-minimal.sh
# Minimal configuration setup for resource-constrained environments (VPS, Raspberry Pi, etc.)
# Copyright (C) 2025 sigefried <sigefriedhyy@gmail.com>
#
# Distributed under terms of the MIT license.
#

set -eo pipefail

if [ $# -ge 2 ]; then
  echo "Usage: $0 [WORKDIR]"
  exit 1
fi

TARGET_DIR=~
if [ $# -eq 1 ]; then
  TARGET_DIR=${1:?Target directory cannot be empty}
  echo "Target directory is ${TARGET_DIR}"
fi

# Only support Linux/apt for minimal installation
if [[ "$(uname)" == "Darwin" ]]; then
  echo "Error: Minimal installation is for Linux only. Use lib/install-config.sh for Mac."
  exit 1
fi

echo "Starting minimal installation for resource-constrained environment..."

# Pre-built binaries go here (.zprofile puts it on PATH)
LOCAL_BIN="$HOME/.local/bin"
mkdir -p "$LOCAL_BIN"
export PATH="$LOCAL_BIN:$PATH"

# Map machine architecture to release asset names
ARCH="$(uname -m)"
case "$ARCH" in
  aarch64|arm64)
    NVIM_ARCH="arm64"
    TS_ARCH="arm64"
    RUST_ARCH="aarch64"
    ;;
  x86_64)
    NVIM_ARCH="x86_64"
    TS_ARCH="x64"
    RUST_ARCH="x86_64"
    ;;
  *)
    echo "Warning: unsupported architecture '$ARCH'. Pre-built binary installs will be skipped."
    NVIM_ARCH=""
    ;;
esac

# Check if apt is available
if ! command -v apt &> /dev/null; then
  echo "Warning: apt package manager not found."
  echo "This script is designed for Debian/Ubuntu-based systems."
  echo "Please install packages manually or use your system's package manager."
  APT_AVAILABLE=false
else
  APT_AVAILABLE=true
fi

# Install essential base tools via apt (avoid compilation)
if [ "$APT_AVAILABLE" = true ]; then
  echo "Installing essential packages via apt..."
  sudo apt update
  sudo apt install -y \
    curl \
    git \
    vim \
    zsh \
    tmux \
    htop \
    unzip \
    wget \
    tree \
    jq \
    build-essential # for Neovim plugin builds, and libatomic1 for Node.js
else
  echo "Skipping apt package installation (apt not available)."
fi

# Install modern CLI tools that have apt packages or pre-built binaries
echo "Installing modern CLI tools..."

# ripgrep - fast grep alternative (available in apt)
if ! command -v rg &> /dev/null; then
  if [ "$APT_AVAILABLE" = true ]; then
    echo "Installing ripgrep..."
    sudo apt install -y ripgrep
  else
    echo "Skipping ripgrep installation (apt not available)."
  fi
else
  echo "ripgrep already installed."
fi

# fd-find - fast find alternative (available in apt)
if ! command -v fd &> /dev/null && ! command -v fdfind &> /dev/null; then
  if [ "$APT_AVAILABLE" = true ]; then
    echo "Installing fd-find..."
    sudo apt install -y fd-find
  else
    echo "Skipping fd-find installation (apt not available)."
  fi
else
  echo "fd-find already installed."
fi
if ! command -v fd &> /dev/null && command -v fdfind &> /dev/null && [ ! -e "${TARGET_DIR}/bin/fd" ]; then
  mkdir -p "${TARGET_DIR}/bin"
  ln -sf "$(command -v fdfind)" "${TARGET_DIR}/bin/fd"
fi

# bat - cat with syntax highlighting (available in apt)
if ! command -v bat &> /dev/null && ! command -v batcat &> /dev/null; then
  if [ "$APT_AVAILABLE" = true ]; then
    echo "Installing bat..."
    sudo apt install -y bat
  else
    echo "Skipping bat installation (apt not available)."
  fi
else
  echo "bat already installed."
fi
if ! command -v bat &> /dev/null && command -v batcat &> /dev/null && [ ! -e "${TARGET_DIR}/bin/bat" ]; then
  mkdir -p "${TARGET_DIR}/bin"
  ln -sf "$(command -v batcat)" "${TARGET_DIR}/bin/bat"
fi

# eza - modern replacement for ls (available in apt)
if ! command -v eza &> /dev/null; then
  if [ "$APT_AVAILABLE" = true ]; then
    echo "Installing eza..."
    sudo apt install -y eza
  else
    echo "Skipping eza installation (apt not available)."
  fi
else
  echo "eza already installed."
fi

# clangd - C/C++ language server (Mason has no ARM64 Linux build, so init.lua
# uses the system one there)
if [ "$NVIM_ARCH" = "arm64" ]; then
  if ! command -v clangd &> /dev/null; then
    if [ "$APT_AVAILABLE" = true ]; then
      echo "Installing clangd..."
      sudo apt install -y clangd
    else
      echo "Skipping clangd installation (apt not available)."
    fi
  else
    echo "clangd already installed."
  fi
fi

# zoxide - smarter cd command (using official install script for pre-built binary)
if ! command -v zoxide &> /dev/null; then
  echo "Installing zoxide..."
  curl -sSfL https://raw.githubusercontent.com/ajeetdsouza/zoxide/main/install.sh | sh
else
  echo "zoxide already installed."
fi

# starship - cross-shell prompt (using official install script for pre-built binary)
if ! command -v starship &> /dev/null; then
  echo "Installing starship..."
  curl -fsSL https://starship.rs/install.sh | sh -s -- -y
else
  echo "starship already installed."
fi

# fnm - Fast Node Manager (using official install script)
# --skip-shell: .zshrc already runs `eval "$(fnm env ...)"` itself
if ! command -v fnm &> /dev/null; then
  echo "Installing fnm..."
  curl -fsSL https://fnm.vercel.app/install | bash -s -- --install-dir "$LOCAL_BIN" --skip-shell
else
  echo "fnm already installed."
fi

# Configure fnm environment and install Node.js LTS if not present
if command -v fnm &> /dev/null; then
  # Without --shell, fnm detects the shell that launched this script; from zsh
  # it prints zsh code, which aborts Bash here
  eval "$(fnm env --shell bash)"

  # Check if node is installed
  if ! command -v node &> /dev/null; then
    echo "Installing Node.js LTS via fnm..."
    fnm install --lts
  else
    echo "Node.js is already installed. Skipping."
  fi
fi

# Pre-built binaries from GitHub releases (no cargo/compilation)
if [ -n "$NVIM_ARCH" ]; then
  TMP_DIR="$(mktemp -d "$HOME/.local/install-tmp.XXXXXX")" # same filesystem, so mv is a rename
  trap 'rm -rf "$TMP_DIR"' EXIT

  # neovim - official pre-built tarball, symlinked into ~/.local/bin
  if ! command -v nvim &> /dev/null; then
    echo "Installing Neovim (pre-built binary)..."
    curl -fL -o "$TMP_DIR/nvim.tar.gz" \
      "https://github.com/neovim/neovim/releases/latest/download/nvim-linux-${NVIM_ARCH}.tar.gz"
    tar -C "$TMP_DIR" -xzf "$TMP_DIR/nvim.tar.gz"
    # Replace an old copy only once the new one is complete
    [ -x "$TMP_DIR/nvim-linux-${NVIM_ARCH}/bin/nvim" ]
    rm -rf "$HOME/.local/nvim-linux-${NVIM_ARCH}"
    mv "$TMP_DIR/nvim-linux-${NVIM_ARCH}" "$HOME/.local/"
    ln -sf "$HOME/.local/nvim-linux-${NVIM_ARCH}/bin/nvim" "$LOCAL_BIN/nvim"
  else
    echo "Neovim already installed."
  fi

  # tree-sitter-cli - needed by nvim-treesitter main branch (requires >= 0.26.1;
  # Debian's apt package is too old, so use the official pre-built binary)
  if ! command -v tree-sitter &> /dev/null; then
    echo "Installing tree-sitter-cli (pre-built binary)..."
    curl -fL -o "$TMP_DIR/tree-sitter.gz" \
      "https://github.com/tree-sitter/tree-sitter/releases/latest/download/tree-sitter-linux-${TS_ARCH}.gz"
    gunzip "$TMP_DIR/tree-sitter.gz"
    install -m 755 "$TMP_DIR/tree-sitter" "$LOCAL_BIN/tree-sitter"
  else
    echo "tree-sitter-cli already installed."
  fi

  # bottom (btm) - system monitor (aliased to top/htop in .zsh_aliases)
  if ! command -v btm &> /dev/null; then
    echo "Installing bottom (pre-built binary)..."
    curl -fL -o "$TMP_DIR/bottom.tar.gz" \
      "https://github.com/ClementTsang/bottom/releases/latest/download/bottom_${RUST_ARCH}-unknown-linux-musl.tar.gz"
    mkdir -p "$TMP_DIR/bottom"
    tar -C "$TMP_DIR/bottom" -xzf "$TMP_DIR/bottom.tar.gz"
    install -m 755 "$TMP_DIR/bottom/btm" "$LOCAL_BIN/btm"
  else
    echo "bottom already installed."
  fi
fi

# Setup zinit for zsh plugin management
if [ ! -f "${TARGET_DIR}/.zinit/bin/zinit.zsh" ]; then
  echo "Installing zinit..."
  mkdir -p "${TARGET_DIR}/.zinit"
  git clone https://github.com/zdharma-continuum/zinit.git "${TARGET_DIR}/.zinit/bin"
else
  echo "zinit already installed."
fi

# Create .config directory
if [ ! -d "${TARGET_DIR}/.config" ]; then
  echo "Creating ~/.config directory..."
  mkdir -p "${TARGET_DIR}/.config"
fi

base="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
source "$base/lib/symlink.sh"

# Link essential dotfiles (skip GUI-specific configs)
echo "Linking dotfiles..."
for file in .zshrc .zprofile .zsh_aliases .gitconfig .tmux.conf; do
  if [ -e "$base/$file" ]; then
    link_config "$base/$file" "${TARGET_DIR}/$file"
  fi
done

echo "Linking directories..."
link_config "$base/zsh-plugin" "${TARGET_DIR}/zsh-plugin"

# Setup Neovim config (vim/neovim is useful even on minimal systems)
echo "Setting up Neovim configuration..."
if [ ! -d "${TARGET_DIR}/.config/nvim" ]; then
  mkdir -p "${TARGET_DIR}/.config/nvim"
fi
if [ -e "$base/init.lua" ]; then
  link_config "$base/init.lua" "${TARGET_DIR}/.config/nvim/init.lua"
fi

# Setup Starship config
echo "Setting up Starship configuration..."
if [ -e "$base/starship.toml" ]; then
  link_config "$base/starship.toml" "${TARGET_DIR}/.config/starship.toml"
fi

# Install fzf (lightweight, doesn't require cargo)
if [ ! -e "${TARGET_DIR}/.fzf" ]; then
  echo "Installing fzf..."
  git clone --depth 1 https://github.com/junegunn/fzf.git "${TARGET_DIR}/.fzf"
  "${TARGET_DIR}/.fzf/install" --all
else
  echo "fzf already installed."
fi

echo ""
echo "=========================================="
echo "Minimal installation completed!"
echo "=========================================="
