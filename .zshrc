# -------------------------------
# Prompt setup (conditional)
# -------------------------------
# Per-host early settings (not in git), e.g. ZSH_PROMPT_ENGINE=p10k.
# Sourced before instant prompt; ~/.zshrc.local is still sourced last.
# Precedence: environment > ~/.zshrc.pre > default (starship).
_zpe_env=$ZSH_PROMPT_ENGINE
[[ -r ~/.zshrc.pre ]] && source ~/.zshrc.pre
ZSH_PROMPT_ENGINE=${_zpe_env:-${ZSH_PROMPT_ENGINE:-starship}}
unset _zpe_env

case $ZSH_PROMPT_ENGINE in
  p10k|starship) ;;
  *)
    print -u2 "zshrc: unknown ZSH_PROMPT_ENGINE='$ZSH_PROMPT_ENGINE', using starship"
    ZSH_PROMPT_ENGINE=starship ;;
esac
if [[ $ZSH_PROMPT_ENGINE == starship ]] && (( ! $+commands[starship] )); then
  print -u2 "zshrc: starship not found, falling back to p10k"
  ZSH_PROMPT_ENGINE=p10k
fi

function _use_p10k() { [[ $ZSH_PROMPT_ENGINE == p10k ]] }

if _use_p10k; then
  # Snippet from Powerlevel10k (MIT), Copyright (c) 2019 Roman Perepelitsa and contributors.
  # Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
  # Initialization code that may require console input (password prompts, [y/n]
  # confirmations, etc.) must go above this block; everything else may go below.
  if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
    source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
  fi
fi

# -------------------------------
# Zinit setup
# -------------------------------
export ZINIT_HOME="$HOME/.zinit"
source "$ZINIT_HOME/bin/zinit.zsh"

# Patched gitstatusd that accepts extensions.partialclone (AOSP repo checkouts).
# Prefer the local build: in ~/workspace/gitstatus (my fork), run ./build -w
# Otherwise, use a prebuilt ~/bin/gitstatusd-linux-x86_64 if there is one.
# A parent shell may have exported a path that is gone; gitstatus won't start then.
[[ -x $GITSTATUS_DAEMON ]] || unset GITSTATUS_DAEMON
if [[ -x ~/workspace/gitstatus/usrbin/gitstatusd ]]; then
  export GITSTATUS_DAEMON=~/workspace/gitstatus/usrbin/gitstatusd
elif [[ "$(uname -sm)" == "Linux x86_64" && -x ~/bin/gitstatusd-linux-x86_64 ]]; then
  export GITSTATUS_DAEMON=~/bin/gitstatusd-linux-x86_64
fi

if _use_p10k; then
  # Use Powerlevel10k
  zinit light yuyang-huang-90/powerlevel10k
  [[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
else
  # Use Starship
  eval "$(starship init zsh)"
  # Async git status (starship's $git_status blocks the prompt)
  zinit light yuyang-huang-90/gitstatus
  source ~/zsh-plugin/starship-gitstatus.zsh
fi

# -------------------------------
# Completion system
# -------------------------------
# Only initialize if not already done by system config
if [[ -z "${_comps}" ]]; then
  autoload -Uz compinit
  compinit
fi

# -------------------------------
# Plugin management
# -------------------------------

# Skip heavy plugins on low-power systems
# Set LOW_POWER_MODE=1 in your shell environment on Raspberry Pi or similar devices
if [[ -z "$LOW_POWER_MODE" ]]; then
  # Essentials
  zinit light zsh-users/zsh-completions
  zinit light zsh-users/zsh-syntax-highlighting
  zinit light zsh-users/zsh-autosuggestions
fi
zinit light Aloxaf/fzf-tab

# Git plugin
zinit snippet https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/plugins/git/git.plugin.zsh
# Extract plugin
zinit snippet https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/plugins/extract/extract.plugin.zsh

# FZF integration (manual, outside oh-my-zsh plugin system)
[ -f ~/.fzf.zsh ] && source ~/.fzf.zsh
export FZF_DEFAULT_OPTS="--reverse --height 40% \
  --color fg:-1,bg:-1,hl:230,fg+:3,bg+:233,hl+:229\
  --color info:150,prompt:110,spinner:150,pointer:167,marker:174"

# Zoxide
eval "$(zoxide init zsh)"

# -------------------------------
# Options
# -------------------------------
setopt no_beep
setopt autocd
setopt correct

# history settings
HISTFILE=~/.zsh_history
HISTSIZE=50000
SAVEHIST=50000
# Never export these: a child bash would adopt HISTFILE and truncate it to its
# own HISTFILESIZE. A running tmux server can still pass down exported copies.
typeset +x HISTFILE HISTSIZE SAVEHIST
setopt share_history

# key binding
[[ "$HOST" == "virtme-ng" ]] || setopt ignore_eof
bindkey -e

# -------------------------------
# Aliases and custom functions
# -------------------------------

[ -f "$HOME/.zsh_aliases" ] && source "$HOME/.zsh_aliases"

function gdsi() {
  local commit=${1:-HEAD}
  git icdiff "${commit}^" "${commit}"
}


function git_current_branch() {
  git rev-parse --abbrev-ref HEAD 2>/dev/null
}

# yazi wrapper to change directory after execution (from the Yazi docs, MIT)
function y() {
	local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
	command yazi "$@" --cwd-file="$tmp"
	IFS= read -r -d '' cwd < "$tmp"
	[ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd"
	rm -f -- "$tmp"
}

# Load local machine-specific configuration
[ -f "$HOME/.zshrc.local" ] && source "$HOME/.zshrc.local"

# fnm
FNM_PATH="$HOME/.local/share/fnm"
if [ -d "$FNM_PATH" ]; then
  export PATH="$FNM_PATH:$PATH"
fi
eval "$(fnm env --use-on-cd --shell zsh)"
export GPG_TTY=$(tty)
