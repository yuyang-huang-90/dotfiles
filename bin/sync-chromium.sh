#!/usr/bin/env bash
set -euo pipefail

export PATH="$HOME/depot_tools:/usr/local/bin:/usr/bin:/bin"

cd "$HOME/google_work/chromium/src"

git fetch origin
git checkout --detach origin/main
gclient sync -D --force

echo "========== most recent commit =========="
git show -s --format="%cs - %s"
