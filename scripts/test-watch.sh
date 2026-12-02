#!/usr/bin/env bash
# Build the watch app and run its tests on one watchOS simulator runtime. CI's
# "Build and test" legs and scripts/check-all.sh both run this, so a leg that
# passes here passes there.
#
# Usage: scripts/test-watch.sh <26|27>
#
# It prints the selected Xcode and the installed simulator runtimes first, so a
# CI log shows which toolchain and runtime the result belongs to. It fails, and
# never passes quietly, if the runtime or the simulator's device type is missing
# or a test fails. The work is done by scripts/watch-sim.sh.
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT

usage() {
  sed -n '6p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

if [[ $# -ne 1 ]] || [[ $1 != "26" && $1 != "27" ]]; then
  usage >&2
  exit 2
fi

echo "==> Xcode"
xcodebuild -version
echo "==> Simulator runtimes"
xcrun simctl list runtimes
echo "==> Build and test on watchOS $1"
exec "${ROOT}/scripts/watch-sim.sh" --os "$1" test
