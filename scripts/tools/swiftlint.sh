#!/usr/bin/env bash
# Run the pinned SwiftLint with the arguments given.
#
# SwiftLint's custom rules need SourceKit. A Mac always has it. On Linux this
# script uses a local Swift toolchain when one is installed, and otherwise runs
# SwiftLint inside the pinned Swift image, so a Linux CI runner or a cloud
# agent session enforces exactly the rules a Mac does.
#
# Usage: scripts/tools/swiftlint.sh lint --strict
set -euo pipefail

ROOT="$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)"
readonly ROOT
readonly SWIFTLINT="${ROOT}/.tools/bin/swiftlint"

# shellcheck source=scripts/tools/versions.env
source "${ROOT}/scripts/tools/versions.env"

"${ROOT}/scripts/tools/install.sh" >/dev/null

cd "${ROOT}"

os="$(uname -s)"
if [[ ${os} == "Darwin" || -n ${LINUX_SOURCEKIT_LIB_PATH:-} ]] || command -v swift >/dev/null 2>&1; then
  exec "${SWIFTLINT}" "$@"
fi

if command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1; then
  user_id="$(id -u)"
  group_id="$(id -g)"
  exec docker run --rm \
    --user "${user_id}:${group_id}" \
    --env HOME=/tmp \
    --volume "${ROOT}:${ROOT}" \
    --workdir "${ROOT}" \
    "${SWIFT_TOOLCHAIN_IMAGE}" \
    "${SWIFTLINT}" "$@"
fi

echo "swiftlint.sh: SwiftLint needs SourceKit, and this machine has neither a" >&2
echo "Swift toolchain nor a running Docker daemon. Install Swift, or start" >&2
echo "Docker so the pinned toolchain image can be used." >&2
exit 1
