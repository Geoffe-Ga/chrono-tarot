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
#
# On macOS the script exports the coverage report itself, with one llvm-cov
# export over every test binary the run built (#223). Swift Build, SwiftPM's
# default build system from Swift 6.4, makes a test bundle per test target, and
# SwiftPM 6.4.0 to 6.4.3 exports their coverage one bundle at a time into the
# same file, so its report held only the last bundle's modules: Widgets went
# missing from CI's report although its tests ran. scripts/ci/coverage_binaries.py
# names the binaries, for either layout, and only those of the test targets
# the package declares. On Linux the package has one test target, so SwiftPM's
# own report is whole, and the script reads it.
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

os="$(uname -s)"
# Asked before the run, so that a profile an earlier run left is gone before
# this one starts, and only this run's profile can be measured.
codecov="$(set -e && swift_cmd test --package-path "${PACKAGE}" --show-codecov-path "${ATOMIC_COUNTERS[@]}")"
profdata="$(dirname "${codecov}")/default.profdata"
if [[ ${os} == "Darwin" ]]; then
  rm -f "${profdata}"
fi

swift_cmd test --package-path "${PACKAGE}" --enable-code-coverage "${ATOMIC_COUNTERS[@]}"

# The modules the package declares here: all of them on macOS, TarotCore on Linux.
description="$(mktemp)"
report="$(mktemp)"
trap 'rm -f "${description}" "${report}"' EXIT
swift_cmd package --package-path "${PACKAGE}" dump-package >"${description}"

# On macOS the package declares every module, so a thresholded module it does
# not declare was renamed or removed, and fails rather than going unmeasured.
every_module=()
if [[ ${os} == "Darwin" ]]; then
  every_module=(--every-module)
  if [[ ! -f ${profdata} ]]; then
    echo "error: no coverage profile at ${profdata}: swift test wrote no default.profdata" >&2
    exit 1
  fi
  # The report sits in the build directory's codecov folder, beside the binaries.
  listing="$(python3 "${ROOT}/scripts/ci/coverage_binaries.py" \
    --products "$(dirname "$(dirname "${codecov}")")" --package "${description}")"
  binaries=()
  while IFS= read -r binary; do
    binaries+=("${binary}")
  done <<<"${listing}"
  objects=()
  for binary in "${binaries[@]:1}"; do
    objects+=(-object "${binary}")
  done
  echo "Exporting coverage from every test binary the run built (${#binaries[@]})"
  xcrun llvm-cov export -format=text -instr-profile "${profdata}" "${binaries[0]}" \
    ${objects[@]+"${objects[@]}"} >"${report}"
  codecov="${report}"
fi

echo
python3 "${ROOT}/scripts/ci/coverage_gate.py" \
  --report "${codecov}" \
  --sources "${PACKAGE}/Sources" \
  --package "${description}" \
  ${every_module[@]+"${every_module[@]}"}
