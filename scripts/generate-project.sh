#!/usr/bin/env bash
# Generate App/ChronoTarot.xcodeproj from App/project.yml with the pinned
# XcodeGen (docs/adr/0010-generate-the-xcode-project-with-pinned-xcodegen.md).
#
# Usage:
#   scripts/generate-project.sh           regenerate the project in place
#   scripts/generate-project.sh --check   regenerate, and fail if anything changed
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT
readonly APP_DIR="${ROOT}/App"
readonly PROJECT="${APP_DIR}/ChronoTarot.xcodeproj"
# XcodeGen writes the entitlements files and the widget extension's
# Info.plist from App/project.yml too, so the check covers them as it covers
# the project (docs/adr/0024, docs/adr/0028).
readonly ENTITLEMENTS_DIR="${APP_DIR}/Config"

usage() {
  sed -n '5,7p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

check=false
case "${1:-}" in
  "") ;;
  --check) check=true ;;
  -h | --help)
    usage
    exit 0
    ;;
  *)
    usage >&2
    exit 2
    ;;
esac

os="$(uname -s)"
if [[ ${os} != "Darwin" ]]; then
  if "${check}"; then
    # Said out loud rather than passed quietly: this check did not run here.
    echo "SKIPPED: the regeneration check needs macOS, where XcodeGen runs."
    echo "         It runs on every Mac through this script, and CI's \"Strict build (watchOS 27)\" job enforces it."
    exit 0
  fi
  echo "generate-project.sh: XcodeGen runs on macOS only." >&2
  exit 1
fi

"${ROOT}/scripts/tools/install.sh" >/dev/null

generate() {
  # --no-env: the project must not depend on who generated it, so XcodeGen
  # does not expand environment variables. No --use-cache: a cache would let
  # the check pass without generating anything.
  "${ROOT}/.tools/bin/xcodegen" generate --spec "${APP_DIR}/project.yml" --no-env --quiet
}

if ! "${check}"; then
  generate
  echo "Generated ${PROJECT#"${ROOT}/"}"
  exit 0
fi

snapshot="$(mktemp -d)"
trap 'rm -rf "${snapshot}"' EXIT
if [[ -d ${PROJECT} ]]; then
  cp -R "${PROJECT}" "${snapshot}/before"
else
  mkdir "${snapshot}/before"
fi
mkdir "${snapshot}/entitlements-before" "${snapshot}/entitlements-after"
find "${ENTITLEMENTS_DIR}" -maxdepth 1 \( -name '*.entitlements' -o -name '*-Info.plist' \) -exec cp {} "${snapshot}/entitlements-before/" \;

generate

find "${ENTITLEMENTS_DIR}" -maxdepth 1 \( -name '*.entitlements' -o -name '*-Info.plist' \) -exec cp {} "${snapshot}/entitlements-after/" \;
if ! diff -r -x xcuserdata "${snapshot}/before" "${PROJECT}" ||
  ! diff -r "${snapshot}/entitlements-before" "${snapshot}/entitlements-after"; then
  echo >&2
  echo "generate-project.sh: App/ChronoTarot.xcodeproj, an entitlements file or an Info.plist did not match App/project.yml." >&2
  echo "They have been regenerated in place; review the diff above and commit it." >&2
  echo "Change the project through App/project.yml, never by editing the project, entitlements or Info.plist files." >&2
  exit 1
fi
echo "App/ChronoTarot.xcodeproj, its entitlements and its Info.plist files match App/project.yml."
