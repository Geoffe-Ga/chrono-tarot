#!/usr/bin/env bash
# One-time setup for a fresh clone: a virtualenv with the pinned pre-commit,
# the git hooks, and the pinned Swift lint tools. Safe to run again.
#
# Usage: scripts/bootstrap.sh
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT
cd "${ROOT}"

readonly PYTHON="${PYTHON:-python3}"
if ! command -v "${PYTHON}" >/dev/null 2>&1; then
  echo "bootstrap.sh: ${PYTHON} not found. Install Python 3.12 or newer." >&2
  exit 1
fi

echo "==> Python virtualenv (.venv)"
if [[ ! -d .venv ]]; then
  "${PYTHON}" -m venv .venv
fi
.venv/bin/python -m pip install --quiet --requirement requirements-dev.txt

echo "==> Git hooks (pre-commit, commit-msg, pre-push)"
.venv/bin/pre-commit install --install-hooks

echo "==> Pinned SwiftLint and SwiftFormat (.tools/bin)"
scripts/tools/install.sh

cat <<'EOF'

Ready.
  scripts/check-all.sh          run every check, exactly as CI does
  scripts/lint-swift.sh --fix   format Swift and apply lint fixes
EOF
