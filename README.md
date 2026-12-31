# dotfiles

My macOS and Ubuntu setup: configuration files and a script that installs them.

## What is configured

| Tool | Files | Linked by the installer |
| --- | --- | --- |
| zsh | `.zshrc` | Yes |
| git (includes my name and email) | `.gitconfig` | Yes |
| tmux | `.tmux.conf` | Yes |
| starship | `config/starship/starship.toml` | Yes |
| LazyVim | none: the [starter](https://github.com/LazyVim/starter) is cloned | No |
| WezTerm | `config/wezterm/` | With `DESKTOP=true` |
| Ghostty | `config/ghostty/` | With `DESKTOP=true` |
| AeroSpace (macOS) | `config/aerospace/aerospace.toml` | No, see [Manual steps](#manual-steps) |
| Wallpapers | `config/wallpaper/` | No, set them in your system settings |
| AI assistant rules | `config/ai/AGENTS.md` | Yes, see [AI rules](#ai-rules) |

## Supported platforms

* **Ubuntu.** You need `sudo` and `git`. Other distributions, including Ubuntu derivatives with a different name, are rejected.
* **macOS.** You need [Homebrew](https://brew.sh).

## Install

The installer links to the files in your checkout, so clone it somewhere you will keep it:

```sh
git clone https://github.com/abedra/dotfiles.git
cd dotfiles
./install.sh
```

To also link the WezTerm and Ghostty configs:

```sh
DESKTOP=true ./install.sh
```

`DESKTOP=true` only links configs. It does not install Ghostty, and WezTerm is installed by the macOS package list with or without it, but not on Ubuntu.

You can run the installer again. It skips what is already cloned and recreates its links.

On Ubuntu, read [Neovim on Ubuntu](#neovim-on-ubuntu) first.

## What it installs

* **Ubuntu:** the packages in [`ubuntu/packages.list`](ubuntu/packages.list) with `apt-get`, and starship into `~/.local/bin` with its [install script](https://starship.rs/install.sh).
* **macOS:** the packages in [`mac/packages.list`](mac/packages.list), including starship, and AeroSpace with Homebrew.
* **Both:**
  * zsh-autosuggestions and zsh-syntax-highlighting in `~/.zsh/`
  * the LazyVim starter in `~/.config/nvim`, only if that directory does not exist
  * the tmux plugin manager in `~/.tmux/plugins/tpm`
  * SCM Breeze in `~/.scm_breeze`. When `~/.git.scmbrc` is missing, its installer runs. That creates the file and adds a line that loads SCM Breeze to `~/.bashrc` and `~/.bash_profile`, if they exist and are not empty.

## What it links

| Link | Points to |
| --- | --- |
| `~/.gitconfig` | `.gitconfig` |
| `~/.tmux.conf` | `.tmux.conf` |
| `~/.zshrc` | `.zshrc` |
| `~/.config/starship.toml` | `config/starship/starship.toml` |
| `~/.claude/CLAUDE.md` | `config/ai/AGENTS.md` |
| `~/.codex/AGENTS.md` | `config/ai/AGENTS.md` |
| `~/.config/wezterm` (`DESKTOP=true`) | `config/wezterm` |
| `~/.config/ghostty` (`DESKTOP=true`) | `config/ghostty` |

### Backups

A real file or directory at one of these paths is renamed to `<name>.bak`. If that name is taken, the installer uses `<name>.bak.1`, `<name>.bak.2` and so on, so earlier backups are kept. A symlink at one of these paths is replaced without a backup; what it pointed to is not touched.

### Machine-specific settings

Put settings for one machine in `~/.localrc`. The installer creates it if it is missing, and `.zshrc` loads it.

### Log

Command output goes to `install.log` in the root of the checkout. Each run overwrites it. If a step fails, the installer prints `[FAILED]`, the step's name and the log's path, then exits with a non-zero status.

## Manual steps

**Make zsh your shell (Ubuntu).** The installer does not change your login shell. Log out and in again after this:

```sh
chsh -s "$(command -v zsh)"
```

**Install the tmux plugins.** Start tmux and press `C-j I` (the prefix is `C-j`, then a capital `I`).

**Install a font.** The terminal configs and the prompt use glyphs from a [Nerd Font](https://www.nerdfonts.com/font-downloads). Install JetBrainsMono Nerd Font yourself; the installer does not. In a terminal other than WezTerm or Ghostty, also select it in the terminal's settings.

**Link the AeroSpace config (macOS).** From the root of the checkout:

```sh
ln -s "$PWD/config/aerospace/aerospace.toml" ~/.aerospace.toml
```

If `~/.aerospace.toml` already exists, the command fails and leaves it alone. Move it out of the way first.

### Neovim on Ubuntu

LazyVim needs Neovim 0.11.2 or later, and the package in Ubuntu's own repositories may be older. The [Docker image](docker/ubuntu/Dockerfile) uses the `neovim-ppa/unstable` PPA, which holds development builds. To do the same, run this before the installer:

```sh
sudo apt-get update
sudo apt-get install -y software-properties-common
sudo add-apt-repository -y ppa:neovim-ppa/unstable
```

## Validating changes

| Command | What it does | Needs |
| --- | --- | --- |
| `make check` | `make lint` (shell syntax, ShellCheck, `.zshrc`, TOML and `.gitconfig` parsing) and `make test` (installer tests with a temporary `HOME` and stubbed commands) | make, git, ShellCheck, zsh, Python 3.11+ |
| `make build` | Builds the `ubuntu-dots` image by running the installer | Docker, network |
| `make verify` | Checks links, tools, and that zsh and tmux load their configs in the image | Docker, `make build` first |
| `make run-ubuntu` | Opens zsh in the image | Docker, `make build` first |

[CI](.github/workflows/ci.yml) runs on pull requests and on pushes to `master`:

* `make lint` on Ubuntu
* `make test` on Ubuntu and on macOS with its bash 3.2
* `make build` and `make verify` on Ubuntu
* `bash tests/check_brew_packages.sh` on macOS, which checks that the Homebrew package names resolve

## AI rules

This repository has two `AGENTS.md` files:

* [`config/ai/AGENTS.md`](config/ai/AGENTS.md) holds my personal rules for AI coding assistants. The installer links it to `~/.claude/CLAUDE.md` (Claude Code) and `~/.codex/AGENTS.md` (Codex), with the [backup behaviour](#backups) above.
* [`AGENTS.md`](AGENTS.md) holds the rules for assistants changing this repository. The installer does not link it.
