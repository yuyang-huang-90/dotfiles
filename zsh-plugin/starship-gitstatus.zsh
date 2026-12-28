# Async git status for starship.
#
# starship's $git_status runs `git status` synchronously on every prompt
# (~300ms in Chromium even with fsmonitor). Instead, once the prompt is
# drawn, query gitstatusd in the background, export the counts as
# STARSHIP_GIT_* (env_var modules in starship.toml) and redraw.
#
# Querying from line-init rather than precmd keeps gitstatusd's scan from
# competing with starship for CPU while the prompt is drawn. Like p10k,
# keep at most one query in flight and re-query if a prompt came meanwhile.
#
# Counts follow starship's git_status, except renames: gitstatusd reports
# them as deleted plus staged.
#
# Requires gitstatus.plugin.zsh (zinit light yuyang-huang-90/gitstatus).

gitstatus_start -s -1 -u -1 -c -1 -d -1 STARSHIP

typeset -gi _starship_gitstatus_busy _starship_gitstatus_again

# REPLY = current STARSHIP_GIT_* names and values, to detect changes.
function _starship_gitstatus_state() {
  local v
  REPLY=
  for v in ${(ok)parameters[(I)STARSHIP_GIT_*]}; do REPLY+="$v=${(P)v};"; done
}

function _starship_gitstatus_done() {
  _starship_gitstatus_busy=0
  # A newer prompt asked while this ran (maybe in another repo); re-query.
  if (( _starship_gitstatus_again )); then
    _starship_gitstatus_again=0
    _starship_gitstatus_start
    return
  fi

  local REPLY old
  _starship_gitstatus_state; old=$REPLY
  unset -m 'STARSHIP_GIT_*'
  if [[ $VCS_STATUS_RESULT == ok-* ]]; then
    local -i deleted=$(( VCS_STATUS_NUM_STAGED_DELETED + VCS_STATUS_NUM_UNSTAGED_DELETED ))
    local -i modified=$(( VCS_STATUS_NUM_UNSTAGED - VCS_STATUS_NUM_UNSTAGED_DELETED ))
    local -i staged=$(( VCS_STATUS_NUM_STAGED - VCS_STATUS_NUM_STAGED_DELETED ))
    (( VCS_STATUS_NUM_CONFLICTED )) && export STARSHIP_GIT_CONFLICTED=$VCS_STATUS_NUM_CONFLICTED
    (( VCS_STATUS_STASHES ))        && export STARSHIP_GIT_STASHED=$VCS_STATUS_STASHES
    (( deleted ))                   && export STARSHIP_GIT_DELETED=$deleted
    (( modified ))                  && export STARSHIP_GIT_MODIFIED=$modified
    (( staged ))                    && export STARSHIP_GIT_STAGED=$staged
    (( VCS_STATUS_NUM_UNTRACKED ))  && export STARSHIP_GIT_UNTRACKED=$VCS_STATUS_NUM_UNTRACKED
    local ab
    (( VCS_STATUS_COMMITS_BEHIND )) && ab+="⇣$VCS_STATUS_COMMITS_BEHIND"
    (( VCS_STATUS_COMMITS_AHEAD ))  && ab+="⇡$VCS_STATUS_COMMITS_AHEAD"
    [[ -n $ab ]] && export STARSHIP_GIT_AB=$ab
  fi
  # Re-rendering runs starship again; skip it when nothing changed.
  _starship_gitstatus_state
  [[ $REPLY == "$old" ]] || zle .reset-prompt
}

function _starship_gitstatus_start() {
  if (( _starship_gitstatus_busy )); then
    _starship_gitstatus_again=1
    return
  fi
  if ! gitstatus_query -t 0 -c _starship_gitstatus_done STARSHIP; then
    unset -m 'STARSHIP_GIT_*'
    return
  fi
  if [[ $VCS_STATUS_RESULT == tout ]]; then
    _starship_gitstatus_busy=1
  else
    _starship_gitstatus_done
  fi
}

# Don't show the previous repo's counts after cd.
function _starship_gitstatus_clear() { unset -m 'STARSHIP_GIT_*' }

autoload -Uz add-zle-hook-widget
add-zle-hook-widget line-init _starship_gitstatus_start
chpwd_functions+=(_starship_gitstatus_clear)
