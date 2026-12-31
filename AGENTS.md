# Rules for this repository

## Layout
- `install.sh` runs the steps. `functions.sh` defines them, including the links.
- `.zshrc`, `.gitconfig`, `.tmux.conf` and `config/` are the configs.
- `mac/packages.list` and `ubuntu/packages.list` are the packages.
- `tests/`, `Makefile`, `docker/ubuntu/Dockerfile` and `.github/workflows/ci.yml` validate changes.
- `config/ai/AGENTS.md` is shipped to the user's machine. It is not this repository's rules; change it only when asked to change those personal rules.

## Before finishing
- Run `make check`.
- If you changed the installer (`install.sh`, `functions.sh`), the Dockerfile or a package list, also run `make build verify`.

## Scripts
- They must run on macOS bash 3.2, pass ShellCheck and quote expansions.
- The installer must stay idempotent: a second run succeeds, changes nothing in the repo and backs up none of its own links.
- Never delete or overwrite a user's files. Link with `link_with_backup`, which uses the `backup` helper.
- Do not call a step from `if`, `&&` or `||`: that disables `errexit` inside it.
- Never run `install.sh` against the real `HOME` to test it. Use `tests/install_test.sh` (`make test`) or the image (`make build verify`).
- Stub any new command that installs or downloads in `tests/install_test.sh`.

## Adding a config
- Link it in `functions.sh`: `link_dotfiles`, or `link_desktop_configs` for desktop apps.
- Test the link in `tests/install_test.sh`. A new top-level file also goes in the list that `new_case` copies.
- Check it in `tests/verify_install.sh` if the image installs it, and parse it in `tests/check_config.sh` if a parser is available.
- Add it to `README.md`.
