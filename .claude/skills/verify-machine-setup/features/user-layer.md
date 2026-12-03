# Apply and update the user layer

After bootstrap, `chezmoi apply` writes the user's dotfiles and runs the user-layer hooks:
re-converge the system layer when `ansible/` changed, `mise install` when the mise config
changed, VS Code extensions, the gTile extension's schema, and GNOME settings (on the
workstation only, also user timers and, at every apply, the monitor extension's
installer). Day to day, `chezmoi update` pulls the repository and does the same.

## Sub-features

- `apply-dotfiles` writes the managed files into `~` (e.g. `~/.bashrc`, `~/.gitconfig`).
- `apply-hooks` runs the `run_onchange_` hooks once per change, in order (the user-timers hook and the every-apply `run_after_60` hook render empty off the workstation, so `ms-test` can't prove them).
- `apply-gnome` loads the GNOME settings into dconf (needs a session bus).
- `update-pull` `chezmoi update` pulls new commits and re-applies.
- `update-reconverge` a pulled change under `ansible/` re-runs `scripts/converge-system.sh`.

## How to get to it (user POV)

- README.md, "Fresh machine": sign in to 1Password, then `~/.local/bin/chezmoi apply`. The GNOME hook's own comment and error add "from a desktop terminal"; README doesn't say so.
- README.md, "Day to day": `chezmoi update`.

## Driving it with vm.sh

Preconditions:

- [bootstrap](./bootstrap.md) passed in this run.
- [converge-system](./converge-system.md) passes without `--skip-tags`: the apply's first hook is that converge.
- For `apply-gnome` as the user sees it, a desktop session for `tester` in the guest: **not available** — `"$H" launch` boots the VM headless and drives it over SSH. Until the harness can log `tester` into GNOME and run a command there, `apply-gnome` in the desktop session is `verified-unreachable`; the rest of the feature is reachable over SSH.

- **Apply.** Run the user layer. Run `"$H" drive chezmoi-apply '~/.local/bin/chezmoi apply'`. Expected from a desktop terminal: exit code `0`, `~/.bashrc` and `~/.gitconfig` managed (`~/.local/bin/chezmoi managed` lists them), `~/.local/share/gnome-shell/extensions/gTile@vibou` present. Over SSH, `DBUS_SESSION_BUS_ADDRESS` is set (the SSH login's own user bus, `unix:path=/run/user/1000/bus`), so the GNOME hook's `No session bus` guard does not stop it: it loads the settings into that bus's dconf. A pass over SSH proves the dotfiles and hooks, not the desktop-terminal path; report the GNOME settings as unverified in the user's desktop session.
- **Update.** After a successful apply, commit a change to the branch on the host, and pull it. Run `"$H" drive chezmoi-update '~/.local/bin/chezmoi update'`. Exit code `0`; `git -C ~/.local/share/chezmoi rev-parse HEAD` is the new commit; a change under `ansible/` shows a converge `PLAY RECAP` in the log. The share is the run's clone, so the new commit must reach it first (`git -C <run>/clone pull`, run dir from `"$H" evidence`).

## Gotchas

- 1Password is not needed on `ms-test`: every secret-bearing file is ignored on hosts other than the workstation (`home/.chezmoiignore`). On the workstation it is, and that path is never exercised in the VM.
- Don't substitute `dbus-run-session -- chezmoi apply` and report it as the user path: it is a different session from the user's desktop.
- The first apply starts with a full system converge (source `home/.chezmoiscripts/run_onchange_before_10-converge-system.sh.tmpl`, which chezmoi names `.chezmoiscripts/10-converge-system.sh` in its errors); a failing converge stops the apply with `chezmoi: .chezmoiscripts/10-converge-system.sh: exit status 2` before any dotfile is written. Prove [converge-system](./converge-system.md) passes without `--skip-tags` first.
- `run_onchange_` hooks run once per content change; a second apply that runs none of them is expected, not a failure.
- The VS Code extensions hook needs `code` from the system layer; apply before bootstrap fails there.
