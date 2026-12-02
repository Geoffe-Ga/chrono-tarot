#!/usr/bin/env bash
# Run the pinned SwiftLint with the arguments given.
#
# SwiftLint's custom rules need SourceKit. On a Mac the pinned binary runs
# directly. On Linux it always runs inside the pinned Swift image, so a CI
# runner or a cloud agent session enforces exactly the rules a Mac does.
#
# A Swift toolchain on a Linux host is ignored on purpose. The release binary
# links against libraries a distribution may not ship: GitHub's ubuntu-26.04
# runner has Swift on its PATH and no libxml2.so.2. The image pins those
# libraries together with SourceKit.
#
# Usage: scripts/tools/swiftlint.sh lint --strict
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
readonly ROOT
readonly SWIFTLINT="${ROOT}/.tools/bin/swiftlint"

"${ROOT}/scripts/tools/install.sh" >/dev/null

cd "${ROOT}"

os="$(uname -s)"
if [[ ${os} == "Darwin" ]]; then
  exec "${SWIFTLINT}" "$@"
fi

exec "${ROOT}/scripts/tools/swift-image.sh" "${SWIFTLINT}" "$@"
