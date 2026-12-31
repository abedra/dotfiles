#!/usr/bin/env bash

set -o nounset
set -o errexit

source $(pwd)/functions.sh

DESKTOP="false"

setup_logging
install_packages packages.list

validate_requirements

install_zsh_plugins
create_required_directories
install_lazyvim
install_tpm
install_scm_breeze
install_starship

link_with_backup .gitconfig
link_with_backup .tmux.conf
link_with_backup .zshrc
link_ai_rules

replace_with_symlink config/starship/starship.toml $HOME/.config/starship.toml

create_localrc

if [ "$DESKTOP" == "true" ]; then
  replace_with_symlink config/wezterm $HOME/.config/wezterm
  replace_with_symlink config/ghostty $HOME/.config/ghostty
fi

footer
