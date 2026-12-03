# Bootstrap a fresh machine

On a fresh Ubuntu install, one command installs git, Ansible and chezmoi, clones this
repository as the chezmoi source, converges the system layer (packages, vendor repos,
Docker, Flatpak apps, Blender, Miniforge, Steam), and ends by telling the user to sign in
to 1Password and run `chezmoi apply`.

## Sub-features

- `bootstrap-prereqs` installs git, curl, ansible-core and python3-debian, and chezmoi to `~/.local/bin`.
- `bootstrap-clone` clones the repository as the chezmoi source.
- `bootstrap-converge` converges the system layer with no failed task.
- `bootstrap-next-steps` prints the remaining manual steps.
- `bootstrap-rerun` re-running on a bootstrapped machine pulls the source instead of cloning.

## How to get to it (user POV)

- README.md, "Fresh machine": `bash -c "$(curl -fsSL https://raw.githubusercontent.com/cj-mills/machine-setup/main/bootstrap.sh)"`.
- Testing local commits (scripts/test-vm.sh header): `MACHINE_SETUP_REPO=file:///mnt/machine-setup bash /mnt/machine-setup/bootstrap.sh`.
- The autoinstall's first boot runs it as root (`linux/machine-setup/first-boot.sh`); not driven here.

## Driving it with vm.sh

Preconditions:

- Fresh `"$H" launch`; `"$H" doctor` all `ok`. The guest has no `ansible-playbook` and no `~/.local/bin/chezmoi`.

- **Fresh state.** Confirm the starting point. Run `"$H" drive pre-state 'command -v ansible-playbook chezmoi ~/.local/bin/chezmoi; ls ~/.local/share/chezmoi'`. Exit code non-zero and nothing found.
- **Bootstrap.** Run the local-commits entry point. Run `"$H" drive bootstrap 'MACHINE_SETUP_REPO=file:///mnt/machine-setup bash /mnt/machine-setup/bootstrap.sh'` (background; 20–40 min). Exit code `0`; the log has `==> Cloning file:///mnt/machine-setup`, a `PLAY RECAP` line for `ms-test` with `failed=0` and `unreachable=0`, and contains `System layer done. Remaining steps:` followed by the three manual steps (the last printed line is the `~/.local/bin` PATH note).
- **Source.** Check chezmoi's source is the launched commit. Run `"$H" drive source '~/.local/bin/chezmoi source-path; git -C ~/.local/share/chezmoi rev-parse HEAD; git -C ~/.local/share/chezmoi remote get-url origin'`. Prints `/home/tester/.local/share/chezmoi/home`, the commit in `run.txt`, and `file:///mnt/machine-setup`.
- **End state.** Read what the converge left, from a new login. Run `"$H" drive end-state 'systemctl is-active docker; id -nG | tr " " "\n" | grep -x docker; flatpak remotes --columns=name; flatpak list --app --columns=application; command -v blender code gh; ls ~/miniforge3/bin/conda; dpkg-query -W -f "\${Status}\n" steam-installer'`. Exit code `0`: `active`, `docker`, `flathub`, `org.videolan.VLC` among the apps, a path for each command, the conda binary, and `install ok installed`.
- **Re-run.** Run bootstrap again. Run `"$H" drive bootstrap-rerun 'MACHINE_SETUP_REPO=file:///mnt/machine-setup bash /mnt/machine-setup/bootstrap.sh'`. Exit code `0`; the log has `==> Updating existing chezmoi source` and a `PLAY RECAP` with `failed=0`.

## Gotchas

- Only committed changes reach the guest; `"$H" launch` warns when the checkout is dirty.
- The first converge downloads several GB (Steam, Blender, Flatpak apps). A slow mirror is not a failure; a `PLAY RECAP` with `failed=` above 0 is.
- `packages.microsoft.com` can refuse the converge's downloads while answering curl. On 2026-12-02 it returned `403 Forbidden` from the guest to Python (Ansible's downloader: the `vscode` signing-key task, in some runs only) and to apt (the `code` package, in `Install packages from vendor repositories`), while the guest's curl got 200/206 for the same URLs. Reproduce with `"$H" drive diag 'curl -sS -o /dev/null -w "%{http_code}\n" URL; python3 -c "import urllib.request as u; print(u.urlopen(\"URL\").status)"'`. It stops bootstrap on a fresh install, so it's a finding to report, not a flaky run to retry away.
- Minutes after launch, unattended-upgrades starts installing the snapshot's backlog of updates and holds the dpkg lock for a long time; an apt task then fails with `Unable to acquire the dpkg frontend lock` (the roles wait 60 s). A user's fresh install meets the same race, so report it as a failure of the step, then wait for the upgrade to end with `"$H" drive wait-apt-idle 'while systemctl show -p ActiveState --value apt-daily.service apt-daily-upgrade.service | grep -qxE "activating|active|deactivating"; do sleep 15; done'` (`systemctl is-active` is false while the oneshot is still `activating`, so don't use it) and re-run.
- `docker` group membership shows only in a new login: each `drive` is one, an `ssh` session opened before the converge is not.
- `chezmoi` is at `~/.local/bin/chezmoi`; `~/.local/bin` joins `PATH` only at the next login (bootstrap's own message says so). Each `drive` is a login shell, so check with the full path anyway.
- The NVIDIA role does nothing on `ms-test` (`nvidia_gpu: false`): the "Reboot if the NVIDIA driver was installed" step is not exercised.
