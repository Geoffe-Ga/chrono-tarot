#!/usr/bin/env bash
# Build every Swift file once, from clean, and hold the build to the strict
# rules of docs/SPEC.md 12.2. scripts/check-all.sh runs it on a Mac, and CI's
# "Strict build (watchOS 27)" job runs it on Xcode 27.
#
# Usage: scripts/strict-build.sh
#
# It builds the watch scheme for testing (the app, the package for watchOS and
# the UI tests) and the package's own tests for macOS, then fails unless:
#   1. neither build reported a warning of any kind. The asset and string
#      catalog compilers have no warnings-as-errors setting (QE-2);
#   2. every Swift module was compiled with -swift-version 6,
#      -warnings-as-errors and the three upcoming features (QE-1 to QE-3),
#      which also confirms the setting names on the Xcode that ran it;
#   3. swiftlint analyze, run on the compiler log, finds nothing in any of
#      the repository's Swift files, that log has no compile error, so
#      analyze never passes over code the compiler did not build, and analyze
#      printed no error line but the known SourceKit noise (QE-5, #161, #165).
#
# Logs and result bundles stay in .build/strict; the DerivedData it builds into
# is removed at the end, so the disk does not fill up.
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT
readonly OUT="${ROOT}/.build/strict"
readonly DERIVED_DATA="${OUT}/DerivedData"
readonly PACKAGE="${ROOT}/Packages/ChronoTarotKit"
readonly CHECK="${ROOT}/scripts/ci/strict_build.py"

die() {
  echo "strict-build.sh: $*" >&2
  exit 1
}

if [[ $# -ne 0 ]]; then
  sed -n '6p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2
  exit 2
fi
os="$(uname -s)"
[[ ${os} == "Darwin" ]] || die "the strict build needs macOS and Xcode"

# Runs one xcodebuild into its own log; on failure, shows the errors and stops.
build() {
  local name="$1"
  shift
  echo "==> Building ${name} (log: ${OUT#"${ROOT}/"}/${name}.log)"
  if ! "$@" -derivedDataPath "${DERIVED_DATA}" -resultBundlePath "${OUT}/${name}.xcresult" >"${OUT}/${name}.log" 2>&1; then
    # Display only: the build has already failed, and die below says so.
    grep -E '(error|warning):' "${OUT}/${name}.log" | sort -u | head -n 60 >&2 || true
    tail -n 20 "${OUT}/${name}.log" >&2
    die "the ${name} build failed; the full log is ${OUT}/${name}.log"
  fi
  xcrun xcresulttool get build-results --path "${OUT}/${name}.xcresult" >"${OUT}/${name}-build-results.json"
}

rm -rf "${OUT}"
mkdir -p "${OUT}"
trap 'rm -rf "${DERIVED_DATA}"' EXIT

xcodebuild -version
build watch xcodebuild build-for-testing \
  -project "${ROOT}/App/ChronoTarot.xcodeproj" \
  -scheme "ChronoTarot Watch App" \
  -destination "generic/platform=watchOS Simulator"
# A package's schemes are found from its own directory. With more than one
# product (AppShell and Widgets, docs/adr/0028) Xcode names the scheme that
# builds every target ChronoTarotKit-Package.
(cd "${PACKAGE}" && build package xcodebuild build-for-testing -scheme ChronoTarotKit-Package -destination "platform=macOS")
cat "${OUT}/watch.log" "${OUT}/package.log" >"${OUT}/build.log"

echo "==> No warnings from any tool (QE-2)"
python3 "${CHECK}" warnings "${OUT}/watch-build-results.json" "${OUT}/package-build-results.json"

echo "==> The strict compiler flags on every Swift module (QE-1 to QE-3)"
swift package --package-path "${PACKAGE}" dump-package >"${OUT}/package.json"
python3 "${CHECK}" flags "${OUT}/build.log" --package "${OUT}/package.json" \
  --manifest "${PACKAGE}/Package.swift" --module ChronoTarot_Watch_App --module ChronoTarotUITests

echo "==> swiftlint analyze (QE-5)"
# On Xcode 26 analyze prints "CardFrame.swift:39:58: error: value of type
# 'GeometryProxy' has no member 'concentricCornerRadii'", and SourceKit's
# "source location isn't inside this buffer", and still finds nothing. Neither
# is from the compiler. The unused_import rule asks SourceKit about every
# reference in a file, inactive #if blocks included, and SourceKit type-checks
# the watchOS 27 call inside the block that ADR-0017's guard switches off. The
# SDK plays no part: a `#if false` there prints the same line. The file is still
# analysed: an unused private function or import planted in CardFrame.swift is
# reported (#161). The check below fails on any other error line in analyze's
# output and names it: KNOWN_ANALYZE_ERRORS in strict_build.py holds the one
# known line, keyed to its file, position and message (#165). It also fails on
# a compile error in the log, which would leave code unanalysed, and on fewer
# files than the repository has.
# Every Swift file but the package manifest, which no target compiles.
swift_files="$(cd "${ROOT}" && git ls-files --cached --others --exclude-standard -- '*.swift' ':!:**/Package.swift' | wc -l | tr -d ' ')"
"${ROOT}/scripts/tools/swiftlint.sh" analyze --strict --compiler-log-path "${OUT}/build.log" 2>&1 |
  tee "${OUT}/analyze.txt" | sed -E '/^(Analyzing|Collecting) /d'
python3 "${CHECK}" analyzed "${OUT}/analyze.txt" --files "${swift_files}" --log "${OUT}/build.log"

echo "Strict build passed: no warnings, the strict flags on every module, and a clean swiftlint analyze."
