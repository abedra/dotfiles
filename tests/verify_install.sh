#!/usr/bin/env bash
# Checks an installed machine. Run it inside the image that "make build" creates.

set -o nounset
set -o pipefail

PATH="$HOME/.local/bin:$PATH"
FAILURES=0

function fail {
  echo "FAIL: $1" >&2
  FAILURES=$((FAILURES + 1))
}

echo "Checking links"
for FILE in .gitconfig .tmux.conf .zshrc .config/starship.toml .claude/CLAUDE.md .codex/AGENTS.md; do
  if [ ! -L "$HOME/$FILE" ]; then
    fail "$HOME/$FILE is not a symlink"
  elif [ ! -e "$HOME/$FILE" ]; then
    fail "$HOME/$FILE is a broken symlink"
  fi
done

echo "Checking tools"
for TOOL in git zsh tmux nvim curl rg starship; do
  command -v "$TOOL" >/dev/null || fail "$TOOL is not available"
done
for FILE in .git.scmbrc .tmux/plugins/tpm .config/nvim; do
  [ -e "$HOME/$FILE" ] || fail "$HOME/$FILE does not exist"
done

echo "Checking zsh startup"
# zsh carries on after most errors in .zshrc, so the exit status is not enough.
if ! ERRORS="$(zsh -ic exit 2>&1 >/dev/null)"; then
  fail "zsh -ic exit failed: $ERRORS"
elif grep -Eiq 'command not found|no such file|parse error' <<<"$ERRORS"; then
  fail "zsh reported errors: $ERRORS"
fi

echo "Checking tmux config"
# tmux needs a terminal type that has a terminfo entry.
if [ -z "${TERM:-}" ] || [ "$TERM" = "dumb" ]; then
  export TERM=xterm-256color
fi
# Starts without a config, so that only source-file reports on ours.
if ! ERRORS="$(tmux -L verify -f /dev/null new-session -d 2>&1)"; then
  fail "tmux did not start: $ERRORS"
else
  if ! ERRORS="$(tmux -L verify source-file "$HOME/.tmux.conf" 2>&1)"; then
    fail "tmux could not load ~/.tmux.conf: $ERRORS"
  fi
  tmux -L verify kill-server
fi

if [ "$FAILURES" -gt 0 ]; then
  echo "$FAILURES check(s) failed" >&2
  exit 1
fi
echo "Installation verified"
