#!/usr/bin/env bash
# Build the watch app and run its tests on one watchOS simulator runtime. CI's
# watch test jobs and scripts/check-all.sh both run this, so a leg that passes
# here passes there.
#
# Usage: scripts/test-watch.sh <26|27> [--without-building]
#
# --without-building runs the tests that `scripts/watch-sim.sh build-for-testing`
# built, possibly with another Xcode on another machine, instead of building
# them. CI's watchOS 26 leg builds on the xcode-27 image and tests this way on
# the macos-26 image (docs/adr/0013-test-watchos-26-on-the-macos-26-image.md).
#
# It prints the selected Xcode and the installed simulator runtimes first, so a
# CI log shows which toolchain and runtime the result belongs to. It fails, and
# never passes quietly, if the runtime, the simulator's device type or the test
# products are missing, or a test fails. The work is done by
# scripts/watch-sim.sh.
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT

usage() {
  sed -n '6p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

if [[ $# -lt 1 || $# -gt 2 ]] || [[ $1 != "26" && $1 != "27" ]] || [[ $# -eq 2 && $2 != "--without-building" ]]; then
  usage >&2
  exit 2
fi

step="test"
if [[ $# -eq 2 ]]; then
  step="test-without-building"
fi

echo "==> Xcode"
xcodebuild -version
echo "==> Simulator runtimes"
xcrun simctl list runtimes
if [[ ${step} == "test" ]]; then
  echo "==> Build and test on watchOS $1"
else
  echo "==> Test the built products on watchOS $1"
fi
exec "${ROOT}/scripts/watch-sim.sh" --os "$1" "${step}"
