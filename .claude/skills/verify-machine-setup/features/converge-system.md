# Converge the system layer

On a bootstrapped machine, `scripts/converge-system.sh` brings the system layer back to
what `ansible/` describes, for this host only. It is idempotent: a second run changes
nothing. With `--check --diff` it previews what it would change without changing it;
other arguments, such as `--tags`, pass through to Ansible. A host missing from the
inventory is refused before anything runs.

## Sub-features

- `converge-preview` `--check --diff` on a converged machine reports nothing to change.
- `converge-rerun` a plain re-run changes nothing and fails nothing.
- `converge-tags` `--tags ROLE` runs only that role.
- `converge-unknown-host` a hostname missing from `ansible/inventory/hosts.yml` is refused with a message.

## How to get to it (user POV)

- README.md, "Day to day": `scripts/converge-system.sh --check --diff`, from the repository (the chezmoi source, `~/.local/share/chezmoi`).
- `chezmoi apply` / `chezmoi update` run it when anything under `ansible/` changed (see [user-layer.md](./user-layer.md)).
- `bootstrap.sh` runs it at the end (see [bootstrap.md](./bootstrap.md)).

## Driving it with vm.sh

Preconditions:

- The [bootstrap](./bootstrap.md) recipe passed in this run (same launch), so the guest has Ansible and `~/.local/share/chezmoi` at the launched commit.
- `"$H" doctor` all `ok`.

- **Preview.** Ask what a converge would change. Run `"$H" drive converge-check 'cd ~/.local/share/chezmoi && scripts/converge-system.sh --check --diff'`. Exit code `0`; the `PLAY RECAP` line for `ms-test` has `changed=0 unreachable=0 failed=0`. Any `changed=` above 0 is a finding: the log's `--diff` output names the task.
- **Re-run.** Converge for real. Run `"$H" drive converge 'cd ~/.local/share/chezmoi && scripts/converge-system.sh'`. Exit code `0`; `PLAY RECAP` has `changed=0` and `failed=0`.
- **Tags.** Converge one role. Run `"$H" drive converge-tags 'cd ~/.local/share/chezmoi && scripts/converge-system.sh --tags docker'`. Exit code `0`; the log's task names are the always-run pre-task and `docker : …` tasks only.
- **Unknown host.** Rename the guest and converge. Run `"$H" drive unknown-host 'sudo hostnamectl set-hostname not-in-inventory && cd ~/.local/share/chezmoi && scripts/converge-system.sh; rc=$?; sudo hostnamectl set-hostname ms-test; exit $rc'`. Exit code `1`; the log says `No inventory entry for host 'not-in-inventory'. Add it to ansible/inventory/hosts.yml, then converge again.` Then `"$H" doctor` shows the hostname `ms-test` again.

## Gotchas

- Run it from the chezmoi source in the guest, not `/mnt/machine-setup`: the share is read-only and `ansible-galaxy` installs collections into the repository's `ansible/collections`.
- Check mode proves only that nothing is left to change. Prove that a change applies with the real converge, after committing that change and relaunching.
- On a machine whose last converge failed before `vendor_repos` staged every signing key, `--check --diff` itself fails at `vendor_repos : Verify key fingerprints — <repo>` (`assertion: vendor_repos_key_fprs.stdout_lines | length > 0`): check mode doesn't download the key, so there is nothing to verify. Preview only after a converge that passed.
- When one vendor URL blocks the converge, the rest can still be proven with the pass-through `scripts/converge-system.sh --skip-tags vendor_repos,docker` (Docker installs from its vendor repository, so `docker` fails without it: `Could not find the requested service docker`). Report it as that command, with both roles and everything else installed from vendor repositories unverified.
- `--check --diff` still runs read-only probe tasks (e.g. `vendor_repos`' foreign-package check); it is not inert.
- The script prints `Private inventory: …` only when an overlay exists; on `ms-test` there is none, so the private-facts path (data-drive mounts) is not exercised.
