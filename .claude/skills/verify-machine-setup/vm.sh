#!/usr/bin/env bash
# Verification harness for machine-setup: drives the Ubuntu test VM (scripts/test-vm.sh)
# from a clean snapshot, through the same entry points a user runs, and records evidence.
#
#   vm.sh launch [BRANCH]    clone BRANCH's committed tip (default: the current branch),
#                            restore the clean snapshot, boot headless, wait for SSH,
#                            mount the clone in the guest at /mnt/machine-setup
#   vm.sh doctor             read-only: is the running VM this run's, at the expected commit?
#   vm.sh drive NAME CMD     run CMD in the guest (bash -lc, as the test user, stdin closed),
#                            recording NAME.cmd / NAME.log / NAME.exit as evidence;
#                            exits with CMD's exit code
#   vm.sh ssh [CMD...]       plain guest shell or command, no evidence (for looking around)
#   vm.sh evidence           print this run's evidence directory
#   vm.sh cleanup            stop the VM this run started, restore the clean snapshot,
#                            delete the clone; evidence stays
#
# Settings (environment):
#   VM_NAME           test VM to drive (default ms-test; see CLAUDE.md for a second copy)
#   VERIFY_SNAPSHOT   clean state to start from (default fresh-ssh)
#   VERIFY_STATE      where runs keep their clone and evidence
#                     (default ${XDG_STATE_HOME:-~/.local/state}/machine-setup-verify)
#   VM_DIR            as in scripts/test-vm.sh

set -euo pipefail

die() { echo "vm.sh: $*" >&2; exit 1; }

# Everything runs inside main() (see CLAUDE.md, "Bash reads scripts incrementally").
main() {
  repo="$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)"
  export VM_NAME="${VM_NAME:-ms-test}"
  snapshot="${VERIFY_SNAPSHOT:-fresh-ssh}"
  state="${VERIFY_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/machine-setup-verify}"
  current="$state/current-$VM_NAME"   # holds this VM's active run directory
  # The VM directory, resolved as scripts/test-vm.sh resolves it.
  vm_root="${XDG_DATA_HOME:-$HOME/.local/share}/machine-setup/vm"
  [[ -d /mnt/data/vm ]] && vm_root=/mnt/data/vm
  vm_dir="${VM_DIR:-$vm_root}/$VM_NAME"

  cmd="${1:-}"; shift || true
  case "$cmd" in
    launch)  launch "$@" ;;
    doctor)  doctor ;;
    drive)   drive "$@" ;;
    ssh)     load_run; tv ssh "$@" ;;
    evidence) load_run; echo "$run/evidence" ;;
    cleanup) cleanup ;;
    *) sed -n '2,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
  esac
}

# test-vm.sh from this run's clone, so the guest's 9p share is a real repository
# (a worktree's .git is a pointer file the guest can't follow).
# Before the clone exists (or after a failed launch), stop/restore need no share.
tv() {
  local script="$run/clone/scripts/test-vm.sh"
  [[ -x "$script" ]] || script="$repo/scripts/test-vm.sh"
  "$script" "$@"
}

vm_pid() { cat "$vm_dir/qemu.pid" 2>/dev/null || true; }
vm_running() { local p; p="$(vm_pid)"; [[ -n "$p" ]] && kill -0 "$p" 2>/dev/null; }

load_run() {
  [[ -f "$current" ]] || die "no active run for $VM_NAME (run: vm.sh launch)"
  run="$(cat "$current")"
  [[ -d "$run" ]] || die "active run directory $run is gone"
}

launch() {
  local branch="${1:-$(git -C "$repo" branch --show-current)}"
  [[ -n "$branch" ]] || die "detached HEAD: pass a branch"
  [[ -f "$vm_dir/disk.qcow2" ]] || die "no VM $VM_NAME (scripts/test-vm.sh create, then install)"
  [[ -f "$vm_dir/OVMF_VARS.$snapshot.fd" ]] || die "VM $VM_NAME has no snapshot '$snapshot'"
  if vm_running; then
    die "$VM_NAME is already running (pid $(vm_pid)), maybe another session's: not touching it"
  fi
  if [[ -f "$current" && -d "$(cat "$current")/clone" ]]; then
    die "an earlier run ($(cat "$current")) was not cleaned up: run vm.sh cleanup first"
  fi
  if [[ -n "$(git -C "$repo" status --porcelain)" ]]; then
    echo "vm.sh: warning: uncommitted changes are NOT in the VM; only $branch's commits are" >&2
  fi

  mkdir -p "$state"
  run="$state/runs/$(date +%Y%m%d-%H%M%S)-$VM_NAME"
  mkdir -p "$run/evidence"
  echo "$run" >"$current"
  git clone -q --branch "$branch" "$(git -C "$repo" rev-parse --path-format=absolute --git-common-dir)" "$run/clone"
  local commit; commit="$(git -C "$run/clone" rev-parse HEAD)"
  echo "$commit" >"$run/commit"
  printf 'vm=%s\nsnapshot=%s\nbranch=%s\ncommit=%s\nstarted=%s\n' \
    "$VM_NAME" "$snapshot" "$branch" "$commit" "$(date -Is)" >"$run/evidence/run.txt"

  tv restore "$snapshot"
  tv start
  vm_pid >"$run/qemu.pid"
  tv wait-ssh
  tv ssh 'sudo -n mkdir -p /mnt/machine-setup && sudo -n mount -t 9p -o trans=virtio,version=9p2000.L,ro machine-setup /mnt/machine-setup'
  echo "Launched $VM_NAME from '$snapshot' at $branch ($commit). Evidence: $run/evidence"
}

doctor() {
  load_run
  local ok=1 want got
  want="$(cat "$run/qemu.pid" 2>/dev/null || true)"
  if vm_running && [[ "$(vm_pid)" == "$want" ]]; then echo "ok   VM $VM_NAME running, pid $want (this run's)"
  else echo "FAIL VM $VM_NAME not running as this run's pid ${want:-?} (now: $(vm_pid))"; ok=0; fi
  if tv ssh true 2>/dev/null; then echo "ok   SSH"; else echo "FAIL SSH"; ok=0; fi
  got="$(tv ssh hostname -s 2>/dev/null || true)"
  if [[ "$got" == "$VM_NAME" ]]; then echo "ok   guest hostname $got (in ansible/inventory/hosts.yml)"
  else echo "FAIL guest hostname '$got', expected $VM_NAME"; ok=0; fi
  if tv ssh sudo -n true 2>/dev/null; then echo "ok   passwordless sudo (test VM only)"
  else echo "FAIL sudo -n"; ok=0; fi
  want="$(cat "$run/commit")"
  # A fresh guest has no git: read the share's ref files.
  got="$(tv ssh 'g=/mnt/machine-setup/.git; r=$(sed -n "s/^ref: //p" $g/HEAD);
    cat "$g/$r" 2>/dev/null || grep " $r\$" $g/packed-refs | cut -d" " -f1' 2>/dev/null || true)"
  if [[ "$got" == "$want" ]]; then echo "ok   guest share at $want"
  else echo "FAIL guest share at '${got:-unmounted}', expected $want"; ok=0; fi
  [[ $ok == 1 ]] || exit 1
}

drive() {
  load_run
  local name="${1:-}"; shift || true
  [[ -n "$name" && $# -gt 0 ]] || die "usage: vm.sh drive NAME CMD..."
  local ev="$run/evidence" rc=0
  printf '%s\n' "$*" >"$ev/$name.cmd"
  echo "==> [$name] $*"
  # Ansible rejects non-blocking stdio: stdin closed, output through a pipe.
  tv ssh "bash -lc $(printf '%q' "$*")" </dev/null 2>&1 | tee "$ev/$name.log" || rc=${PIPESTATUS[0]}
  echo "$rc" >"$ev/$name.exit"
  echo "==> [$name] exit $rc (evidence: $ev/$name.log)"
  return "$rc"
}

cleanup() {
  [[ -f "$current" ]] || { echo "no active run for $VM_NAME"; return 0; }
  run="$(cat "$current")"
  local want; want="$(cat "$run/qemu.pid" 2>/dev/null || true)"
  if vm_running; then
    if [[ "$(vm_pid)" != "$want" ]]; then
      die "$VM_NAME is running as pid $(vm_pid), not this run's (${want:-none}): not stopping it"
    fi
    tv stop || true
    if vm_running && [[ "$(vm_pid)" == "$want" ]]; then kill "$want"; sleep 3; fi
  fi
  vm_running && die "$VM_NAME still running"
  tv restore "$snapshot"
  rm -rf -- "${run:?}/clone" "$run/qemu.pid"
  rm -f -- "$current"
  echo "Cleaned up; $VM_NAME is back at '$snapshot'. Evidence kept: $run/evidence"
  ls "$run/evidence"
}

main "$@"; exit
