# Personal dotfiles

Keep this checkout in place. Most settings link back to it. Replace the
name and email in [`.gitconfig`](.gitconfig) with yours before installing, or
your commits will carry mine. Git caches HTTPS credentials in memory for a
week. Existing credentials saved by `store` remain on disk.

## Choose one setup

Run from the checkout as your normal user. Downloads require network
access. Linux installers use `sudo` for apt and target the latest Debian
stable and Ubuntu LTS, currently 13 and 26.04. macOS requires Homebrew.

- **Full** — `./install-all.sh` runs three scripts from [`lib/`](lib/):
  `install-config.sh` for base packages, Zinit and config links,
  `install-python.sh` for uv and Python packages, then `install-plugin.sh`
  for fzf, Rust, Cargo tools and Node.js. Supports Debian/Ubuntu and macOS.
  Reruns force a Yazi install.
- **Minimal** — `./install-minimal.sh` uses apt and prebuilt tools on
  Debian/Ubuntu. Neovim, tree-sitter and bottom downloads target x86-64
  and ARM64.
- **Low-end** — `./install-low-end.sh` uses Bash and Vim on Debian or
  Raspberry Pi OS. It may update `.bash_profile` or `.profile` and link
  `nvim` to Vim. Start with `exec bash -l`.

Full and minimal use Zsh and Neovim. Start with `exec zsh -l`. Full also
links Alacritty and Yazi settings, plus `AGENTS.md` to
`~/.claude/CLAUDE.md`, `~/.codex/AGENTS.md` and `~/.pi/agent/AGENTS.md`.
If `~/.claude/skills` exists, the portable skills (`docx`, `pdf`, `pptx`,
`xlsx`, `skill-creator`) are also linked into `~/.pi/agent/skills/claude`
unless that destination is already a symlink.

All setups link Git, Starship and tmux settings. [`.tmux.conf`](.tmux.conf)
selects `/bin/zsh` even on the low-end setup. Adjust it for Bash if needed.

### Python

`./lib/install-python.sh` can also run on its own and needs `curl`. It installs:

- uv in `~/.local/bin`, if missing.
- `~/.venvs/default`, a uv-managed environment on the latest stable Python
  with the packages in [`python-requirements.txt`](lib/python-requirements.txt).
  `.zprofile` puts it first on `PATH`, so `python3` and `pip` use it in login
  shells. An existing environment there is reused. To move to a newer Python,
  run `uv self update`, remove that directory and rerun the script.
- `hf` and `markitdown` through `uv tool`, each isolated.

Without this repo's `.zprofile`, add `~/.venvs/default/bin` and
`~/.local/bin` to `PATH` yourself.

The system Python is untouched. In projects, use `uv add` and `uv run`. If
`uv tool` reports that an executable already exists, remove the old `pip`
copy of that tool first.

### Paths and backups

```text
./lib/install-config.sh [TARGET_DIR] [SOURCE_DIR]
./install-minimal.sh [TARGET_DIR]
./install-low-end.sh [TARGET_DIR]
```

Defaults are your home and this checkout. A custom target redirects
config links. Installs can still modify the system and `$HOME`.

[`lib/symlink.sh`](lib/symlink.sh) skips correct links, saves conflicting
files and symlinks as `.backup`, `.backup.1`, etc., and refuses to replace
directories. To restore a file, remove the installer-created symlink and
rename the desired backup to the original filename.

## Local settings

- Put shell overrides in `~/.zshrc.local` or `~/.bashrc.local`.
- Zsh defaults to Starship. In `~/.zshrc.pre`, set `ZSH_PROMPT_ENGINE=p10k`
  for Powerlevel10k or `LOW_POWER_MODE=1` to skip heavier plugins.
- Powerlevel10k and gitstatus load from my forks,
  [powerlevel10k](https://github.com/yuyang-huang-90/powerlevel10k) and
  [gitstatus](https://github.com/yuyang-huang-90/gitstatus).
- For Git status in partial clones, clone the gitstatus fork to
  `~/workspace/gitstatus` and run `./build -w` there. On Linux x86-64 you can
  put a prebuilt `gitstatusd-linux-x86_64` in `~/bin/` instead. If both exist,
  the local build is used.
- Neovim downloads plugins on first launch. Add local plugin specs in
  `~/.config/nvim/lua/local-plugins.lua`.

## Optional installs

- **Alacritty** — `./lib/install-font.sh` installs JetBrainsMono Nerd Font.
  Requires `curl`, `unzip` and `fc-cache`.
- **VS Code and Cursor** — Edit shared or editor-specific JSON in
  [`vscode_setting/`](vscode_setting/), then run
  `./vscode_setting/install-symlink.sh` with `jq`. Editor settings override
  shared keys. Keybindings append. Generated files are overwritten on rerun.
  The script uses Linux paths. Over SSH, if `~/.cursor-server/data/Machine`
  exists, Cursor settings go there. Configure keybindings on the client.
- **Sublime Text** — `sublime-text-setting.py` contains JSON preferences.

## Update script

`update-all` differs per machine, so this repo keeps the prompt that generates
it. After installing, start a coding agent in this checkout and tell it:
`Follow prompts/update-all.md`. It writes `~/bin/update-all` and a weekly login
reminder. It does not run the updates.

## Standalone tools

Run the [`bin/`](bin/) tools by path. Start the patch and build helpers
from the corresponding source root.

- `kernel-submit-helper` and `iproute2-submit-helper` use Python 3 to format
  `main..HEAD` from a feature branch into `patches-<branch>/`.
  Regenerating a revision can overwrite patches. Cover letter backups
  start at `.bak`. Review the printed
  `git send-email` command and use its explicit file list to exclude older
  revisions. Neither helper sends mail.
- `build-debug-kernel.sh` configures and builds with virtme-ng. Pass
  `config` or `build` for one step. All modes create a missing `.config`.
- `sync-chromium.sh` expects `~/google_work/chromium/src`, detaches HEAD at
  `origin/main` and runs `gclient sync -D --force`.
- `enable_ap.sh AP_IF WAN_IF AP_IP` sets the AP address, restarts hostapd and
  dnsmasq, and adds firewall rules that share the WAN link with the AP's /24.
  Configure hostapd and dnsmasq and enable `net.ipv4.ip_forward` first.

## License

[MIT](LICENSE). `.zshrc` marks two short snippets from Powerlevel10k and Yazi,
which are also MIT licensed.
