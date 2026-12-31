#!/usr/bin/env bash
# Runs install.sh against a copy of the repo, with a temporary HOME and stubs
# for everything that would install packages or use the network.

set -o nounset
set -o errexit
set -o pipefail

SOURCE_DIR="$(CDPATH='' cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles test.XXXXXX")"
WORK="$(CDPATH='' cd "$WORK" && pwd)"
trap 'rm -rf "$WORK"' EXIT

STUBS="$WORK/stubs"
CASE=""
CASE_NUMBER=0
STATUS=0

# --- stubs ------------------------------------------------------------------

# Every stub records its call, and fails if the call matches $FAIL_ON.
function write_stub {
  local NAME="$1"
  {
    printf '#!/usr/bin/env bash\nNAME=%s\n' "$NAME"
    cat <<'PREAMBLE'
printf '%s %s\n' "$NAME" "$*" >>"$CALLS"
if [ -n "${FAIL_ON:-}" ] && [[ "$NAME $*" == *"$FAIL_ON"* ]]; then exit 1; fi
PREAMBLE
    cat
  } >"$STUBS/$NAME"
  chmod +x "$STUBS/$NAME"
}

mkdir -p "$STUBS"

write_stub sudo <<'STUB'
"$@"
STUB
write_stub apt-get </dev/null
write_stub brew </dev/null
write_stub zsh </dev/null
# Prints a fake starship installer.
write_stub curl <<'STUB'
echo 'echo "starship-installer $*" >>"$CALLS"'
STUB
write_stub git <<'STUB'
[ "$1" = "clone" ] || exit 0
mkdir -p "$3/.git"
if [[ "$2" == *scm_breeze* ]]; then
  cat >"$3/install.sh" <<'INSTALLER'
# Like upstream's installer, this needs bash and appends to a non-empty .zshrc.
if [ -z "${BASH_VERSION:-}" ] || shopt -oq posix; then exit 1; fi
if [ "${FAIL_ON:-}" = "scm_breeze-installer" ]; then exit 1; fi
if [ -z "${ZDOTDIR:-}" ] || [ -n "$(ls -A "$ZDOTDIR")" ]; then exit 1; fi
if [ -s "$ZDOTDIR/.zshrc" ]; then echo "appended" >>"$ZDOTDIR/.zshrc"; fi
touch "$HOME/.git.scmbrc"
INSTALLER
fi
STUB

# --- helpers ----------------------------------------------------------------

function new_case {
  CASE="$1"
  CASE_NUMBER=$((CASE_NUMBER + 1))
  local DIR="$WORK/case $CASE_NUMBER"
  REPO="$DIR/dot files"
  TEST_HOME="$DIR/home dir"
  CALLS="$DIR/calls"
  OUTPUT="$DIR/output"
  OS_RELEASE="$DIR/os-release"
  mkdir -p "$REPO" "$TEST_HOME" "$DIR/elsewhere" "$DIR/tmp"
  local ITEM
  for ITEM in install.sh functions.sh .gitconfig .tmux.conf .zshrc config mac ubuntu; do
    cp -R "$SOURCE_DIR/$ITEM" "$REPO/$ITEM"
  done
  echo 'NAME="Ubuntu"' >"$OS_RELEASE"
  : >"$CALLS"
  echo "- $CASE"
}

# Runs the installer from outside the repo. Arguments are extra VAR=value pairs,
# which override the defaults.
function run_install {
  STATUS=0
  (
    cd "$REPO/../elsewhere"
    env -i \
      HOME="$TEST_HOME" \
      PATH="$STUBS:$PATH" \
      TMPDIR="$REPO/../tmp" \
      CALLS="$CALLS" \
      OSTYPE=linux-gnu \
      OS_RELEASE_FILE="$OS_RELEASE" \
      "$@" \
      "$BASH" "$REPO/install.sh"
  ) >"$OUTPUT" 2>&1 || STATUS=$?
}

function fail {
  echo "FAIL: $CASE: $1" >&2
  echo "--- installer output ---" >&2
  cat "$OUTPUT" >&2
  echo "--- calls ---" >&2
  cat "$CALLS" >&2
  echo "--- log ---" >&2
  cat "$REPO/install.log" >&2 || true
  exit 1
}

function assert_success {
  [ "$STATUS" -eq 0 ] || fail "expected success, got status $STATUS"
  grep -q "Install complete" "$OUTPUT" || fail "no completion message"
  ! grep -q "FAILED" "$OUTPUT" || fail "successful run reported a failure"
}

function assert_failed_step {
  [ "$STATUS" -ne 0 ] || fail "expected a non-zero status"
  grep -F "[FAILED]" "$OUTPUT" | grep -F "$1" | grep -F "$REPO/install.log" >/dev/null ||
    fail "no [FAILED] line naming '$1' and the log"
  ! grep -q "Install complete" "$OUTPUT" || fail "claimed completion after a failure"
}

function assert_link {
  local TARGET="$TEST_HOME/$1"
  [ -L "$TARGET" ] || fail "$1 is not a symlink"
  [ "$(readlink "$TARGET")" = "$REPO/$2" ] || fail "$1 points to $(readlink "$TARGET")"
  [ -e "$TARGET" ] || fail "$1 is broken"
}

function assert_default_links {
  assert_link .gitconfig .gitconfig
  assert_link .tmux.conf .tmux.conf
  assert_link .zshrc .zshrc
  assert_link .claude/CLAUDE.md config/ai/AGENTS.md
  assert_link .codex/AGENTS.md config/ai/AGENTS.md
  assert_link .config/starship.toml config/starship/starship.toml
}

function assert_content {
  if [ -L "$TEST_HOME/$1" ] || [ ! -f "$TEST_HOME/$1" ]; then
    fail "$1 is not a regular file"
  fi
  [ "$(cat "$TEST_HOME/$1")" = "$2" ] || fail "$1 does not contain '$2'"
}

function assert_calls {
  local COUNT
  COUNT="$(grep -c -- "$2" "$CALLS" || true)"
  [ "$COUNT" -eq "$1" ] || fail "expected $1 calls matching '$2', got $COUNT"
}

function assert_repo_unchanged {
  local ITEM
  for ITEM in install.sh functions.sh .gitconfig .tmux.conf .zshrc config mac ubuntu; do
    diff -r "$SOURCE_DIR/$ITEM" "$REPO/$ITEM" >/dev/null || fail "$ITEM changed in the repo"
  done
}

function assert_no_backups {
  [ -z "$(find "$TEST_HOME" -name '*.bak*')" ] || fail "unexpected backups"
}

# --- cases ------------------------------------------------------------------

new_case "fresh Ubuntu install, run from another directory, then a second run"
run_install
assert_success
assert_default_links
[ -f "$TEST_HOME/.localrc" ] || fail ".localrc not created"
[ -f "$TEST_HOME/.git.scmbrc" ] || fail ".git.scmbrc not created"
[ -d "$TEST_HOME/.tmux/plugins/tpm" ] || fail "tpm not installed"
[ -d "$TEST_HOME/.config/nvim" ] || fail "lazyvim not cloned"
[ ! -e "$TEST_HOME/.config/nvim/.git" ] || fail "lazyvim .git not removed"
[ ! -e "$TEST_HOME/.config/wezterm" ] || fail "wezterm linked without DESKTOP"
[ ! -e "$TEST_HOME/.config/ghostty" ] || fail "ghostty linked without DESKTOP"
[ -z "$(ls -A "$REPO/../tmp")" ] || fail "temporary ZDOTDIR left behind"
assert_calls 1 "^apt-get update -y"
assert_calls 1 "^sudo apt-get install -y git zsh"
assert_calls 1 "curl -fsSL https://starship.rs/install.sh"
assert_calls 1 "starship-installer -y -b $TEST_HOME/.local/bin"
assert_calls 0 "brew "
run_install
assert_success
assert_default_links
assert_no_backups
assert_repo_unchanged
assert_calls 5 "git clone"

new_case "a linked .zshrc is not appended to by the scm_breeze installer"
ln -s "$REPO/.zshrc" "$TEST_HOME/.zshrc"
run_install
assert_success
assert_repo_unchanged

new_case "DESKTOP=true links wezterm and ghostty, twice"
run_install DESKTOP=true
assert_success
run_install DESKTOP=true
assert_success
assert_default_links
assert_link .config/wezterm config/wezterm
assert_link .config/ghostty config/ghostty
assert_no_backups
assert_repo_unchanged

new_case "DESKTOP=false leaves existing desktop configs alone"
mkdir -p "$TEST_HOME/.config/wezterm"
echo mine >"$TEST_HOME/.config/wezterm/wezterm.lua"
run_install DESKTOP=false
assert_success
assert_content .config/wezterm/wezterm.lua mine
assert_no_backups

new_case "existing files and directories are backed up, keeping earlier backups"
mkdir -p "$TEST_HOME/.config/wezterm" "$TEST_HOME/.config/ghostty" "$TEST_HOME/.claude" "$TEST_HOME/.codex"
for FILE in .gitconfig .tmux.conf .zshrc .claude/CLAUDE.md .codex/AGENTS.md .config/starship.toml \
  .config/wezterm/own .config/ghostty/own; do
  echo "old $FILE" >"$TEST_HOME/$FILE"
done
echo "first backup" >"$TEST_HOME/.zshrc.bak"
echo "second backup" >"$TEST_HOME/.zshrc.bak.1"
mkdir "$TEST_HOME/.config/ghostty.bak"
echo "earlier" >"$TEST_HOME/.config/ghostty.bak/own"
run_install DESKTOP=true
assert_success
assert_default_links
assert_link .config/wezterm config/wezterm
assert_link .config/ghostty config/ghostty
for FILE in .gitconfig .tmux.conf .claude/CLAUDE.md .codex/AGENTS.md .config/starship.toml; do
  assert_content "$FILE.bak" "old $FILE"
done
assert_content .zshrc.bak "first backup"
assert_content .zshrc.bak.1 "second backup"
assert_content .zshrc.bak.2 "old .zshrc"
assert_content .config/wezterm.bak/own "old .config/wezterm/own"
assert_content .config/ghostty.bak/own "earlier"
assert_content .config/ghostty.bak.1/own "old .config/ghostty/own"
assert_repo_unchanged

new_case "a foreign symlink is replaced without touching what it points to"
mkdir "$TEST_HOME/other"
echo keep >"$TEST_HOME/other/file"
ln -s "$TEST_HOME/other/file" "$TEST_HOME/.gitconfig"
run_install
assert_success
assert_link .gitconfig .gitconfig
assert_content other/file keep
assert_no_backups

new_case "existing ~/.tmux without the plugin manager"
mkdir -p "$TEST_HOME/.tmux"
run_install
assert_success
[ -d "$TEST_HOME/.tmux/plugins/tpm" ] || fail "tpm not installed"

new_case "macOS install"
run_install OSTYPE=darwin25 OS_RELEASE_FILE=/nonexistent
assert_success
assert_default_links
assert_calls 1 "brew install tmux"
assert_calls 1 "brew install --cask nikitabobko/tap/aerospace"
grep "^brew install tmux" "$CALLS" | grep -F " neovim " | grep -F " tree-sitter-cli " |
  grep -F " felixkratz/formulae/sketchybar " | grep -F " starship" >/dev/null || fail "package list"
assert_calls 0 "apt-get"
assert_calls 0 "sudo"
assert_calls 0 "^curl"
assert_calls 0 "starship-installer"

# Each entry: platform, the call that fails, the step that must be reported.
while IFS='|' read -r PLATFORM FAILING STEP; do
  new_case "failing step: $FAILING"
  run_install OSTYPE="$PLATFORM" FAIL_ON="$FAILING"
  assert_failed_step "$STEP"
done <<'CASES'
linux-gnu|apt-get update|Installing packages for Ubuntu
linux-gnu|apt-get install|Installing packages for Ubuntu
linux-gnu|curl -fsSL|Installing starship
linux-gnu|zsh-autosuggestions|Installing zsh plugins
linux-gnu|LazyVim|Installing lazyvim
linux-gnu|tmux-plugins|Installing tmux plugin manager
linux-gnu|scm_breeze.git|Installing scm_breeze
linux-gnu|scm_breeze-installer|Installing scm_breeze
darwin|brew install tmux|Installing packages for darwin
darwin|brew install --cask|Installing aerospace
CASES

new_case "a rerun finishes a failed scm_breeze install"
run_install FAIL_ON=scm_breeze-installer
assert_failed_step "Installing scm_breeze"
run_install
assert_success
[ -f "$TEST_HOME/.git.scmbrc" ] || fail ".git.scmbrc not created"

new_case "failing link step"
echo "not a directory" >"$TEST_HOME/.codex"
run_install
assert_failed_step "Linking config files"
assert_content .codex "not a directory"

new_case "unsupported operating system"
run_install OSTYPE=freebsd14
[ "$STATUS" -eq 1 ] || fail "expected status 1, got $STATUS"
grep -qF "Unsupported operating system: freebsd14" "$OUTPUT" || fail "no message"
[ ! -s "$CALLS" ] || fail "something ran"

new_case "unsupported Linux distribution"
echo 'NAME="Fedora Linux"' >"$OS_RELEASE"
run_install
[ "$STATUS" -eq 1 ] || fail "expected status 1, got $STATUS"
grep -qF "Unsupported Linux distribution: Fedora Linux" "$OUTPUT" || fail "no message"
[ ! -s "$CALLS" ] || fail "something ran"

new_case "missing os-release"
run_install OS_RELEASE_FILE=/nonexistent
[ "$STATUS" -eq 1 ] || fail "expected status 1, got $STATUS"
grep -qF "Unable to detect OS Distro" "$OUTPUT" || fail "no message"
[ ! -s "$CALLS" ] || fail "something ran"

echo "All installer tests passed"
