#!/bin/bash
#
# install-all.sh
# Wrapper to run the configuration, Python and plugin installation scripts for the current user.
#

set -e

CDPATH= cd -- "$(dirname "$0")"

echo "Starting full installation to home directory..."

echo "=== Running install-config.sh ==="
./lib/install-config.sh

echo "=== Running install-python.sh ==="
./lib/install-python.sh

echo "=== Running install-plugin.sh ==="
./lib/install-plugin.sh

echo "=== All installations completed successfully! ==="