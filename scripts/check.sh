#!/usr/bin/env bash
# The repo's checks, shared by the pre-commit hook (checks/pre-commit) and CI
# (.github/workflows/checks.yml), so the two run the same commands.
# Usage: scripts/check.sh           run every check (CI)
#        scripts/check.sh --staged  run only the checks the staged changes touch (the hook)
#
# Ansible comes from PyPI through uv (declared in the global mise config), pinned
# here: ansible-core matches the release Ubuntu ships to the machines (bootstrap.sh
# installs it with apt), so the syntax check sees what a converge sees.

set -euo pipefail

ANSIBLE_LINT_VERSION=26.11.0
ANSIBLE_CORE_VERSION=2.20.11

fail() {
  printf 'check: %s\n' "$1" >&2
  exit 1
}

check_winget() {
  echo "check: winget configuration (scripts/check-winget-config.sh)"
  scripts/check-winget-config.sh ||
    fail "fix each description above as it says, then stage the file again."
}

check_ansible() {
  if ! command -v uvx >/dev/null 2>&1; then
    fail "uv isn't installed or isn't on PATH; the Ansible checks run ansible-lint through it.
  It's declared in the global mise config (home/dot_config/mise/config.toml). To fix:
  - run  chezmoi update  (or  mise install ), then open a new shell so mise's shims are on PATH
  - elsewhere: install uv (https://docs.astral.sh/uv/getting-started/installation/)"
  fi
  local -a run=(uvx --quiet --from "ansible-lint==$ANSIBLE_LINT_VERSION"
    --with "ansible-core==$ANSIBLE_CORE_VERSION")
  # The DSA warning comes from ansible-core's import of cryptography, on every command.
  export PYTHONWARNINGS='ignore:DSA is deprecated'

  echo "check: ansible (syntax check, ansible-lint $ANSIBLE_LINT_VERSION)"
  cd ansible
  # Ansible rejects non-blocking stdio: stdin from /dev/null, output captured.
  local out
  out=$("${run[@]}" ansible-galaxy collection install -r requirements.yml -p collections \
    </dev/null 2>&1) || {
    printf '%s\n' "$out" >&2
    fail "installing the collections in ansible/requirements.yml failed (above)."
  }
  out=$("${run[@]}" ansible-playbook site.yml --syntax-check </dev/null 2>&1) || {
    printf '%s\n' "$out" >&2
    fail "ansible-playbook --syntax-check failed: fix the file and line it names above."
  }
  out=$("${run[@]}" ansible-lint --offline site.yml roles inventory </dev/null 2>&1) || {
    printf '%s\n' "$out" >&2
    fail "ansible-lint failed: fix each rule violation above (the rule's docs:
  https://docs.ansible.com/projects/lint/rules/).
  Add a  # noqa: <rule>  comment only when the rule is wrong for that line, and say why."
  }
  printf '%s\n' "$out" | tail -n 1
  cd ..
}

main() {
  cd "$(dirname "${BASH_SOURCE[0]}")/.."

  local winget=1 ansible=1
  if [ "${1:-}" = --staged ]; then
    local staged
    staged=$(git diff --cached --name-only --no-renames)
    grep -qx 'windows/machine-setup/configuration.winget' <<<"$staged" || winget=0
    grep -q '^ansible/' <<<"$staged" || ansible=0
  elif [ $# -gt 0 ]; then
    fail "unknown argument: $1 (usage: scripts/check.sh [--staged])"
  fi

  [ "$winget" = 0 ] || check_winget
  [ "$ansible" = 0 ] || check_ansible
}

main "$@"; exit
