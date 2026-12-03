# machine-setup verification map

The maintained source for verifying what a user does with machine-setup on Linux. Read
this index, then use the matching feature file as the recipe. `$H` is
`.claude/skills/verify-machine-setup/vm.sh`, run from the repository root (see
[../SKILL.md](../SKILL.md)).

## Baseline preconditions

- The change under test is committed on a branch; `"$H" launch BRANCH` boots `ms-test`
  from its `fresh-ssh` snapshot with that commit shared at `/mnt/machine-setup`.
- `"$H" doctor` prints only `ok` lines.
- Nobody else is driving `ms-test`: the helper refuses a VM it didn't start.

## Driving conventions

- One run = one launch, the features in the order below, one cleanup. Features build on
  each other: converging needs a bootstrapped machine, the user layer needs both.
- Every step is a documented user command run with `"$H" drive NAME 'COMMAND'`. Keep the
  commands literal.
- Long steps (bootstrap, a full converge) take tens of minutes: run them in the
  background and wait for the helper's exit line.
- Run `"$H" doctor` again after any failed step before the next one.

## Proof and skip reporting

- Each step's proof is its `.log` and `.exit` in the evidence directory, plus a separate
  read of the state it was meant to leave.
- Quote the `PLAY RECAP` line of every converge; `failed=0` alone isn't proof of the end
  state.
- Report a feature you couldn't reach with the route attempted and the missing
  prerequisite; never as verified through another entry point.
- List the stand-in differences from SKILL.md, "Drive", that the change touches as
  unverified.

## Feature entry contract

Each feature file starts with an H1 title and one paragraph describing the user-visible
behavior, then exactly four H2 sections in this order: `Sub-features` (short IDs, one
line each), `How to get to it (user POV)` (every user entry point), `Driving it with
vm.sh` (starts with `Preconditions:`, then labeled bullets pairing each user action with
an exact command and observable result), `Gotchas`. Keep implementation details out:
name only user commands, required state and observable proof.

## Features

- [Bootstrap a fresh machine](./bootstrap.md) covers `bootstrap.sh` from a bare install
  to a converged system layer and a chezmoi source.
- [Converge the system layer](./converge-system.md) covers `scripts/converge-system.sh`:
  re-running it, previewing with `--check --diff`, limiting with `--tags`, and refusing an
  unknown host.
- [Apply and update the user layer](./user-layer.md) covers `chezmoi apply` and `chezmoi
  update` (drivable over SSH once the converge passes; GNOME settings in the desktop
  session are not).

Not mapped here: Windows (`windows/`, VM `ms-win`), the Ubuntu install media and first
boot (`linux/`, VM `ms-replica`), data-drive mounts (need a host with `mounts_list`;
`ms-test` has none).
