#!/usr/bin/env bash
# Parses the config files, so that a syntax error fails before it is installed.

set -o nounset
set -o errexit

cd "$(dirname "${BASH_SOURCE[0]}")/.."

echo "Checking .zshrc"
zsh -n .zshrc

echo "Checking TOML configs"
python3 - config/starship/starship.toml config/aerospace/aerospace.toml <<'PYTHON'
import sys
import tomllib

for path in sys.argv[1:]:
    try:
        with open(path, "rb") as config:
            tomllib.load(config)
    except (OSError, tomllib.TOMLDecodeError) as error:
        sys.exit(f"{path}: {error}")
PYTHON

echo "Checking .gitconfig"
git config --file .gitconfig --list >/dev/null
