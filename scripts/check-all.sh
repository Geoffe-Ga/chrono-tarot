#!/usr/bin/env bash
# The one quality gate. CI runs this exact script, and so does the pre-push
# hook, so "green here" and "green in CI" mean the same thing.
#
# Usage: scripts/check-all.sh
#
# On Linux it runs the static checks only, and says so: the package and watch
# tests need macOS, and CI's "Domain tests" and watchOS jobs run them.
# On macOS it also runs the package tests with their coverage thresholds, the
# strict build (no warnings, the strict compiler flags, swiftlint analyze), and
# the watch scheme's tests (the UI tests and the package's unit tests) on a
# watchOS 26 and a watchOS 27 simulator. The watchOS 26 leg also runs the
# StoreKit tests, which do not run on watchOS 27 (docs/adr/0036, #253), and the
# UI tests again on a 40 mm simulator, the smallest screen. CHECK_ALL_WATCH_OS picks which of
# those two legs run (default "26 27"); a leg left out is printed as NOT RUN,
# and a requested leg whose runtime is missing fails the gate. The NOT RUN
# lines come before the verdict, and the verdict names what did not run
# (scripts/ci/gate-verdict.sh).
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT
cd "${ROOT}"

# The watchOS legs to run on macOS: 26, 27, or both. Checked before anything
# runs, so a typo cannot turn into a gate that quietly tests less.
read -r -a WATCH_LEGS <<<"${CHECK_ALL_WATCH_OS-26 27}"
if [[ ${#WATCH_LEGS[@]} -eq 0 ]]; then
  echo 'check-all.sh: CHECK_ALL_WATCH_OS is empty; set it to "26", "27" or "26 27" (the default).' >&2
  exit 2
fi
for leg in "${WATCH_LEGS[@]}"; do
  if [[ ${leg} != "26" && ${leg} != "27" ]]; then
    echo "check-all.sh: CHECK_ALL_WATCH_OS has '${leg}'; it takes 26 and/or 27 (default \"26 27\")." >&2
    exit 2
  fi
done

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

step "UI-test settings pins match Setting (every setting pinned off, docs/adr/0020)"
python3 "${ROOT}/scripts/ci/settings_pins.py"

step "CI script self-test (the test scripts fail loudly; CI runs them as the spec says)"
python3 "${ROOT}/scripts/ci/scripts_selftest.py"

step "Python tooling tests (pytest: the coverage gate, the strict build checks, the archive guard, the settings pins and the deck tool)"
# No cache directory: the tests write nothing into the tree. pytest exits
# non-zero when it collects no tests, so an empty run cannot pass; one run per
# directory, so neither can be empty behind the other's tests.
for tests in scripts/ci/tests scripts/deck_tool/tests; do
  python3 -m pytest -p no:cacheprovider -q "${ROOT}/${tests}"
done

os="$(uname -s)"
if [[ ${os} != "Darwin" ]]; then
  "${ROOT}/scripts/ci/gate-verdict.sh" linux "${WATCH_LEGS[*]}"
  exit 0
fi

# The package's unit tests run here on the Mac host, for the coverage gate:
# swift test --enable-code-coverage is what writes the report coverage_gate.py
# reads. The watch legs below run the same tests again on each watchOS
# simulator, through the watch scheme (#73).
step "Package tests on the Mac host (ChronoTarotKit, with the coverage thresholds of docs/SPEC.md 12.3)"
"${ROOT}/scripts/test-package.sh"

step "Strict build (no warnings, the strict compiler flags, swiftlint analyze)"
"${ROOT}/scripts/strict-build.sh"

for leg in 26 27; do
  if [[ " ${WATCH_LEGS[*]} " == *" ${leg} "* ]]; then
    step "Watch app build and tests on watchOS ${leg}: the UI tests and the package's unit tests"
    "${ROOT}/scripts/test-watch.sh" "${leg}"
    if [[ ${leg} == "26" ]]; then
      step "StoreKit tests on watchOS 26, in their own host app"
      "${ROOT}/scripts/test-watch.sh" 26 --store-tests
      # S1 and S2 must hold on the smallest screen watchOS 26 runs on (owner
      # ruling on #36): every UI test again, on a 40 mm simulator, as CI runs
      # them (#175).
      # xcodebuild test leaves no .xctestrun file, so build the test products
      # the way CI's build-for-testing job does first.
      step "Watch app UI tests on watchOS 26 on the smallest watch (40 mm)"
      "${ROOT}/scripts/watch-sim.sh" --os 26 build-for-testing
      WATCH_SIM_SCREEN=40mm "${ROOT}/scripts/test-watch.sh" 26 --without-building
    fi
  fi
done

# What did not run here, then the verdict, which names it (#74).
"${ROOT}/scripts/ci/gate-verdict.sh" macos "${WATCH_LEGS[*]}"
