#! /bin/bash
#
# install-config.sh
# Copyright (C) 2025 sigefried <sigefriedhyy@gmail.com>
#
# Distributed under terms of the MIT license.
#

set -eo pipefail

if [ $# -ge 3 ]; then
  echo "Usage: $0 [TARGET_DIR] [SOURCE_DIR]"
  exit 1
fi

TARGET_DIR=~
if [ $# -ge 1 ]; then
  TARGET_DIR=${1:?Target directory cannot be empty}
  echo "Target directory is ${TARGET_DIR}"
fi

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/symlink.sh"

if [ $# -ge 2 ]; then
  SOURCE_DIR="$(CDPATH= cd -- "$2" && pwd)"
  echo "Source directory is ${SOURCE_DIR}"
else
  SOURCE_DIR="$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)"
fi

# Ensure base tools for bootstrapping
if [[ "$(uname)" == "Darwin" ]]; then
  echo "System is Mac..."
  if ! command -v brew &> /dev/null; then
    echo "Homebrew not found. Please install Homebrew first."
    exit 1
  fi
  brew install curl git icdiff cmake jq tree tmux htop unzip wget neovim zsh poppler
else
  echo "System is Linux..."
  sudo apt update
  sudo apt install -y curl git build-essential icdiff cmake jq tree tmux htop unzip wget zsh \
    pkg-config libfreetype6-dev libfontconfig1-dev libxcb-xfixes0-dev libxkbcommon-dev python3 clang clangd \
    poppler-utils

  # apt's neovim is too old for init.lua; use the official pre-built tarball
  if ! command -v nvim &> /dev/null && [ ! -e "$HOME/.local/bin/nvim" ]; then
    case "$(uname -m)" in
      aarch64|arm64) NVIM_ARCH="arm64" ;;
      *)             NVIM_ARCH="x86_64" ;;
    esac
    echo "Installing Neovim (pre-built binary)..."
    mkdir -p "$HOME/.local/bin"
    NVIM_TMP="$(mktemp -d "$HOME/.local/nvim-tmp.XXXXXX")" # same filesystem, so mv is a rename
    trap 'rm -rf "$NVIM_TMP"' EXIT
    curl -fL "https://github.com/neovim/neovim/releases/latest/download/nvim-linux-${NVIM_ARCH}.tar.gz" \
      | tar -C "$NVIM_TMP" -xz
    # Replace an old copy only once the new one is complete
    [ -x "$NVIM_TMP/nvim-linux-${NVIM_ARCH}/bin/nvim" ]
    rm -rf "$HOME/.local/nvim-linux-${NVIM_ARCH}"
    mv "$NVIM_TMP/nvim-linux-${NVIM_ARCH}" "$HOME/.local/"
    ln -sf "$HOME/.local/nvim-linux-${NVIM_ARCH}/bin/nvim" "$HOME/.local/bin/nvim"
  fi
fi

# Setup zinit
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

base="$SOURCE_DIR"

# Link dotfiles
echo "Linking dotfiles..."
for file in .zshrc .zprofile .zsh_aliases .gitconfig .tmux.conf; do
  if [ -e "$base/$file" ]; then
    link_config "$base/$file" "${TARGET_DIR}/$file"
  fi
done

echo "Linking directories..."
if [ -e "$base/zsh-plugin" ]; then
  link_config "$base/zsh-plugin" "${TARGET_DIR}/zsh-plugin"
fi

# Setup Neovim config
echo "Setting up Neovim configuration..."
if [ ! -d "${TARGET_DIR}/.config/nvim" ]; then
  mkdir -p "${TARGET_DIR}/.config/nvim"
fi
if [ -e "$base/init.lua" ]; then
  link_config "$base/init.lua" "${TARGET_DIR}/.config/nvim/init.lua"
fi

# Setup Alacritty config
echo "Setting up Alacritty configuration..."
if [ ! -d "${TARGET_DIR}/.config/alacritty" ]; then
  mkdir -p "${TARGET_DIR}/.config/alacritty"
fi
if [ -e "$base/alacritty.toml" ]; then
  link_config "$base/alacritty.toml" "${TARGET_DIR}/.config/alacritty/alacritty.toml"
fi

# Setup Starship config
echo "Setting up Starship configuration..."
if [ -e "$base/starship.toml" ]; then
  link_config "$base/starship.toml" "${TARGET_DIR}/.config/starship.toml"
fi

# Setup Yazi config
echo "Setting up Yazi configuration..."
if [ ! -d "${TARGET_DIR}/.config/yazi" ]; then
  mkdir -p "${TARGET_DIR}/.config/yazi"
fi
if [ -e "$base/yazi.toml" ]; then
  link_config "$base/yazi.toml" "${TARGET_DIR}/.config/yazi/yazi.toml"
fi

# Setup Claude Code config
echo "Setting up Claude Code configuration..."
if [ ! -d "${TARGET_DIR}/.claude" ]; then
  mkdir -p "${TARGET_DIR}/.claude"
fi
if [ -e "$base/AGENTS.md" ]; then
  link_config "$base/AGENTS.md" "${TARGET_DIR}/.claude/CLAUDE.md"
fi

# Expose portable Claude Code skills to Pi agent
echo "Linking Pi agent skills..."
skill_root="${TARGET_DIR}/.pi/agent/skills/claude"
if [ -L "$skill_root" ]; then
  echo "Skipping Pi skills: $skill_root is a symlink" >&2
elif [ -d "${TARGET_DIR}/.claude/skills" ]; then
  claude_skills="$(CDPATH= cd -- "${TARGET_DIR}/.claude/skills" && pwd -P)"
  mkdir -p "$skill_root"
  for skill in docx pdf pptx xlsx skill-creator; do
    src=$(find "$claude_skills" -type f -path "*/${skill}/SKILL.md" -print -quit 2>/dev/null)
    if [ -n "$src" ]; then
      link_config "$(dirname "$src")" "${skill_root}/${skill}"
    fi
  done
fi

# Setup Codex config
echo "Setting up Codex configuration..."
if [ ! -d "${TARGET_DIR}/.codex" ]; then
  mkdir -p "${TARGET_DIR}/.codex"
fi
if [ -e "$base/AGENTS.md" ]; then
  link_config "$base/AGENTS.md" "${TARGET_DIR}/.codex/AGENTS.md"
fi

# Setup Pi agent config
echo "Setting up Pi agent configuration..."
if [ ! -d "${TARGET_DIR}/.pi/agent" ]; then
  mkdir -p "${TARGET_DIR}/.pi/agent"
fi
if [ -e "$base/AGENTS.md" ]; then
  link_config "$base/AGENTS.md" "${TARGET_DIR}/.pi/agent/AGENTS.md"
fi

echo "Configuration setup done!"
echo "Note: Run lib/install-plugin.sh to install additional tools and plugins."
