#!/usr/bin/env bash
# Build the watch app and run its tests on one watchOS simulator runtime. CI's
# watch test jobs and scripts/check-all.sh both run this, so a leg that passes
# here passes there.
#
# Usage: scripts/test-watch.sh <26|27> [--without-building | --package-tests]
#
# With no option it builds the watch scheme and runs all its tests, the UI
# tests and every ChronoTarotKit test target, with the selected Xcode.
#
# --without-building runs the UI test that `scripts/watch-sim.sh build-for-testing`
# built, possibly with another Xcode on another machine, instead of building
# it. CI's watchOS 26 leg builds on the xcode-27 image and tests this way on
# the macos-26 image (docs/adr/0013-test-watchos-26-on-the-macos-26-image.md);
# its watchOS 27 leg builds and tests this way in two jobs on xcode-27
# (docs/adr/0023-split-the-watchos-27-leg-into-build-test-and-strict-build-jobs.md).
#
# --package-tests builds ChronoTarotKit's test targets with the selected Xcode,
# which must be the same major version as the runtime, and runs them. CI's
# watchOS 26 leg runs them this way on macos-26 with Xcode 26.6, because Swift
# Testing bundles Xcode 27.2 builds do not load under Xcode 26.6
# (docs/adr/0017-build-the-watchos-26-unit-tests-with-xcode-26.md). CI's
# watchOS 27 leg runs them this way with Xcode 27.2.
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

if [[ $# -lt 1 || $# -gt 2 ]] || [[ $1 != "26" && $1 != "27" ]] ||
  [[ $# -eq 2 && $2 != "--without-building" && $2 != "--package-tests" ]]; then
  usage >&2
  exit 2
fi

step="test"
if [[ $# -eq 2 && $2 == "--without-building" ]]; then
  step="test-without-building"
elif [[ $# -eq 2 ]]; then
  step="package-tests"
fi

echo "==> Xcode"
xcodebuild -version
echo "==> Simulator runtimes"
xcrun simctl list runtimes
case "${step}" in
  test) echo "==> Build and test on watchOS $1" ;;
  test-without-building) echo "==> Test the built products on watchOS $1" ;;
  *) echo "==> Build and run the package tests on watchOS $1" ;;
esac
exec "${ROOT}/scripts/watch-sim.sh" --os "$1" "${step}"
