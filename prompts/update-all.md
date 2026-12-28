# Generate `update-all` for this machine

You are a coding agent running on the machine that needs the script. Build
`~/bin/update-all`: one command that updates everything on this machine that
has a safe, supported updater, and nothing this machine doesn't have.

Machines differ (x86-64 desktop, ARM64 board, VPS, macOS), so derive the steps
from what is installed here. The reference code below comes from an Ubuntu
desktop. It shows required behavior, not a list of steps to copy.

## Limits

- Inspecting is fine. Do not run a real update, install or remove packages, or
  change sudo configuration while doing this task. The user runs the first
  update.
- Only write `~/bin/update-all`, a helper beside it if a step needs one, and
  the reminder block described below. Do not edit this repository.
- `~/.zshrc.local`, `~/.zshrc.pre` and `~/.bashrc.local` can hold tokens. Search
  them for the lines you need. Never print a whole file or the environment.
- If `~/bin/update-all` exists, read it first and treat it as the user's
  current choices. Copy it to `~/bin/update-all.bak-<timestamp>`, keep its
  custom steps, and change only what is missing, broken or obsolete.

## 1. Take inventory

Read this repository's `README.md`, `install-*.sh` and `lib/install-*.sh` to
learn what the setup installs and where. Work out which setup this machine
uses, then check the machine itself. The installers skip tools that already
exist, so the machine is the authority.

Run checks with the PATH of the user's login shell, for example
`zsh -lic '...'` or `bash -lic '...'`. An agent's own PATH is often shorter.

Look for:

- OS, architecture, login shell, version of the `bash` found on PATH, and
  whether `sudo -n true` succeeds.
- System package managers: apt, snap, flatpak, Homebrew or others.
- Language toolchains: fnm and global npm packages, uv with its tools and
  managed Pythons, `~/.venvs/default`, rustup, cargo-installed binaries, and
  others such as pipx or Go.
- Shell tools: Zinit in `~/.zinit`, fzf in `~/.fzf`, the tldr cache.
- Agent CLIs: claude, codex, cursor-agent, grok, agy, pi and similar.
- Everything else in `~/bin`, `~/.local/bin`, `/usr/local/bin` and `/opt`,
  plus packages installed from a downloaded `.deb` with no apt repository.

For each tool, resolve the real path and identify what installed it. That
owner decides the updater. For example, uv from Homebrew is updated by
`brew upgrade`, not `uv self update`. If two copies are on PATH, report it.

## 2. Choose the steps

Include a step when the tool is installed and its owner has a documented,
non-interactive update command. Confirm each command with the installed
version's `--help` or its official docs. Do not rely on memory.

- Update each tool through one owner only. Skip aliases and symlinks to a
  binary that is already covered.
- If upstream documents rerunning its install script as the upgrade method,
  that counts. Use the same destination and flags as this repository's
  installer, and make sure it does not edit shell startup files.
- Leave these out and list them in the report: OS release upgrades, firmware,
  container images, project environments, Neovim plugins (pinned in
  `lazy-lock.json`), and binaries unpacked by hand from a release archive.
- Do not add a step for a missing tool, or a runtime "skip if missing" check.
  If a tool disappears later, its step should fail visibly.

Details for specific tools:

- **uv:** `uv self update`, `uv python upgrade` and `uv tool upgrade --all` are
  separate steps. `uv python upgrade` must stay on patch releases.
- **cargo:** `cargo install-update -a` needs the `cargo-update` crate, which
  this repository does not install. If it is missing, leave the step out and
  report the install command. On a low-memory machine, warn that updates
  compile from source.
- **yazi:** cargo should track only `yazi-build`. If `cargo install --list`
  also shows `yazi-fm`, `yazi-cli` or both, `install-update` fails on them.
  Report a one-time fix: `cargo uninstall` with only the ones listed, then
  `cargo install --force yazi-build`.
- **fzf:** for the git checkout, run `git pull --ff-only`, then
  `~/.fzf/install --bin`. Other install modes can edit shell configuration.
- **pi:** `pi update --all` also updates extensions. Plain `pi update` does not.
- **A package from a downloaded `.deb`:** if it runs a service, use a helper
  only if it verifies the download checksum, checks the service after the
  restart, and rolls back on failure. Otherwise list it in the report.

## 3. Script requirements

- Bash with `set -uo pipefail`, without `set -e`. It must work with the `bash`
  that `env` finds here. macOS ships Bash 3.2, which has no `mapfile` and
  treats an empty array as unset under `set -u`. BSD `tail`, `stat` and `sed`
  also differ from GNU.
- Refuse to run as root. User tools live in `$HOME`, so only the commands that
  need root call sudo.
- Change to `$HOME` first, so settings in the current project have no effect.
- Put steps that need root first, so any password prompt comes at the start.
  Without a terminal, never prompt: a step that needs confirmation must fail
  with a clear message. `sudo -n` only stops sudo's own prompt. Give helpers an
  absolute path, because sudo's PATH excludes `~/bin`.
- Print a heading per step and show output live. A failed step must not stop
  later independent steps. List all failures at the end and exit nonzero.
- Without `set -e`, a function returns the status of its last command. Return
  explicitly when an earlier command fails.
- Update a tool before the packages it manages, and use separate steps so one
  failure does not hide the other.
- Write `~/.local/state/update-all.last` only after every step succeeds.
- Before the summary, say if a reboot is needed and why.
- Keep it short. No options, config file, log system or scheduler.

Reference code, tested on Ubuntu with Bash 5 and GNU tools. Use only the parts
that apply and adapt them to this machine:

```bash
cd "$HOME" || exit 1   # ignore npm, uv and Node settings of the current project

# Without terminal input, no step may wait for an answer. Git, SSH and debconf
# can still prompt through the controlling terminal, so turn that off too. If a
# package ships a new version of an edited config file, keep the edited one.
SUDO=(sudo)   # other root steps: step "snap" "${SUDO[@]}" snap refresh
APT=(sudo apt)
if [[ ! -t 0 ]]; then
  SUDO=(sudo -n)
  APT=(sudo -n env DEBIAN_FRONTEND=noninteractive apt
    -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold)
  exec </dev/null
  export GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=false
  export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh} -o BatchMode=yes"
fi

failed=()
step() {
  local name=$1; shift
  printf '\n\033[1;34m==> %s\033[0m\n' "$name"
  "$@" || { printf '\033[1;31m!! %s failed\033[0m\n' "$name"; failed+=("$name"); }
}

# full-upgrade: plain upgrade holds back updates that add or remove packages,
# such as NVIDIA drivers. Removals always need confirmation at a terminal.
apt_confirm_removals() {   # usage: apt_confirm_removals ACTION PACKAGES
  printf 'apt %s will REMOVE:\n%s\nReview before confirming.\n' "$1" "$2"
  [[ -t 0 ]] || { echo "Rerun in a terminal to confirm." >&2; return 1; }
  # apt must ask about the real transaction. Assume-Yes or quiet=2 in its
  # configuration would skip the question.
  "${APT[@]}" -o APT::Get::Assume-Yes=false -o quiet=0 "$1"
}
apt_removals() { apt-get -s "$1" | awk '/^(Remv|Purg)/ {print "  " $2}'; }
apt_update() {
  local removals
  "${APT[@]}" -o APT::Update::Error-Mode=any update || return 1
  removals=$(apt_removals full-upgrade) || return 1
  if [[ -z "$removals" ]]; then
    "${APT[@]}" full-upgrade -y --no-remove || return 1
  else
    apt_confirm_removals full-upgrade "$removals" || return 1
  fi
  removals=$(apt_removals autoremove) || return 1
  [[ -z "$removals" ]] || apt_confirm_removals autoremove "$removals"
}

# Updates Zinit, plugins and snippets. Zinit can exit zero after a failed plugin
# fetch or snippet download, so check the log. Its timers keep pipes open, so
# follow a file instead of piping. It also hides a failed fetch of its own
# repository, so run this as a separate step first; zinit_update then merges it:
#   step "zinit fetch" git -C "$HOME/.zinit/bin" fetch
zinit_update() (
  local log pid out status=0
  log=$(mktemp) || return 1
  trap 'rm -f "$log"' EXIT
  LC_ALL=C zsh -fc 'source "$HOME/.zinit/bin/zinit.zsh" && zinit update --all --no-pager' >"$log" 2>&1 &
  pid=$!
  tail -n +1 -f -s 0.1 --pid="$pid" "$log"   # GNU tail only
  wait "$pid" || status=$?
  # The patterns are English, hence LC_ALL=C above. Drop color codes and split
  # progress lines before matching.
  out=$(LC_ALL=C tr '\r' '\n' <"$log" | LC_ALL=C sed $'s/\033\\[[0-9;]*m//g') || return 1
  LC_ALL=C grep -Eq '^(fatal|error):|Warning: .*update returned |ERROR: ?(Download failed|No download tool)|No such \(plugin or snippet\)' <<< "$out" && return 1
  return "$status"
)

# Move the default to the latest LTS and carry global packages over. Keep the
# old default until that succeeds, so a failed run can be retried. Linked
# packages and versions missing from the registry are left to the user.
node_update() {
  local old new list spec from name
  local -a globals=() manual=()
  old=$(fnm default) || return 1
  fnm default "$old" || return 1   # it may point at lts-latest, which moves
  fnm install --lts || return 1
  new=$(fnm exec --using=lts-latest node --version) || return 1
  if [[ "$new" != "$old" ]]; then
    list=$(fnm exec --using="$old" npm ls -g --depth=0 --json |
      jq -r '.dependencies // {} | del(.npm, .corepack) | to_entries[] |
        "\(.key)@\(.value.version) \(.value.resolved // "")"') || return 1
    while read -r spec from; do
      [[ -n "$spec" ]] || continue
      name=${spec%@*}
      # Leave a package alone if the new version already has it.
      fnm exec --using="$new" npm ls -g --depth=0 "$name" </dev/null >/dev/null 2>&1 && continue
      if [[ "$from" != file:* ]] &&
         [[ -n "$(fnm exec --using="$new" npm view "$spec" version </dev/null 2>/dev/null)" ]]; then
        globals+=("$name")
      else
        manual+=("$spec")
      fi
    done <<< "$list"
    if ((${#manual[@]})); then
      printf 'Not confirmed as registry packages: %s\n' "${manual[*]}" >&2
      echo "Install them on Node $new yourself, then rerun." >&2
      return 1
    fi
    if ((${#globals[@]})); then
      fnm exec --using="$new" npm install -g -- "${globals[@]}" || return 1
    fi
  fi
  fnm default lts-latest
}
# Then, as separate steps:
#   fnm exec --using=default npm install -g npm@latest
#   fnm exec --using=default npm update -g

# Upgrade the default environment in one resolve so versions stay compatible.
# freeze keeps the source of Git, URL, local and editable installs. Only
# registry packages lose their version pin.
venv_update() {
  local python="$HOME/.venvs/default/bin/python" reqs
  # A broken environment can resolve to the base interpreter. Never upgrade that.
  "$python" -c 'import sys; sys.exit(sys.prefix == sys.base_prefix)' ||
    { echo "$python is not a working virtual environment." >&2; return 1; }
  reqs=$(uv pip freeze --python "$python" | sed -E 's/^([A-Za-z0-9._-]+)==.*/\1/') || return 1
  [[ -n "$reqs" ]] || return 0
  uv pip install --python "$python" --upgrade -r - <<< "$reqs" &&
    uv pip check --python "$python"
}
```

Check these assumptions before using the code:

- `node_update` assumes the default Node follows LTS. If it is pinned to
  something else, keep that choice.
- npm records an origin only for linked globals. A Git or tarball install looks
  like a registry package, and `npm update -g` replaces it if the registry has
  the same name. Ask the user about any global you cannot place, and suggest
  `npm link` for ones that must not come from the registry.
- Ubuntu writes `/var/run/reboot-required`. Debian and Raspberry Pi OS may not,
  so compare the running kernel with the newest installed one. With an NVIDIA
  GPU, also compare `/sys/module/nvidia/version` with the installed driver
  package. CUDA fails after a driver update until reboot.

## 4. Login reminder

In `~/.zshrc.local` (Zsh) or `~/.bashrc.local` (Bash), add a short block that
prints one line at login when `~/.local/state/update-all.last` is missing or
older than 7 days. Show the last run time and the command to run. Print it only
in a login shell with `TMUX` unset: tmux starts login shells in new panes, so
the login check alone does not keep them quiet. Update an existing block instead
of adding a second one, and leave the rest of the file alone.

If this machine uses Powerlevel10k (`ZSH_PROMPT_ENGINE=p10k`, or Starship is
missing), put the block in `~/.zshrc.pre` instead. `.zshrc` sources that file
before instant prompt starts. Output after that point causes a warning.

## 5. Verify without updating anything

1. Run `bash -n`, and `shellcheck` if it is installed.
2. In a fresh login shell, confirm that `update-all` and every command it calls
   resolve to the expected paths.
3. Run the script with a temporary `HOME` and a PATH holding only stubs and
   basic utilities. Stub `sudo` and every updater, so a missed stub fails
   instead of running a real update. Also check absolute paths, which bypass
   PATH. Test that:
   - all steps succeed: exit 0 and the stamp is written;
   - one early step fails: later steps run, the summary names it, the exit
     status is nonzero and the stamp does not change;
   - a command inside a multi-command function fails: the step is reported as
     failed;
   - the fetch of Zinit's own repository fails: the summary names it and the
     stamp does not change;
   - Zinit exits 0 but its log shows a failed plugin fetch, or a colored
     `ERROR: Download failed.` for a snippet: the step is reported as failed,
     also when the user's locale is not English;
   - stdin is a pipe that stays open: nothing waits for input, and a step that
     needs confirmation fails.
4. Test the reminder with a missing, fresh and 8-day-old stamp. With an old
   stamp, also check that a non-login shell and a login shell with `TMUX` set
   print nothing. With Powerlevel10k, log in twice and check that the second
   login shows the reminder without an instant prompt warning.

Fix what fails and rerun it. Remove the temporary files.

## 6. Report

Keep it short and lead with whether the script is ready to run. Then list:

- the steps included;
- what is installed but not covered, with the reason and a suggested command;
- one-time fixes or decisions the user needs to make;
- what you tested, and that no real update was run.
