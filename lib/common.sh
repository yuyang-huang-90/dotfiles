# Steps shared by install-config.sh and install-minimal.sh. Needs symlink.sh.

# Neovim from the official pre-built tarball, linked into ~/.local/bin; apt's is
# too old for init.lua. The subshell keeps the cleanup trap local.
install_neovim() (
  if command -v nvim &> /dev/null || [ -e "$HOME/.local/bin/nvim" ]; then
    echo "Neovim already installed."
    exit 0
  fi
  case "$(uname -m)" in
    aarch64|arm64) name="nvim-linux-arm64" ;;
    x86_64)        name="nvim-linux-x86_64" ;;
    *)
      echo "Warning: no pre-built Neovim for $(uname -m), skipping." >&2
      exit 0
      ;;
  esac

  echo "Installing Neovim (pre-built binary)..."
  mkdir -p "$HOME/.local/bin"
  tmp="$(mktemp -d "$HOME/.local/nvim-tmp.XXXXXX")" # same filesystem, so mv is a rename
  trap 'rm -rf "$tmp"' EXIT
  curl -fL "https://github.com/neovim/neovim/releases/latest/download/$name.tar.gz" \
    | tar -C "$tmp" -xz
  # Replace an old copy only once the new one is complete
  [ -x "$tmp/$name/bin/nvim" ]
  rm -rf "$HOME/.local/$name"
  mv "$tmp/$name" "$HOME/.local/"
  ln -sf "$HOME/.local/$name/bin/nvim" "$HOME/.local/bin/nvim"
)

# Usage: install_zinit TARGET_DIR
install_zinit() {
  if [ ! -f "$1/.zinit/bin/zinit.zsh" ]; then
    echo "Installing zinit..."
    mkdir -p "$1/.zinit"
    git clone https://github.com/zdharma-continuum/zinit.git "$1/.zinit/bin"
  else
    echo "zinit already installed."
  fi
}

# Link the shell, Git, tmux, Neovim and Starship configs.
# Usage: link_base_configs SOURCE_DIR TARGET_DIR
link_base_configs() {
  local src=$1 target=$2 file

  echo "Linking shell, Git, tmux, Neovim and Starship configs..."
  mkdir -p "$target/.config/nvim"
  for file in .zshrc .zprofile .zsh_aliases .gitconfig .tmux.conf zsh-plugin; do
    if [ -e "$src/$file" ]; then
      link_config "$src/$file" "$target/$file"
    fi
  done
  if [ -e "$src/init.lua" ]; then
    link_config "$src/init.lua" "$target/.config/nvim/init.lua"
  fi
  if [ -e "$src/starship.toml" ]; then
    link_config "$src/starship.toml" "$target/.config/starship.toml"
  fi
}
