#!/usr/bin/env bash
# Build, launch and test the watch app on a watchOS simulator, from the
# terminal. Every step Xcode would do by hand is here, so it repeats exactly.
#
# Usage: scripts/watch-sim.sh <step>...
#   device   find or create the simulator "ChronoTarot Watch 26" (newest watchOS 26 runtime)
#   build    build the "ChronoTarot Watch App" scheme for that simulator
#   launch   boot it, install the app, launch it, and save a screenshot
#   test     run the scheme's UI tests on it
#   clean    delete the build products this script made (.build/DerivedData)
#
# Steps run in the order given: scripts/watch-sim.sh device build launch
#
# Before building it checks free disk and available memory, and stops with a
# message rather than filling the disk. WATCH_SIM_MIN_FREE_MB and
# WATCH_SIM_MIN_RAM_MB change the limits (defaults 4096 and 3072).
set -euo pipefail

# From the script's own path, not from git: in a linked worktree git exports
# GIT_DIR to hooks, and `rev-parse --show-toplevel` then answers with the
# current directory instead of the top of the tree.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
readonly ROOT
readonly PROJECT="${ROOT}/App/ChronoTarot.xcodeproj"
readonly SCHEME="ChronoTarot Watch App"
readonly DEVICE_NAME="ChronoTarot Watch 26"
readonly DEVICE_TYPE="com.apple.CoreSimulator.SimDeviceType.Apple-Watch-Series-11-46mm"
readonly DERIVED_DATA="${ROOT}/.build/DerivedData"
readonly PRODUCT="${DERIVED_DATA}/Build/Products/Debug-watchsimulator/${SCHEME}.app"
readonly SCREENSHOT="${ROOT}/.build/screenshots/launch-watchos26.png"
readonly MIN_FREE_MB="${WATCH_SIM_MIN_FREE_MB:-4096}"
readonly MIN_RAM_MB="${WATCH_SIM_MIN_RAM_MB:-3072}"

die() {
  echo "watch-sim.sh: $*" >&2
  exit 1
}

usage() {
  sed -n '5,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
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

# The newest installed watchOS 26 runtime, as "<identifier> <version>".
runtime() {
  local found
  found="$(xcrun simctl list -j runtimes | python3 -c '
import json, sys
runtimes = [
    r for r in json.load(sys.stdin)["runtimes"]
    if r.get("platform") == "watchOS" and r.get("isAvailable") and r["version"].split(".")[0] == "26"
]
runtimes.sort(key=lambda r: [int(part) for part in r["version"].split(".")])
print(runtimes[-1]["identifier"] + " " + runtimes[-1]["version"] if runtimes else "")
')"
  [[ -n ${found} ]] || die "no watchOS 26 simulator runtime is installed (xcodebuild -downloadPlatform watchOS)"
  echo "${found}"
}

# Makes sure the ChronoTarot simulator exists on that runtime, creating it if
# needed. simctl and xcodebuild both address it by its name from then on.
ensure_device() {
  local found identifier exists
  found="$(runtime)"
  identifier="${found%% *}"
  exists="$(xcrun simctl list -j devices available | python3 -c '
import json, sys
name, runtime = sys.argv[1], sys.argv[2]
devices = json.load(sys.stdin)["devices"].get(runtime, [])
print("yes" if any(d["name"] == name for d in devices) else "no")
' "${DEVICE_NAME}" "${identifier}")"
  if [[ ${exists} == "no" ]]; then
    xcrun simctl create "${DEVICE_NAME}" "${DEVICE_TYPE}" "${identifier}" >/dev/null
    echo "Created simulator ${DEVICE_NAME} on ${identifier}" >&2
  fi
}

# The xcodebuild destination for the ChronoTarot simulator.
destination() {
  local found
  found="$(runtime)"
  echo "platform=watchOS Simulator,OS=${found#* },name=${DEVICE_NAME}"
}

step_device() {
  ensure_device
  local where
  where="$(destination)"
  echo "Simulator ready: ${where}"
}

step_build() {
  require_resources
  ensure_device
  local where
  where="$(destination)"
  xcodebuild build \
    -project "${PROJECT}" \
    -scheme "${SCHEME}" \
    -destination "${where}" \
    -derivedDataPath "${DERIVED_DATA}" \
    -quiet
  echo "Built ${PRODUCT#"${ROOT}/"}"
}

step_launch() {
  [[ -d ${PRODUCT} ]] || die "no build at ${PRODUCT#"${ROOT}/"}; run the build step first"
  ensure_device
  local id
  id="$(bundle_id)"
  xcrun simctl bootstatus "${DEVICE_NAME}" -b
  xcrun simctl install "${DEVICE_NAME}" "${PRODUCT}"
  xcrun simctl launch "${DEVICE_NAME}" "${id}"
  mkdir -p "$(dirname "${SCREENSHOT}")"
  xcrun simctl io "${DEVICE_NAME}" screenshot "${SCREENSHOT}"
  echo "Launched ${id}; screenshot at ${SCREENSHOT#"${ROOT}/"}"
}

step_test() {
  require_resources
  ensure_device
  local where
  where="$(destination)"
  xcodebuild test \
    -project "${PROJECT}" \
    -scheme "${SCHEME}" \
    -destination "${where}" \
    -derivedDataPath "${DERIVED_DATA}"
}

step_clean() {
  rm -rf "${DERIVED_DATA}" "$(dirname "${SCREENSHOT}")"
  echo "Removed ${DERIVED_DATA#"${ROOT}/"}"
}

main() {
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
