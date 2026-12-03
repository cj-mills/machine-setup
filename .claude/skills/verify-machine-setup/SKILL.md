---
name: verify-machine-setup
description: "Prove machine-setup's Linux entry points work by driving them the way the user does (bootstrap.sh, scripts/converge-system.sh, chezmoi) inside the disposable Ubuntu test VM ms-test, from its clean snapshot, with captured evidence. Use before calling an ansible/, home/, bootstrap or converge change done, or when asked to verify, prove or test machine-setup on Linux."
---

# Verify machine-setup (Linux, test VM)

machine-setup has no app to click: its surface is the commands a user runs on a machine
(`bootstrap.sh`, `scripts/converge-system.sh`, `chezmoi apply` / `chezmoi update`). This
skill runs those commands, unchanged, inside the Ubuntu test VM `ms-test`, starting each
run from the VM's clean snapshot, and records what they printed and what they left on the
machine. Feature recipes are in [features/README.md](features/README.md); read it before
driving.

Everything goes through the helper next to this file:

```bash
H=.claude/skills/verify-machine-setup/vm.sh   # from the repository root
"$H"            # prints its usage
```

Not covered here: Windows (`ms-win`) and the Ubuntu install media (`ms-replica`); see
`CLAUDE.md`, "Testing", for those VMs.

## Launch

The VM boots the **committed** tip of a branch: the helper clones it and shares the clone
read-only with the guest at `/mnt/machine-setup` (a worktree can't be shared directly).
Commit what you want verified first; uncommitted edits are not in the VM.

```bash
"$H" launch [BRANCH]    # default: the current branch
```

It refuses if the VM is already running (another session may be driving it) or an
earlier run wasn't cleaned up. It restores the snapshot `fresh-ssh` (a fresh Ubuntu 26.04
desktop install, user `tester`, an SSH server with the VM's own key, passwordless sudo),
boots headless, waits for SSH and mounts the share. Ready when it prints
`Launched ms-test from 'fresh-ssh' at <branch> (<commit>)`. Takes about a minute.

Prerequisites on the host (the helper says which is missing): the VM exists with that
snapshot (`scripts/test-vm.sh list`), KVM, and nothing else using the VM. Where the VM
lives is decided by `scripts/test-vm.sh` (`VM_DIR` overrides it). To run two sessions at
once, copy a snapshot into a second VM as `CLAUDE.md` describes, then set `VM_NAME` and
`VM_SSH_PORT` for every helper call.

## Doctor

Read-only; run it after launch, before each feature, and after any surprise:

```bash
"$H" doctor
```

All lines `ok`: the VM runs as the pid this run started, SSH answers, the guest's
hostname is `ms-test` (the host `scripts/converge-system.sh` looks up in
`ansible/inventory/hosts.yml`), `sudo -n` works, and the share is at the launched commit.
Any `FAIL`: don't drive. A dead VM or a wrong commit means `cleanup` and `launch` again.

## Drive

Each step is a command the user would type, run in the guest as `tester` through:

```bash
"$H" drive NAME 'COMMAND'     # bash -lc in the guest, stdin closed; exit code passes through
```

It records `NAME.cmd`, `NAME.log` (stdout and stderr) and `NAME.exit` in the evidence
directory. Use `"$H" ssh 'COMMAND'` only for looking around, never for a step you report
as proof. Bootstrap and full converges take tens of minutes: run them in the background
and wait for the exit, not a fixed time.

The VM stands in for a real machine; these differences are never proven by a VM run, so
list the ones a change touches as unverified:

- The repository comes from the local clone (`MACHINE_SETUP_REPO=file:///mnt/machine-setup`),
  not `curl` from GitHub and `chezmoi init cj-mills/machine-setup`.
- `sudo` is passwordless; the user answers an interactive sudo-rs prompt.
- Commands run over SSH, not in a desktop terminal: no session bus, no 1Password app.
- The host is `ms-test` (`ansible/inventory/host_vars/ms-test.yml`): no NVIDIA GPU, no
  private inventory overlay, so no data-drive mounts, no workstation-only dotfiles.
- No first boot as root: the autoinstall's `first-boot.sh` path is the replica VM's.

## Evidence

Evidence for a run is under `"$("$H" evidence)"` (outside the repository; never commit
it). `run.txt` names the VM, snapshot, branch and commit; each step adds its
`.cmd`/`.log`/`.exit`. Proof standards:

- Drive the user's command as documented (README.md, bootstrap's closing message), not
  an `ansible-playbook` call or a role run in isolation.
- Prove the end state from a second view: after a converge, read what the machine has
  (packages, services, groups, files) with separate `drive` steps, and run the check-mode
  converge to show nothing is left to change.
- `--check --diff` is Ansible's check mode. It proves only that Ansible found nothing
  left to change, never that a change would apply; and it is not inert (read-only probe
  tasks such as `vendor_repos`' foreign-package check still run). Prove a change applies
  with a real converge.
- Report in the PR or issue the run serves: the features and entry points driven, the
  commit, the evidence directory, the `PLAY RECAP` lines, and what stayed unverified.

## Cleanup

```bash
"$H" cleanup
```

Stops the VM only if it is the pid this run started (never by name), restores
`fresh-ssh` so the next run starts clean, deletes the clone, and lists the evidence it
kept. Run it after every run, failed ones too. After it, check the evidence directory it
printed still holds the logs.
