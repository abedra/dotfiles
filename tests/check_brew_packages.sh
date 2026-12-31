#!/usr/bin/env bash
# Checks on macOS that every package the installer asks Homebrew for resolves.

set -o nounset
set -o pipefail

LIST="$(dirname "${BASH_SOURCE[0]}")/../mac/packages.list"
MISSING=()

# Arguments: the kind (formula or cask, or empty for either) and the name.
function check_package {
  local KIND="$1"
  local NAME="$2"
  local FLAG=()
  if [ -n "$KIND" ]; then
    FLAG=("--$KIND")
  fi
  echo "Checking $NAME"
  # A name with two slashes is in a third-party tap: user/repository/name.
  if [[ "$NAME" == */*/* ]] && ! brew tap "${NAME%/*}"; then
    MISSING+=("$NAME")
    return
  fi
  # bash 3.2 treats an empty array as unset, hence the ${FLAG[@]+...} form.
  if brew info ${FLAG[@]+"${FLAG[@]}"} "$NAME" >/dev/null; then
    return
  fi
  # Homebrew refuses an untrusted third-party item. Trust only that one.
  if [[ "$NAME" == */*/* ]] && brew trust "--${KIND:-formula}" "$NAME" &&
    brew info ${FLAG[@]+"${FLAG[@]}"} "$NAME" >/dev/null; then
    return
  fi
  MISSING+=("$NAME")
}

if [ ! -s "$LIST" ]; then
  echo "Package list is missing or empty: $LIST" >&2
  exit 1
fi

# Read on descriptor 3 so that brew cannot consume the list.
while read -r PACKAGE <&3; do
  check_package "" "$PACKAGE"
done 3< <(xargs -n 1 <"$LIST")
check_package cask nikitabobko/tap/aerospace

if [ "${#MISSING[@]}" -gt 0 ]; then
  echo "These packages do not resolve:" >&2
  printf '  %s\n' "${MISSING[@]}" >&2
  exit 1
fi
echo "All packages resolve"
