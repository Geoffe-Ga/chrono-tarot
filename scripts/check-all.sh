#!/usr/bin/env bash
# The one quality gate. CI runs this exact script, and so does the pre-push
# hook, so "green here" and "green in CI" mean the same thing.
#
# Usage: scripts/check-all.sh
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT
cd "${ROOT}"

# Prefer the project's virtualenv, so the pinned pre-commit is the one that runs.
if [[ -x "${ROOT}/.venv/bin/pre-commit" ]]; then
  PATH="${ROOT}/.venv/bin:${PATH}"
fi
if ! command -v pre-commit >/dev/null 2>&1; then
  echo "check-all.sh: pre-commit is not installed. Run scripts/bootstrap.sh first." >&2
  exit 1
fi

step() {
  printf '\n==> %s\n' "$1"
}

step "Static checks (every hook, every file)"
# no-commit-to-branch guards the act of committing to main. It says nothing
# about whether the tree is sound, so the gate leaves it out.
SKIP="no-commit-to-branch${SKIP:+,${SKIP}}" \
  pre-commit run --all-files --hook-stage pre-commit --show-diff-on-failure

step "Lint self-test (the lint rules themselves are tested)"
python3 "${ROOT}/scripts/lint/selftest.py"

step "Xcode project check self-test (the checker catches each broken invariant)"
python3 "${ROOT}/scripts/xcodeproj/check_selftest.py"

step "Xcode project invariants (targets, empty container, scheme)"
python3 "${ROOT}/scripts/xcodeproj/check.py"

step "Xcode project matches App/project.yml"
"${ROOT}/scripts/generate-project.sh" --check

printf '\nAll checks passed.\n'
