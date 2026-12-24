#!/usr/bin/env bash
# Run ChronoTarotKit's tests with `swift test` and enforce line coverage.
#
# Usage: scripts/test-package.sh
#
# On macOS it uses the selected Xcode's Swift and tests every module on the Mac.
# On Linux it always runs inside the pinned Swift image (scripts/tools/versions.env),
# whatever Swift the host has, and Package.swift declares only the modules that
# build without Apple's UI and storage frameworks: the Domain layer, TarotCore.
# CI's "Domain tests" job is this script on Linux.
#
# After the tests, scripts/ci/coverage_gate.py enforces the per-module line
# coverage thresholds of docs/SPEC.md 12.3 for every module the package
# declares on this platform. It fails, and never passes for want of data, when
# a module is below its threshold, missing from the report, or has no
# executable lines, and when no file in the report is under Sources at all.
#
# The coverage build makes every profile counter update atomic (#202). Swift
# Testing runs tests on parallel threads, and LLVM's profile counters are plain
# load-add-store increments by default, so two threads hitting one counter at
# once lose an update. llvm-cov derives many region counts by subtracting one
# counter from another, so a lost update can make a branch read as never run,
# and the gate passed or failed on the same code from run to run (TarotCore
# read 795/797 lines in one CI run and 797/797 in the next, on #198). swiftc
# has no -fprofile-update=atomic of its own. The LLVM option below makes the
# instrumentation pass emit the same atomic adds that clang's flag asks for,
# and -Xllvm hands it to that pass. docs/linting.md has the measurements.
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT
readonly PACKAGE="${ROOT}/Packages/ChronoTarotKit"

swift_cmd() {
  local os
  os="$(uname -s)"
  if [[ ${os} == "Darwin" ]]; then
    swift "$@"
  else
    "${ROOT}/scripts/tools/swift-image.sh" swift "$@"
  fi
}

# Passed to the codecov-path query too, so it names the build the tests ran.
readonly ATOMIC_COUNTERS=(-Xswiftc -Xllvm -Xswiftc -instrprof-atomic-counter-update-all)

cd "${ROOT}"
swift_cmd --version
swift_cmd test --package-path "${PACKAGE}" --enable-code-coverage "${ATOMIC_COUNTERS[@]}"

codecov="$(set -e && swift_cmd test --package-path "${PACKAGE}" --show-codecov-path "${ATOMIC_COUNTERS[@]}")"
# The modules the package declares here: all of them on macOS, TarotCore on Linux.
description="$(mktemp)"
trap 'rm -f "${description}"' EXIT
swift_cmd package --package-path "${PACKAGE}" dump-package >"${description}"

# On macOS the package declares every module, so a thresholded module it does
# not declare was renamed or removed, and fails rather than going unmeasured.
every_module=()
os="$(uname -s)"
if [[ ${os} == "Darwin" ]]; then
  every_module=(--every-module)
fi

echo
python3 "${ROOT}/scripts/ci/coverage_gate.py" \
  --report "${codecov}" \
  --sources "${PACKAGE}/Sources" \
  --package "${description}" \
  ${every_module[@]+"${every_module[@]}"}
