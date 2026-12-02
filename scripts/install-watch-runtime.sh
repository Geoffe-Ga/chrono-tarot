#!/usr/bin/env bash
# Install the pinned watchOS 26 simulator runtime for the selected Xcode.
#
# Usage: scripts/install-watch-runtime.sh 26
#
# GitHub's xcode-27 runner image ships watchOS 27 simulator runtimes only, so
# CI's watchOS 26 leg downloads one (docs/adr/0011-download-the-watchos-26-runtime-in-ci.md).
# The version, build and architecture are pinned in scripts/tools/versions.env.
# If that build is already installed this does nothing; otherwise it downloads
# it with `xcodebuild -downloadPlatform`, and fails unless that exact build is
# then installed. The watchOS 27 runtime ships with Xcode 27 and is not handled
# here.
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT

# shellcheck source=scripts/tools/versions.env
source "${ROOT}/scripts/tools/versions.env"

die() {
  echo "install-watch-runtime.sh: $*" >&2
  exit 1
}

usage() {
  sed -n '4p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

if [[ $# -ne 1 || $1 != "26" ]]; then
  usage >&2
  exit 2
fi

os="$(uname -s)"
[[ ${os} == "Darwin" ]] || die "simulator runtimes need macOS"

readonly WANTED="watchOS ${WATCHOS_26_RUNTIME_VERSION} (${WATCHOS_26_RUNTIME_BUILD})"

# Prints "yes" if the pinned build is installed and available, "no" if not.
installed() {
  xcrun simctl list -j runtimes | python3 -c '
import json, sys
build = sys.argv[1]
runtimes = json.load(sys.stdin)["runtimes"]
print("yes" if any(
    r.get("platform") == "watchOS" and r.get("buildversion") == build and r.get("isAvailable")
    for r in runtimes
) else "no")
' "${WATCHOS_26_RUNTIME_BUILD}"
}

answer="$(installed)"
if [[ ${answer} == "yes" ]]; then
  echo "${WANTED} is already installed."
  exit 0
fi

echo "Downloading ${WANTED} (${WATCHOS_RUNTIME_ARCHITECTURE})"
started="${SECONDS}"
xcodebuild -downloadPlatform watchOS \
  -buildVersion "${WATCHOS_26_RUNTIME_VERSION}" \
  -architectureVariant "${WATCHOS_RUNTIME_ARCHITECTURE}"
answer="$(installed)"
if [[ ${answer} != "yes" ]]; then
  xcrun simctl list runtimes >&2
  die "the download finished, but ${WANTED} is not an available runtime (the list is above)"
fi
echo "Installed ${WANTED} in $((SECONDS - started)) s."
