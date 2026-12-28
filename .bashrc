# .bashrc
# Single-file bash config for low-end devices (Raspberry Pi 3B: 1GB RAM, 16GB SD).
# Replaces .zprofile + .zshrc + .zsh_aliases with no plugin manager and no plugins.
# Installed by install-low-end.sh
#
# Copyright (C) 2026 sigefried <sigefriedhyy@gmail.com>
# Distributed under terms of the MIT license.

# ==========================================================================
# Environment  (above the interactive guard, so `ssh host cmd` sees it too)
# ==========================================================================

# Prepend to PATH only if the directory exists and is not already listed
_path_prepend() {
  [ -d "$1" ] || return 0
  case ":$PATH:" in
    *":$1:"*) ;;
    *) PATH="$1:$PATH" ;;
  esac
}
_path_prepend "$HOME/.cargo/bin"
_path_prepend "$HOME/script"
_path_prepend "$HOME/bin"
_path_prepend "$HOME/.local/bin"
export PATH

export EDITOR=vim
export TZ='Asia/Tokyo'

# Interactive shells only past this point
case $- in
  *i*) ;;
  *) return ;;
esac

# ==========================================================================
# History
# ==========================================================================
HISTSIZE=50000
HISTFILESIZE=50000
HISTCONTROL=ignoreboth        # skip duplicates and space-prefixed commands
shopt -s histappend           # append instead of overwriting on exit

# zsh's share_history: flush this shell's history and pull in other shells'.
# starship calls starship_precmd_user_func before each prompt.
_hist_sync() { history -a; history -n; }
starship_precmd_user_func=_hist_sync

# ==========================================================================
# Options  (the zsh setopt/bindkey block, translated)
# ==========================================================================
shopt -s autocd 2>/dev/null   # setopt autocd
shopt -s cdspell              # setopt correct, for cd
shopt -s checkwinsize         # keep LINES/COLUMNS right after a resize
set -o emacs                  # bindkey -e
IGNOREEOF=1                   # setopt ignore_eof: two Ctrl-D to exit
bind 'set bell-style none' 2>/dev/null             # setopt no_beep
bind 'set completion-ignore-case on' 2>/dev/null

# Completion (the bash equivalent of compinit)
if [ -f /usr/share/bash-completion/bash_completion ]; then
  . /usr/share/bash-completion/bash_completion
elif [ -f /etc/bash_completion ]; then
  . /etc/bash_completion
fi

# ==========================================================================
# Command shims
# ==========================================================================
# Debian ships bat and fd under different binary names
command -v bat  >/dev/null 2>&1 || { command -v batcat >/dev/null 2>&1 && bat() { batcat "$@"; }; }
command -v fd   >/dev/null 2>&1 || { command -v fdfind >/dev/null 2>&1 && fd()  { fdfind "$@"; }; }

# ==========================================================================
# Aliases
# ==========================================================================
if command -v eza >/dev/null 2>&1; then
  alias e='eza'
  alias el='eza -la -g'
  alias ll='eza -la -g'
  alias ea='eza -a'
  alias l='eza'
  alias ls='eza'
else
  alias e='ls --color=auto'
  alias el='ls -la --color=auto'
  alias ll='ls -la --color=auto'
  alias ea='ls -a --color=auto'
  alias l='ls --color=auto'
  alias ls='ls --color=auto'
fi

alias grep='grep --color=auto'
alias fgrep='fgrep --color=auto'
alias egrep='egrep --color=auto'

alias c='clear'
alias cla='claude'

# git — a small stand-in for the oh-my-zsh git plugin
alias g='git'
alias gst='git status'
alias ga='git add'
alias gc='git commit -v'
alias gd='git diff'
alias gds='git diff --staged'
alias gl='git pull'
alias gp='git push'
alias gb='git branch'
alias gcb='git checkout -b'
alias glg='git log --oneline --graph --decorate -20'
command -v git-icdiff >/dev/null 2>&1 && alias gdi='git icdiff'

# ==========================================================================
# Functions
# ==========================================================================

# Show a commit as a diff against its parent
gdsi() {
  local commit=${1:-HEAD}
  git icdiff "${commit}^" "${commit}"
}

git_current_branch() {
  git rev-parse --abbrev-ref HEAD 2>/dev/null
}

# Stand-in for the oh-my-zsh extract plugin
extract() {
  if [ -z "$1" ]; then
    echo "usage: extract <archive> [...]" >&2
    return 1
  fi
  local f
  for f in "$@"; do
    if [ ! -f "$f" ]; then
      echo "extract: '$f' is not a file" >&2
      continue
    fi
    case "$f" in
      *.tar.bz2|*.tbz|*.tbz2) tar xjf "$f" ;;
      *.tar.gz|*.tgz)         tar xzf "$f" ;;
      *.tar.xz|*.txz)         tar xJf "$f" ;;
      *.tar.zst)              tar --zstd -xf "$f" ;;
      *.tar)                  tar xf  "$f" ;;
      *.bz2)                  bunzip2 "$f" ;;
      *.gz)                   gunzip  "$f" ;;
      *.xz)                   unxz    "$f" ;;
      *.zip)                  unzip   "$f" ;;
      *.7z)                   7z x    "$f" ;;
      *) echo "extract: unknown archive type '$f'" >&2 ;;
    esac
  done
}

# ==========================================================================
# Tool integrations  (each guarded: a missing tool is a no-op)
# ==========================================================================
export FZF_DEFAULT_OPTS="--reverse --height 40% \
  --color fg:-1,bg:-1,hl:230,fg+:3,bg+:233,hl+:229 \
  --color info:150,prompt:110,spinner:150,pointer:167,marker:174"

# ~/.fzf.bash is generated by fzf's own git installer and is what puts
# ~/.fzf/bin on PATH, so it has to come before any `command -v fzf` check.
# The apt package ships no such file; there the binary inits itself.
if [ -f "$HOME/.fzf.bash" ]; then
  . "$HOME/.fzf.bash"
elif command -v fzf >/dev/null 2>&1; then
  eval "$(fzf --bash)"
fi

if command -v fzf >/dev/null 2>&1; then
    _checkout_branch() {
        local branch
        branch=$(git for-each-ref --format='%(refname:lstrip=2)' refs/heads | fzf) || return
        git checkout "$branch"
    }
    alias gco='_checkout_branch'
fi

command -v zoxide >/dev/null 2>&1 && eval "$(zoxide init bash)"

# Prompt
command -v starship >/dev/null 2>&1 && eval "$(starship init bash)"

# ==========================================================================
# Machine-specific overrides
# ==========================================================================
if [ -f "$HOME/.bashrc.local" ]; then
  . "$HOME/.bashrc.local"
fi
