#!/usr/bin/env bash
# Build, launch and test the watch app on a watchOS simulator, from the
# terminal. Every step Xcode would do by hand is here, so it repeats exactly.
#
# Usage: scripts/watch-sim.sh [--os 26|27] <step>...
#   --os     the watchOS major version to run on (default 26)
#   device   find or create the simulator "ChronoTarot Watch <os>" (pinned 26.2, or newest 27)
#   build    build the "ChronoTarot Watch App" scheme for that simulator
#   launch   boot it, install the app, launch it, and save a screenshot
#   test     boot it, then run the scheme's UI tests on it
#   build-for-testing      build the app and its UI tests for any watchOS simulator, and run nothing
#   test-without-building  boot it, then run the UI tests that build-for-testing made
#   clean    delete the build products this script made (.build/DerivedData)
#
# Steps run in the order given: scripts/watch-sim.sh --os 27 device build launch
#
# The simulator is an "Apple Watch Series 12 (46mm)" on watchOS 27, as GitHub's
# runner image names it, and an "Apple Watch Series 11 (46mm)" on watchOS 26.
# A missing runtime or device type is an error, never a skip.
#
# build-for-testing and test-without-building split one test run across two
# machines. CI builds with Xcode 27 on the xcode-27 image and runs the tests on
# the macos-26 image's preinstalled watchOS 26 simulators
# (docs/adr/0013-test-watchos-26-on-the-macos-26-image.md).
# test-without-building runs the one .xctestrun file in the build products, and
# fails if there is none or more than one.
#
# launch and test wait for the simulator to finish booting (simctl bootstatus
# -b) before they install anything. Left to boot a new simulator itself,
# xcodebuild launched the UI-test runner before its first boot on a freshly
# downloaded runtime had finished, and the launch failed with "Unknown
# application display identifier" (#85).
#
# Before building it checks free disk and available memory, and stops with a
# message rather than filling the disk. WATCH_SIM_MIN_FREE_MB and
# WATCH_SIM_MIN_RAM_MB change the limits (defaults 4096 and 3072).
# WATCH_SIM_DERIVED_DATA moves the build products (default .build/DerivedData).
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT
readonly PROJECT="${ROOT}/App/ChronoTarot.xcodeproj"
readonly SCHEME="ChronoTarot Watch App"
readonly DERIVED_DATA="${WATCH_SIM_DERIVED_DATA:-${ROOT}/.build/DerivedData}"
readonly PRODUCTS="${DERIVED_DATA}/Build/Products"
readonly PRODUCT="${PRODUCTS}/Debug-watchsimulator/${SCHEME}.app"
readonly MIN_FREE_MB="${WATCH_SIM_MIN_FREE_MB:-4096}"
readonly MIN_RAM_MB="${WATCH_SIM_MIN_RAM_MB:-3072}"

# The pinned watchOS 26 runtime: WATCHOS_26_RUNTIME_VERSION and _BUILD.
# shellcheck source=scripts/tools/versions.env
source "${ROOT}/scripts/tools/versions.env"

die() {
  echo "watch-sim.sh: $*" >&2
  exit 1
}

usage() {
  sed -n '5,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

# Set by --os in main().
WATCH_OS=26
DEVICE_NAME="ChronoTarot Watch 26"
DEVICE_TYPE_NAME="Apple Watch Series 11 (46mm)"
SCREENSHOT="${ROOT}/.build/screenshots/launch-watchos26.png"

select_os() {
  case "$1" in
    26) DEVICE_TYPE_NAME="Apple Watch Series 11 (46mm)" ;;
    27) DEVICE_TYPE_NAME="Apple Watch Series 12 (46mm)" ;;
    *)
      usage >&2
      exit 2
      ;;
  esac
  WATCH_OS="$1"
  DEVICE_NAME="ChronoTarot Watch $1"
  SCREENSHOT="${ROOT}/.build/screenshots/launch-watchos$1.png"
}

# How to get a runtime this script did not find.
install_hint() {
  if [[ ${WATCH_OS} == "26" ]]; then
    echo "Install it with 'xcodebuild -downloadPlatform watchOS -buildVersion ${WATCHOS_26_RUNTIME_VERSION}'"
  else
    echo "Install the watchOS 27 runtime: it ships with Xcode 27, so select Xcode 27 (xcode-select -s, or DEVELOPER_DIR), or run 'xcodebuild -downloadPlatform watchOS' with Xcode 27 selected"
  fi
}

# The watch app's bundle identifier, from the one place it is set.
bundle_id() {
  local base
  base="$(sed -n 's/^CHRONOTAROT_BUNDLE_ID *= *\([^ ]*\) *$/\1/p' "${ROOT}/App/Config/Identity.xcconfig")"
  [[ -n ${base} ]] || die "CHRONOTAROT_BUNDLE_ID not found in App/Config/Identity.xcconfig"
  echo "${base}.watchkitapp"
}

# Free space on the volume holding the repository, in MB.
free_disk_mb() {
  df -m "${ROOT}" | awk 'NR == 2 { print $4 }'
}

# Memory the system can hand out now: free, inactive and speculative pages.
# (memory_pressure counts file-backed pages too, and reads healthy while the
# machine is swapping.)
available_ram_mb() {
  vm_stat | awk '
    /page size of/ { size = $8 }
    /^Pages (free|inactive|speculative):/ { gsub(/\./, "", $NF); pages += $NF }
    END { printf "%d\n", pages * size / 1048576 }'
}

require_resources() {
  local disk ram
  disk="$(free_disk_mb)"
  ram="$(available_ram_mb)"
  echo "Free disk ${disk} MB (need ${MIN_FREE_MB}); available memory ${ram} MB (need ${MIN_RAM_MB})"
  ((disk >= MIN_FREE_MB)) || die "not enough free disk to build; free some space or run 'scripts/watch-sim.sh clean'"
  ((ram >= MIN_RAM_MB)) || die "not enough available memory to build; stop other builds and try again"
}

# The watchOS <os> runtime to use, as "<identifier> <version>": for watchOS 26
# the build pinned in versions.env and no other, so a newer 26.x on the machine
# never changes what is tested; for watchOS 27 the newest installed, the one
# that ships with the pinned Xcode 27.
runtime() {
  local found build=""
  [[ ${WATCH_OS} == "26" ]] && build="${WATCHOS_26_RUNTIME_BUILD}"
  found="$(xcrun simctl list -j runtimes | python3 -c '
import json, sys
major, build = sys.argv[1], sys.argv[2]
runtimes = [
    r for r in json.load(sys.stdin)["runtimes"]
    if r.get("platform") == "watchOS" and r.get("isAvailable") and r["version"].split(".")[0] == major
    and (not build or r.get("buildversion") == build)
]
runtimes.sort(key=lambda r: [int(part) for part in r["version"].split(".")])
print(runtimes[-1]["identifier"] + " " + runtimes[-1]["version"] if runtimes else "")
' "${WATCH_OS}" "${build}")"
  if [[ -z ${found} ]]; then
    local hint
    hint="$(install_hint)"
    if [[ -n ${build} ]]; then
      die "watchOS ${WATCHOS_26_RUNTIME_VERSION} (${build}), the pinned watchOS 26 runtime, is not installed; no other runtime is used instead. ${hint}"
    fi
    die "no watchOS ${WATCH_OS} simulator runtime is installed. ${hint}"
  fi
  echo "${found}"
}

# The identifier of the device type, looked up by the name the runner image lists.
device_type() {
  local found
  found="$(xcrun simctl list -j devicetypes | python3 -c '
import json, sys
name = sys.argv[1]
print(next((t["identifier"] for t in json.load(sys.stdin)["devicetypes"] if t["name"] == name), ""))
' "${DEVICE_TYPE_NAME}")"
  [[ -n ${found} ]] || die "this Xcode has no device type \"${DEVICE_TYPE_NAME}\" for watchOS ${WATCH_OS}. Select Xcode 27 (xcode-select -s, or DEVELOPER_DIR)."
  echo "${found}"
}

# Makes sure the ChronoTarot simulator exists on that runtime, creating it if
# needed, and sets DESTINATION to its xcodebuild destination. simctl addresses
# it by its name, which no other simulator uses.
DESTINATION=""
ensure_device() {
  local found identifier type exists
  found="$(runtime)"
  identifier="${found%% *}"
  exists="$(xcrun simctl list -j devices available | python3 -c '
import json, sys
name, runtime = sys.argv[1], sys.argv[2]
devices = json.load(sys.stdin)["devices"].get(runtime, [])
print("yes" if any(d["name"] == name for d in devices) else "no")
' "${DEVICE_NAME}" "${identifier}")"
  if [[ ${exists} == "no" ]]; then
    type="$(device_type)"
    xcrun simctl create "${DEVICE_NAME}" "${type}" "${identifier}" >/dev/null
    echo "Created simulator ${DEVICE_NAME} (${DEVICE_TYPE_NAME}) on ${identifier}" >&2
  fi
  DESTINATION="platform=watchOS Simulator,OS=${found#* },name=${DEVICE_NAME}"
}

# Boots the simulator if it is not booted, and returns once it has finished
# booting, first-boot data migration included. simctl bootstatus waits for
# the simulator's own boot-finished signal, not for a set time, so this waits
# on a state, never on a sleep.
boot_device() {
  local started="${SECONDS}"
  xcrun simctl bootstatus "${DEVICE_NAME}" -b >/dev/null ||
    die "simulator ${DEVICE_NAME} did not finish booting"
  echo "Simulator booted: ${DESTINATION}, in $((SECONDS - started)) s"
}

step_device() {
  ensure_device
  echo "Simulator ready: ${DESTINATION}"
}

step_build() {
  ensure_device
  require_resources
  xcodebuild build \
    -project "${PROJECT}" \
    -scheme "${SCHEME}" \
    -destination "${DESTINATION}" \
    -derivedDataPath "${DERIVED_DATA}" \
    -quiet
  echo "Built ${PRODUCT#"${ROOT}/"}"
}

step_launch() {
  [[ -d ${PRODUCT} ]] || die "no build at ${PRODUCT#"${ROOT}/"}; run the build step first"
  local id
  ensure_device
  id="$(bundle_id)"
  boot_device
  xcrun simctl install "${DEVICE_NAME}" "${PRODUCT}"
  xcrun simctl launch "${DEVICE_NAME}" "${id}"
  mkdir -p "$(dirname "${SCREENSHOT}")"
  xcrun simctl io "${DEVICE_NAME}" screenshot "${SCREENSHOT}"
  echo "Launched ${id}; screenshot at ${SCREENSHOT#"${ROOT}/"}"
}

step_test() {
  ensure_device
  require_resources
  boot_device
  echo "Testing on ${DESTINATION}"
  xcodebuild test \
    -project "${PROJECT}" \
    -scheme "${SCHEME}" \
    -destination "${DESTINATION}" \
    -derivedDataPath "${DERIVED_DATA}"
}

# Builds the app, its UI-test runner and the .xctestrun file that describes
# them for any watchOS simulator. It needs no simulator and no runtime.
step_build_for_testing() {
  require_resources
  xcodebuild build-for-testing \
    -project "${PROJECT}" \
    -scheme "${SCHEME}" \
    -destination "generic/platform=watchOS Simulator" \
    -derivedDataPath "${DERIVED_DATA}" \
    -quiet
  local xctestrun
  xctestrun="$(test_run_file)"
  echo "Built the test products: ${xctestrun#"${ROOT}/"}"
}

# The one .xctestrun file in the build products.
test_run_file() {
  local found
  shopt -s nullglob
  found=("${PRODUCTS}"/*.xctestrun)
  shopt -u nullglob
  ((${#found[@]} > 0)) || die "no .xctestrun file in ${PRODUCTS#"${ROOT}/"}; run the build-for-testing step first"
  ((${#found[@]} == 1)) || die "${#found[@]} .xctestrun files in ${PRODUCTS#"${ROOT}/"}, expected one: ${found[*]}"
  echo "${found[0]}"
}

step_test_without_building() {
  local xctestrun
  xctestrun="$(test_run_file)"
  ensure_device
  require_resources
  boot_device
  echo "Testing ${xctestrun#"${ROOT}/"} on ${DESTINATION}"
  xcodebuild test-without-building \
    -xctestrun "${xctestrun}" \
    -destination "${DESTINATION}" \
    -derivedDataPath "${DERIVED_DATA}"
}

step_clean() {
  rm -rf "${DERIVED_DATA}" "${ROOT}/.build/screenshots"
  echo "Removed ${DERIVED_DATA#"${ROOT}/"}"
}

main() {
  if [[ ${1:-} == "--os" ]]; then
    select_os "${2:-}"
    shift 2
  fi
  [[ $# -gt 0 ]] || {
    usage >&2
    exit 2
  }
  local os step
  os="$(uname -s)"
  [[ ${os} == "Darwin" ]] || die "the watch simulator needs macOS"
  cd "${ROOT}"
  for step in "$@"; do
    case "${step}" in
      device) step_device ;;
      build) step_build ;;
      launch) step_launch ;;
      test) step_test ;;
      build-for-testing) step_build_for_testing ;;
      test-without-building) step_test_without_building ;;
      clean) step_clean ;;
      -h | --help) usage ;;
      *)
        usage >&2
        exit 2
        ;;
    esac
  done
}

main "$@"
