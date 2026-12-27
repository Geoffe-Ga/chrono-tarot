#!/usr/bin/env bash
# Mutation-test TarotCore before a release: change its code one small way at a
# time, and count the changes its tests catch (docs/SPEC.md QE-10).
#
# Usage: scripts/mutation-test.sh [--list] [--only TEXT]
#   --list       print the mutants and stop
#   --only TEXT  run only the mutants whose id contains TEXT, such as "MoonPhase.swift:64"
#
# It is not part of check-all.sh or CI. It needs the Swift toolchain only, works
# on a copy in a temporary folder that it deletes, and never edits the source
# tree. It fails when fewer than 80% of the valid mutants are killed.
# docs/mutation-testing.md has the rules, the last score and every survivor.
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT

PYTHON=python3
if [[ -x "${ROOT}/.venv/bin/python" ]]; then
  PYTHON="${ROOT}/.venv/bin/python"
fi
PYTHONPATH="${ROOT}/scripts/ci" PYTHONDONTWRITEBYTECODE=1 exec "${PYTHON}" -m mutation.run "$@"
