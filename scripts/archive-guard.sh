#!/usr/bin/env bash
# Archive the iOS container scheme unsigned and check what came out
# (docs/SPEC.md 12.4, REL-9, REL-10, NFR-4, S7). CI's "Archive guard" job runs it.
#
# Usage:
#   scripts/archive-guard.sh                                      archive the ChronoTarot scheme, then inspect it
#   scripts/archive-guard.sh --inspect ARCHIVE [--bundle-id ID]   inspect an existing .xcarchive only
#
# It fails, with a message starting "archive-guard:", unless the archive holds
# the empty iOS container ChronoTarot.app, the watch app is embedded in
# ChronoTarot.app/Watch/ and is watch-only, the watch app embeds the widget
# extension in PlugIns/ (docs/adr/0028), the watch app is at most 60 MB
# (60,000,000 bytes, uncompressed, before thinning), and the watch app holds
# no development pack (docs/adr/0016), no Debug-only UI-test hook (QE-8),
# no fake entitlements (docs/adr/0030) and no networking framework or class
# (non-negotiable 2), unless the archive holds no .storekit file
# (docs/adr/0036), and unless the watch app and the widget extension each
# hold a privacy manifest that says what it should (NFR-6).
# scripts/ci/archive_guard.py does the inspection and documents each check; it
# needs no Xcode, so its tests run in the gate on any machine.
#
# Nothing is signed: CODE_SIGNING_ALLOWED=NO turns signing off for every target,
# and no identity, certificate or App Store Connect key is used.
#
# Once the archive passes, the guard proves it is not vacuous on that same
# archive: a copy with the watch app taken out of ChronoTarot.app/Watch/, a
# copy with the container taken out, a copy with the widget extension taken
# out of the watch app, a copy without each bundle's privacy manifest, a copy
# whose widget extension names NSURLSession, a copy with the development pack added
# to the watch app, a copy with each development pack copied into Decks/, a
# copy holding each of the eight UI-test hooks' launch arguments, a copy that
# names the fake entitlements, a copy with a .storekit file in the watch app, and, with the real-deck check armed, a copy
# without Decks/, must each fail with their own message (docs/adr/0016).
#
# The archive and its log stay in .build/archive. ARCHIVE_GUARD_OUT moves them
# to another directory below .build/ or $TMPDIR, and anywhere else is refused.
# The DerivedData it builds into is removed at the end, so the disk does not
# fill up.
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT
readonly OUT="${ARCHIVE_GUARD_OUT:-${ROOT}/.build/archive}"
readonly DERIVED_DATA="${OUT}/DerivedData"
readonly ARCHIVE="${OUT}/ChronoTarot.xcarchive"
readonly INSPECT="${ROOT}/scripts/ci/archive_guard.py"
readonly CONTAINER_PATH="Products/Applications/ChronoTarot.app"
readonly WATCH_PATH="${CONTAINER_PATH}/Watch/ChronoTarot Watch App.app"
readonly WIDGETS_PATH="${WATCH_PATH}/PlugIns/ChronoTarot Widgets.appex"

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

# The script deletes what it made in OUT, so OUT must be a directory of its own
# below .build/ or the temporary directory: never ".", $HOME, the repository,
# or the temporary directory itself.
mkdir -p "${ROOT}/.build" "${OUT}"
out_real="$(cd "${OUT}" && pwd -P)"
build_real="$(cd "${ROOT}/.build" && pwd -P)"
tmp_real="$(cd "${TMPDIR:-/tmp}" && pwd -P)"
if [[ ${out_real} != "${build_real}"/* && ${out_real} != "${tmp_real}"/* ]]; then
  echo "archive-guard: ARCHIVE_GUARD_OUT=${OUT} is not below ${build_real}/ or ${tmp_real}/; refusing to write there" >&2
  exit 2
fi

os="$(uname -s)"
[[ ${os} == "Darwin" ]] || die "archiving needs macOS and Xcode; --inspect runs anywhere"

# Only the paths this script makes, never OUT itself.
rm -rf "${ARCHIVE}" "${DERIVED_DATA}" "${OUT}/without.xcarchive" "${OUT}/archive.log"
trap 'rm -rf "${DERIVED_DATA}"' EXIT

xcodebuild -version
echo "==> Archiving the ChronoTarot scheme, unsigned (log: ${OUT#"${ROOT}/"}/archive.log)"
# The container is an iOS target, so the destination is a generic iOS device;
# the watch app builds for watchOS as its dependency. No -configuration: the
# scheme's Archive action chooses it, as it does for an Organizer archive, so
# the guard inspects what would ship (#100). scripts/xcodeproj/check.py pins
# that action to Release.
if ! xcodebuild archive \
  -project "${ROOT}/App/ChronoTarot.xcodeproj" \
  -scheme ChronoTarot \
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

# Takes one path out of a copy of the archive and requires the inspection to
# fail with the given message.
expect_failure() {
  local removed="$1" message="$2"
  local copy="${OUT}/without.xcarchive" output
  rm -rf "${copy}"
  cp -R "${ARCHIVE}" "${copy}"
  rm -rf "${copy:?}/${removed}"
  if output="$(python3 "${INSPECT}" "${copy}" 2>&1)"; then
    die "the guard passed this archive with ${removed} taken out; its check is vacuous"
  fi
  [[ ${output} == *"${message}"* ]] || die "taking out ${removed} failed with the wrong message: ${output}"
  echo "    without ${removed}: ${message}"
  rm -rf "${copy}"
}

echo "==> Proving the guard on this archive"
expect_failure "${CONTAINER_PATH}/Watch" "archive-guard: watch app not embedded in ChronoTarot.app/Watch/"
expect_failure "${CONTAINER_PATH}" "archive-guard: container ChronoTarot.app missing from archive"
expect_failure "${WIDGETS_PATH}" \
  "archive-guard: the widget extension is not embedded in the watch app's PlugIns/ (docs/adr/0028)"
expect_failure "${WATCH_PATH}/PrivacyInfo.xcprivacy" \
  "archive-guard: the watch app holds no PrivacyInfo.xcprivacy; each bundle needs its own (NFR-6)"
expect_failure "${WIDGETS_PATH}/PrivacyInfo.xcprivacy" \
  "archive-guard: the widget extension holds no PrivacyInfo.xcprivacy; each bundle needs its own (NFR-6)"

# Changes a copy of the archive's watch app and requires the inspection, given
# any further arguments, to fail with the given message (docs/adr/0016).
expect_deck_failure() {
  local change="$1" message="$2"
  shift 2
  local copy="${OUT}/without.xcarchive" output watch
  rm -rf "${copy}"
  cp -R "${ARCHIVE}" "${copy}"
  watch="$(find "${copy}/${CONTAINER_PATH}/Watch" -maxdepth 1 -name '*.app' -print -quit)"
  case "${change}" in
    "with the development pack added")
      mkdir -p "${watch}/DevelopmentDecks/development"
      printf '{}\n' >"${watch}/DevelopmentDecks/development/deck.json"
      ;;
    "with the UI-test hook added")
      # What a Release built without #if DEBUG around the hook would hold.
      printf '%s' "-ChronoTarotUITestFailFirstDeckLoad" >"${watch}/UITestHook"
      ;;
    "with the hold-reveal hook added")
      printf '%s' "-ChronoTarotUITestHoldReveal" >"${watch}/UITestHook"
      ;;
    "with the in-memory journal hook added")
      printf '%s' "-ChronoTarotUITestInMemoryJournal" >"${watch}/UITestHook"
      ;;
    "with the reversed journal entry hook added")
      printf '%s' "-ChronoTarotUITestReversedJournalEntry" >"${watch}/UITestHook"
      ;;
    "with the reduce-motion hook added")
      printf '%s' "-ChronoTarotUITestReduceMotion" >"${watch}/UITestHook"
      ;;
    "with the open-on hook added")
      printf '%s' "-ChronoTarotUITestOpenOn" >"${watch}/UITestHook"
      ;;
    "with the owned-deck hook added")
      printf '%s' "-ChronoTarotUITestOwnPremiumTestDeck" >"${watch}/UITestHook"
      ;;
    "with the StoreKit hook added")
      printf '%s' "-ChronoTarotUITestStoreKit" >"${watch}/UITestHook"
      ;;
    "with the fake entitlements added")
      # What a Release that compiled the fake in would name in its binary.
      printf '%s' "FakeEntitlementProvider" >"${watch}/Entitlements"
      ;;
    "with networking in the widget extension")
      # What a widget that called URLSession would name in its binary.
      printf '%s' "NSURLSession" >"${watch}/PlugIns/ChronoTarot Widgets.appex/Networking"
      ;;
    "with the StoreKit test products added")
      cp "${ROOT}/App/Products.storekit" "${watch}/Products.storekit"
      ;;
    "armed, with Decks/ taken out")
      rm -rf "${watch:?}/Decks"
      ;;
    "with the development pack copied into Decks/")
      mkdir -p "${watch}/Decks/development"
      cp "${ROOT}/DevelopmentDecks/development/deck.json" "${watch}/Decks/development/deck.json"
      ;;
    "with the premium test pack copied into Decks/")
      mkdir -p "${watch}/Decks/premium-test"
      cp "${ROOT}/DevelopmentDecks/premium-test/deck.json" "${watch}/Decks/premium-test/deck.json"
      ;;
    *) die "unknown change: ${change}" ;;
  esac
  if output="$(python3 "${INSPECT}" "${copy}" "$@" 2>&1)"; then
    die "the guard passed this archive ${change}; its check is vacuous"
  fi
  [[ ${output} == *"${message}"* ]] || die "the archive ${change} failed with the wrong message: ${output}"
  echo "    ${change}: ${message}"
  rm -rf "${copy}"
}

expect_deck_failure "with the development pack added" \
  "archive-guard: the watch app holds DevelopmentDecks/, the placeholder packs only Debug builds may bundle (docs/adr/0016)"
# Location alone does not make a pack real (#100).
expect_deck_failure "with the development pack copied into Decks/" \
  "archive-guard: Decks/ holds a development pack (['development']); it is placeholder content, never a real deck (docs/adr/0016)"
expect_deck_failure "with the premium test pack copied into Decks/" \
  "archive-guard: Decks/ holds a development pack (['premium-test']); it is placeholder content, never a real deck (docs/adr/0016)"
expect_deck_failure "with the UI-test hook added" \
  "archive-guard: the watch app holds the Debug-only UI-test hook -ChronoTarotUITestFailFirstDeckLoad in ['UITestHook']; Release must compile it out (QE-8)"
expect_deck_failure "with the hold-reveal hook added" \
  "archive-guard: the watch app holds the Debug-only UI-test hook -ChronoTarotUITestHoldReveal in ['UITestHook']; Release must compile it out (QE-8)"
expect_deck_failure "with the in-memory journal hook added" \
  "archive-guard: the watch app holds the Debug-only UI-test hook -ChronoTarotUITestInMemoryJournal in ['UITestHook']; Release must compile it out (QE-8)"
expect_deck_failure "with the reversed journal entry hook added" \
  "archive-guard: the watch app holds the Debug-only UI-test hook -ChronoTarotUITestReversedJournalEntry in ['UITestHook']; Release must compile it out (QE-8)"
expect_deck_failure "with the reduce-motion hook added" \
  "archive-guard: the watch app holds the Debug-only UI-test hook -ChronoTarotUITestReduceMotion in ['UITestHook']; Release must compile it out (QE-8)"
expect_deck_failure "with the open-on hook added" \
  "archive-guard: the watch app holds the Debug-only UI-test hook -ChronoTarotUITestOpenOn in ['UITestHook']; Release must compile it out (QE-8)"
expect_deck_failure "with the owned-deck hook added" \
  "archive-guard: the watch app holds the Debug-only UI-test hook -ChronoTarotUITestOwnPremiumTestDeck in ['UITestHook']; Release must compile it out (QE-8)"
expect_deck_failure "with the StoreKit hook added" \
  "archive-guard: the watch app holds the Debug-only UI-test hook -ChronoTarotUITestStoreKit in ['UITestHook']; Release must compile it out (QE-8)"
expect_deck_failure "with the fake entitlements added" \
  "archive-guard: the watch app names the Debug-only FakeEntitlementProvider in ['Entitlements']; Release must compile it out, or a deck could be owned without a purchase (docs/adr/0030)"
expect_deck_failure "with networking in the widget extension" \
  "archive-guard: the watch app names NSURLSession in ['PlugIns/ChronoTarot Widgets.appex/Networking']; the app makes no network requests of its own (non-negotiable 2)"
expect_deck_failure "with the StoreKit test products added" \
  "archive-guard: the archive holds StoreKit test products (['${WATCH_PATH}/Products.storekit']); they are for the StoreKit tests alone (docs/adr/0036)"
# The real-deck check is armed by #25 (REAL_DECK_REQUIRED); armed by hand
# here, it must already fail an archive without real decks.
expect_deck_failure "armed, with Decks/ taken out" \
  "archive-guard: the watch app holds no real deck pack in Decks/; a Release needs at least one (docs/adr/0016)" \
  --require-real-deck
echo "archive-guard: the archive passes, and fails without the watch app, the container, the widget extension or either privacy manifest, with networking in the widget extension, with a development pack in DevelopmentDecks/ or Decks/, with any UI-test hook, with the fake entitlements, with StoreKit test products, or, armed, without a real deck."
