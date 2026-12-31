#!/usr/bin/env bash

DOTFILES="$(CDPATH='' cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export DOTFILES

RESET='\033[0;0m'
RED='\033[1;31m'
GREEN='\033[1;32m'

CONFIG_DIR="$HOME/.config"
LOG_FILE="$DOTFILES/install.log"
LOCALRC_FILE="$HOME/.localrc"
NVIM_DIR="$HOME/.config/nvim"
TPM_DIR="$HOME/.tmux/plugins/tpm"

# The step in progress. report_failure names it if the script exits early.
CURRENT_STEP=""

function setup_logging {
  CURRENT_STEP="Setting up logging"
  # Keeps the console for report_failure: the trap can run while the failed
  # command's redirect to the log is still in effect.
  exec 3>&1
  trap report_failure EXIT
  : >"$LOG_FILE"
}

# Steps must not be called from an if, && or || context: that disables errexit
# inside them, and a failure would go unnoticed.
function start_step {
  CURRENT_STEP="$1"
  printf '%-31s ' "$CURRENT_STEP"
}

function finish_step {
  printf '%b[INSTALLED]%b\n' "$GREEN" "$RESET"
}

function report_failure {
  local STATUS=$?
  if [ -n "$CURRENT_STEP" ]; then
    printf '\n%b[FAILED]%b %s - see %s\n' "$RED" "$RESET" "$CURRENT_STEP" "$LOG_FILE" >&3
    # bash 3.2 can report status 0 here after a nounset error
    if [ "$STATUS" -eq 0 ]; then
      STATUS=1
    fi
  fi
  exit "$STATUS"
}

# For an unsupported platform, where there is no step or log to point to.
function die {
  CURRENT_STEP=""
  printf '%s\n' "$1"
  exit 1
}

# Removes a symlink. Moves anything else to the first free backup name.
function backup {
  local TARGET="$1"
  local BACKUP="$TARGET.bak"
  local NUMBER=1
  if [ -L "$TARGET" ]; then
    rm "$TARGET"
  elif [ -e "$TARGET" ]; then
    while [ -e "$BACKUP" ] || [ -L "$BACKUP" ]; do
      BACKUP="$TARGET.bak.$NUMBER"
      NUMBER=$((NUMBER + 1))
    done
    mv "$TARGET" "$BACKUP"
  fi
}

function link_with_backup {
  local SOURCE="$DOTFILES/$1"
  local TARGET="$2"
  mkdir -p "$(dirname "$TARGET")"
  backup "$TARGET"
  ln -s "$SOURCE" "$TARGET"
}

function link_ai_rules {
  local TARGET
  for TARGET in "$HOME/.claude/CLAUDE.md" "$HOME/.codex/AGENTS.md"; do
    link_with_backup config/ai/AGENTS.md "$TARGET"
  done
}

function link_dotfiles {
  local FILENAME
  start_step "Linking config files"
  for FILENAME in .gitconfig .tmux.conf .zshrc; do
    link_with_backup "$FILENAME" "$HOME/$FILENAME"
  done
  link_ai_rules
  link_with_backup config/starship/starship.toml "$CONFIG_DIR/starship.toml"
  create_localrc
  finish_step
}

function link_desktop_configs {
  start_step "Linking desktop configs"
  link_with_backup config/wezterm "$CONFIG_DIR/wezterm"
  link_with_backup config/ghostty "$CONFIG_DIR/ghostty"
  finish_step
}

function repeat {
  local i
  for ((i = 0; i < $2; i++)); do printf '%s' "$1"; done
}

function detect_distro {
  local OS_RELEASE="${OS_RELEASE_FILE:-/etc/os-release}"
  if [ ! -f "$OS_RELEASE" ]; then
    die "Unable to detect OS Distro"
  fi
  # shellcheck source=/dev/null
  DISTRO="$(. "$OS_RELEASE" && printf '%s' "${NAME:-}")"
}

function install_starship {
  start_step "Installing starship"
  mkdir -p "$HOME/.local/bin"
  curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b "$HOME/.local/bin" >>"$LOG_FILE" 2>&1
  finish_step
}

function install_packages {
  local PACKAGE_LIST="$1"
  if [[ "$OSTYPE" == "linux-gnu"* ]]; then
    detect_distro
    if [ "$DISTRO" != "Ubuntu" ]; then
      die "Unsupported Linux distribution: ${DISTRO:-unknown}"
    fi
    start_step "Installing packages for $DISTRO"
    {
      sudo apt-get update -y
      xargs sudo apt-get install -y <"$DOTFILES/ubuntu/$PACKAGE_LIST"
    } >>"$LOG_FILE" 2>&1
    finish_step
    install_starship
  elif [[ "$OSTYPE" == "darwin"* ]]; then
    start_step "Installing packages for $OSTYPE"
    xargs brew install <"$DOTFILES/mac/$PACKAGE_LIST" >>"$LOG_FILE" 2>&1
    finish_step
    install_aerospace
  else
    die "Unsupported operating system: $OSTYPE"
  fi
}

function validate_requirements {
  local REQUIREMENT
  for REQUIREMENT in git zsh curl; do
    start_step "Checking for $REQUIREMENT"
    if ! command -v "$REQUIREMENT" &>/dev/null; then
      printf '\nInstall all required programs and try again'
      exit 1
    fi
    finish_step
  done
}

function install_zsh_plugins {
  start_step "Installing zsh plugins"
  mkdir -p "$HOME/.zsh"
  if [ ! -d "$HOME/.zsh/zsh-autosuggestions" ]; then
    git clone https://github.com/zsh-users/zsh-autosuggestions "$HOME/.zsh/zsh-autosuggestions" >>"$LOG_FILE" 2>&1
  fi
  if [ ! -d "$HOME/.zsh/zsh-syntax-highlighting" ]; then
    git clone https://github.com/zsh-users/zsh-syntax-highlighting.git "$HOME/.zsh/zsh-syntax-highlighting" >>"$LOG_FILE" 2>&1
  fi
  finish_step
}

function install_lazyvim {
  start_step "Installing lazyvim"
  if [ ! -d "$NVIM_DIR" ]; then
    git clone https://github.com/LazyVim/starter "$NVIM_DIR" >>"$LOG_FILE" 2>&1
    rm -rf "$NVIM_DIR/.git"
  fi
  finish_step
}

function install_tpm {
  start_step "Installing tmux plugin manager"
  if [ ! -d "$TPM_DIR" ]; then
    mkdir -p "$(dirname "$TPM_DIR")"
    git clone https://github.com/tmux-plugins/tpm "$TPM_DIR" >>"$LOG_FILE" 2>&1
  fi
  finish_step
}

function install_scm_breeze {
  local EMPTY_ZDOTDIR
  start_step "Installing scm_breeze"
  if [ ! -d "$HOME/.scm_breeze" ]; then
    git clone https://github.com/ndbroadbent/scm_breeze.git "$HOME/.scm_breeze" >>"$LOG_FILE" 2>&1
  fi
  # Checked separately so that a rerun finishes an install that failed.
  if [ ! -e "$HOME/.git.scmbrc" ]; then
    # Our .zshrc already loads SCM Breeze. Point the installer at an empty
    # directory so that it does not append to the linked file.
    EMPTY_ZDOTDIR="$(mktemp -d)"
    ZDOTDIR="$EMPTY_ZDOTDIR" bash "$HOME/.scm_breeze/install.sh" >>"$LOG_FILE" 2>&1
    rm -rf "$EMPTY_ZDOTDIR"
  fi
  finish_step
}

function install_aerospace {
  start_step "Installing aerospace"
  brew install --cask nikitabobko/tap/aerospace >>"$LOG_FILE" 2>&1
  finish_step
}

function create_localrc {
  touch "$LOCALRC_FILE"
}

function create_required_directories {
  start_step "Creating directories"
  mkdir -p "$CONFIG_DIR"
  finish_step
}

function footer {
  CURRENT_STEP=""
  repeat "-" 35
  printf '\nInstall complete. All logs have been saved to %s\n' "$LOG_FILE"
}
