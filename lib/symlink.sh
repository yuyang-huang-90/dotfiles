# Shared by the Bash installers. Both arguments are full file paths.
link_config() {
  local src=$1 dest=$2 backup= n=0

  if [[ ! -e "$src" ]]; then
    echo "Missing config: $src" >&2
    return 1
  fi
  if [[ "$src" -ef "$dest" ]]; then
    return 0
  fi
  if [[ -e "$dest" || -L "$dest" ]]; then
    if [[ ! -L "$dest" && ! -f "$dest" ]]; then
      echo "Refusing to replace $dest" >&2
      return 1
    fi
    backup="$dest.backup"
    while [[ -e "$backup" || -L "$backup" ]]; do
      n=$((n + 1))
      backup="$dest.backup.$n"
    done
    mv -- "$dest" "$backup" || return 1
    echo "Saved $dest as $backup"
  fi
  if ! ln -s -- "$src" "$dest"; then
    if [[ -n "$backup" && ! -e "$dest" && ! -L "$dest" ]]; then
      mv -- "$backup" "$dest"
    fi
    return 1
  fi
}
