#!/usr/bin/env bash
# Print the end of scripts/check-all.sh: a NOT RUN line for each check the gate
# did not run here, then the verdict, last, naming those checks. check-all.sh
# calls it only after every check it ran has passed; a failed check has
# already stopped the gate.
#
# Usage: scripts/ci/gate-verdict.sh <macos|linux> "<watchOS legs that ran>"
#
# The legs are CHECK_ALL_WATCH_OS as check-all.sh read it: "26", "27" or
# "26 27". The verdict comes last so that nothing after it qualifies a line
# that has already said the checks passed (#74). scripts/ci/scripts_selftest.py
# checks these lines and that check-all.sh ends with this script.
set -euo pipefail

usage() {
  sed -n '7p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

if [[ $# -ne 2 ]] || [[ $1 != "macos" && $1 != "linux" ]]; then
  usage >&2
  exit 2
fi
readonly PLATFORM="$1"
readonly LEGS="$2"

# The archive guard's checks ran on fixture archives; the archive itself needs
# the iOS platform, which a development Mac may not have, and Linux never has.
# Each verdict names the archive, so each platform prints this line (#102).
readonly ARCHIVE_NOT_RUN='NOT RUN: the archive itself (scripts/archive-guard.sh). CI runs it in the "Archive guard" job.'

# Neither the gate nor CI runs these, so each platform says so, whatever legs
# ran (docs/adr/0036, #253).
readonly STORE_NOT_RUN="NOT RUN: the StoreKit tests on watchOS 27, whose simulators Apple's test store does not work on (docs/adr/0036). CI does not run them either (#253)."
readonly STORE_VERDICT="Run nowhere: the StoreKit tests on watchOS 27 (#253)."

echo
if [[ ${PLATFORM} == "linux" ]]; then
  echo "NOT RUN on Linux: the package tests, the strict build and the watch tests need macOS."
  echo 'CI runs them in the "Domain tests", "Package tests and strict build (macOS)", "Strict build (watchOS 27)", "Test (watchOS 27)" and "Test (watchOS 26)" jobs; scripts/test-package.sh runs the domain tests here in Docker.'
  echo "${ARCHIVE_NOT_RUN}"
  echo "${STORE_NOT_RUN}"
  echo "All static checks passed. Not run here: the package tests, the strict build, the archive, and the watch tests on watchOS 26 and 27. ${STORE_VERDICT}"
  exit 0
fi

echo "${ARCHIVE_NOT_RUN}"
echo "${STORE_NOT_RUN}"
not_run=()
for leg in 26 27; do
  if [[ " ${LEGS} " != *" ${leg} "* ]]; then
    echo "NOT RUN: the watch tests on watchOS ${leg}, left out by CHECK_ALL_WATCH_OS=\"${LEGS}\". CI runs them."
    not_run+=("${leg}")
  fi
done

if [[ ${#not_run[@]} -eq 0 ]]; then
  echo "All checks that ran passed. Not run here: the archive. ${STORE_VERDICT}"
else
  echo "All checks that ran passed. Not run here: the archive, and the watch tests on watchOS ${not_run[*]}. ${STORE_VERDICT}"
fi
