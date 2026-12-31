#!/usr/bin/env bash

set -o nounset
set -o errexit
set -o pipefail

# shellcheck source=functions.sh
source "$(dirname "${BASH_SOURCE[0]}")/functions.sh"

DESKTOP="${DESKTOP:-false}"

setup_logging
install_packages packages.list

validate_requirements

install_zsh_plugins
create_required_directories
install_lazyvim
install_tpm
install_scm_breeze

link_dotfiles
if [ "$DESKTOP" = "true" ]; then
  link_desktop_configs
fi

footer
