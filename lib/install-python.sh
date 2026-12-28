#!/bin/bash
#
# install-python.sh
# Install uv, a default Python environment and Python command-line tools.
# Leaves the system Python alone. Safe to rerun.
#
# Distributed under terms of the MIT license.
#

set -eo pipefail

SCRIPT_DIR="$(CDPATH= cd -- "$(dirname "$0")" && pwd)"
# .zprofile puts this environment first on PATH
VENV_DIR="$HOME/.venvs/default"

export PATH="$HOME/.local/bin:$PATH"

if ! command -v uv &> /dev/null; then
  echo "Installing uv..."
  # .zprofile already adds ~/.local/bin, so keep the installer out of shell configs
  curl -LsSf https://astral.sh/uv/install.sh \
    | env UV_INSTALL_DIR="$HOME/.local/bin" UV_NO_MODIFY_PATH=1 sh
else
  echo "uv already installed."
fi

if [ ! -x "$VENV_DIR/bin/python" ]; then
  # Newest stable minor release uv knows. Without an explicit version, uv would
  # reuse any managed Python already installed, even an old one.
  PYTHON_VERSION="$(uv python list --managed-python \
    | awk -F'[-.]' '!v && /^cpython-[0-9]+\.[0-9]+\.[0-9]+-/ { v = $2 "." $3 } END { print v }')"
  echo "Creating default Python ${PYTHON_VERSION:?no stable Python found} environment in $VENV_DIR..."
  uv venv --managed-python --python "$PYTHON_VERSION" "$VENV_DIR"
else
  echo "Default Python environment already exists."
fi

# An interrupted `uv venv` can leave a python that is really the base interpreter
if ! "$VENV_DIR/bin/python" -c 'import sys; sys.exit(sys.prefix == sys.base_prefix)'; then
  echo "Error: $VENV_DIR is not a working virtual environment. Remove it and rerun." >&2
  exit 1
fi

echo "Installing Python packages..."
uv pip install --python "$VENV_DIR/bin/python" -r "$SCRIPT_DIR/python-requirements.txt"

# Each tool gets its own environment, with its commands in ~/.local/bin
echo "Installing Python command-line tools..."
# hf: Hugging Face Hub CLI
uv tool install huggingface_hub
# markitdown: convert documents to Markdown, used by Claude skills
# onnxruntime, a dependency, has no Python 3.15 wheels yet, and none after 3.13
# for Intel Macs. The lower bound stops uv from silently falling back to 0.0.2.
uv tool install --python 3.13 'markitdown[pdf,docx,pptx,xlsx]>=0.1'

echo "Python setup done!"
