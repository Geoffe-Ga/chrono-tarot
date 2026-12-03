#!/usr/bin/env bash
# Archive the iOS container scheme unsigned and check what came out
# (docs/SPEC.md 12.4, REL-9, REL-10, NFR-4, S7). CI's "Archive guard" job runs it.
#
# Usage:
#   scripts/archive-guard.sh                         archive the ChronoTarot scheme, then inspect it
#   scripts/archive-guard.sh --inspect ARCHIVE [--bundle-id ID]   inspect an existing .xcarchive only
#
# It fails, with a message starting "archive-guard:", unless the archive holds
# the empty iOS container ChronoTarot.app, the watch app is embedded in
# ChronoTarot.app/Watch/ and is watch-only, and the watch app is at most 60 MB
# (60,000,000 bytes, uncompressed, before thinning). scripts/ci/archive_guard.py
# does the inspection and documents each check; it needs no Xcode, so its tests
# run in the gate on any machine.
#
# Nothing is signed: CODE_SIGNING_ALLOWED=NO turns signing off for every target,
# and no identity, certificate or App Store Connect key is used.
#
# The archive and its log stay in .build/archive; the DerivedData it builds into
# is removed at the end, so the disk does not fill up.
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT
readonly OUT="${ROOT}/.build/archive"
readonly DERIVED_DATA="${OUT}/DerivedData"
readonly ARCHIVE="${OUT}/ChronoTarot.xcarchive"
readonly INSPECT="${ROOT}/scripts/ci/archive_guard.py"

die() {
  echo "archive-guard: $*" >&2
  exit 1
}

usage() {
  sed -n '5,7p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

case "${1:-}" in
  "") ;;
  --inspect)
    [[ $# -ge 2 ]] || {
      usage >&2
      exit 2
    }
    shift
    exec python3 "${INSPECT}" "$@"
    ;;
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
[[ ${os} == "Darwin" ]] || die "archiving needs macOS and Xcode; --inspect runs anywhere"

rm -rf "${OUT}"
mkdir -p "${OUT}"
trap 'rm -rf "${DERIVED_DATA}"' EXIT

xcodebuild -version
echo "==> Archiving the ChronoTarot scheme, unsigned (log: ${OUT#"${ROOT}/"}/archive.log)"
# The container is an iOS target, so the destination is a generic iOS device;
# the watch app builds for watchOS as its dependency.
if ! xcodebuild archive \
  -project "${ROOT}/App/ChronoTarot.xcodeproj" \
  -scheme ChronoTarot \
  -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath "${ARCHIVE}" \
  -derivedDataPath "${DERIVED_DATA}" \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" >"${OUT}/archive.log" 2>&1; then
  # Display only: the archive has already failed, and die below says so.
  grep -E '(error|warning):' "${OUT}/archive.log" | sort -u | head -n 60 >&2 || true
  tail -n 20 "${OUT}/archive.log" >&2
  die "the archive failed; the full log is ${OUT}/archive.log"
fi

echo "==> Inspecting ${ARCHIVE#"${ROOT}/"}"
python3 "${INSPECT}" "${ARCHIVE}"
