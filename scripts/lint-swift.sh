#!/usr/bin/env bash
# Check every Swift file with the pinned SwiftFormat and SwiftLint.
#
# Usage:
#   scripts/lint-swift.sh         check only; exits non-zero on any finding
#   scripts/lint-swift.sh --fix   rewrite what the tools can fix, then check
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT
readonly SWIFTFORMAT="${ROOT}/.tools/bin/swiftformat"

usage() {
  sed -n '2,6p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

fix=false
case "${1:-}" in
  "") ;;
  --fix) fix=true ;;
  -h | --help)
    usage
    exit 0
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac

cd "${ROOT}"

# Tracked and untracked-but-not-ignored Swift files. With none, both tools
# report "no files" as an error, which would fail a repository that is fine.
swift_files="$(git ls-files --cached --others --exclude-standard -- '*.swift')"
if [[ -z ${swift_files} ]]; then
  echo "No Swift sources yet; nothing to lint."
  exit 0
fi

"${ROOT}/scripts/tools/install.sh" >/dev/null

if "${fix}"; then
  "${SWIFTFORMAT}" . --quiet
  "${ROOT}/scripts/tools/swiftlint.sh" lint --fix --quiet
fi

# Run both tools even when the first one fails, so one run shows everything.
status=0
"${SWIFTFORMAT}" . --lint || status=1
"${ROOT}/scripts/tools/swiftlint.sh" lint --strict --quiet || status=1
exit "${status}"
