#!/usr/bin/env bash
# Run a command inside the pinned Swift image (SWIFT_TOOLCHAIN_IMAGE in
# scripts/tools/versions.env), with the repository mounted at its own path and
# owned by the calling user. Linux uses this for SwiftLint and for the domain
# tests, so both get the same toolchain whatever the host has installed.
#
# Usage: scripts/tools/swift-image.sh <command> [argument...]
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
readonly ROOT

# shellcheck source=scripts/tools/versions.env
source "${ROOT}/scripts/tools/versions.env"

if [[ $# -eq 0 ]]; then
  sed -n '7p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//' >&2
  exit 2
fi

if ! command -v docker >/dev/null 2>&1 || ! docker info >/dev/null 2>&1; then
  echo "swift-image.sh: this runs inside the pinned Swift image, and no Docker" >&2
  echo "daemon is reachable. Start Docker (for example with 'dockerd') and run" >&2
  echo "this again." >&2
  exit 1
fi

user_id="$(id -u)"
group_id="$(id -g)"
exec docker run --rm \
  --user "${user_id}:${group_id}" \
  --env HOME=/tmp \
  --volume "${ROOT}:${ROOT}" \
  --workdir "${ROOT}" \
  "${SWIFT_TOOLCHAIN_IMAGE}" \
  "$@"
