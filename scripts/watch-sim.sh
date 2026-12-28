#!/usr/bin/env bash
# Build, launch and test the watch app on a watchOS simulator, from the
# terminal. Every step Xcode would do by hand is here, so it repeats exactly.
#
# Usage: scripts/watch-sim.sh [--os 26|27] <step>...
#   --os     the watchOS major version to run on (default 26)
#   device   find or create this checkout's simulator, "ChronoTarot Watch <os> (<dir> <hash>)" (pinned 26.2, or newest 27)
#   build    build the "ChronoTarot Watch App" scheme for that simulator
#   launch   boot it, install the app, launch it, and save a screenshot
#   test     boot it, then run the scheme's UI tests on it
#   build-for-testing      build the app and its tests for any watchOS simulator, and run nothing
#   test-without-building  boot it, then run the UI test that build-for-testing made
#   package-tests  build ChronoTarotKit's test targets with the selected Xcode, then run them on it
#   store-tests    build the StoreKit tests and their host app with the selected Xcode, then run them on it (watchOS 26 only)
#   clean    delete the build products this script made, and this checkout's watchOS 26 and 27 simulators
#
# Steps run in the order given: scripts/watch-sim.sh --os 27 device build launch
#
# The simulator is an "Apple Watch Series 12 (46mm)" on watchOS 27, as GitHub's
# runner image names it, and an "Apple Watch Series 11 (46mm)" on watchOS 26.
# A missing runtime or device type is an error, never a skip.
#
# WATCH_SIM_SCREEN=40mm makes it an "Apple Watch SE 3 (40mm)" on either OS
# instead. The 40 mm watches have the smallest screen watchOS 26 runs on, and
# S1 and S2 must hold on them too (owner ruling on #36, 2026-12-12). It is
# then named "ChronoTarot Watch <os> 40mm (<dir> <hash>)", so it never shares a
# device with the 46 mm one, and clean deletes both. WATCH_SIM_SCREEN takes
# 46mm (the default) or 40mm; anything else, empty included, is an error. On
# 40mm, test-without-building runs every UI test, as on 46mm, the Double Tap
# UI tests and their check included on watchOS 26 (#175), and test,
# package-tests and store-tests refuse to run: only the UI tests depend on the
# screen.
#
# build-for-testing and test-without-building split one test run across two
# machines. CI builds with Xcode 27 on the xcode-27 image and runs the tests on
# the macos-26 image's preinstalled watchOS 26 simulators
# (docs/adr/0013-test-watchos-26-on-the-macos-26-image.md).
# test-without-building runs the one .xctestrun file in the build products, and
# fails if there is none or more than one.
#
# build-for-testing checks that the .xctestrun file names the UI tests and
# every ChronoTarotKit test target, and test-without-building that it names the
# UI test, which is the one test it runs. Swift Testing bundles that Xcode 27.2
# built do not load under Xcode 26.6, so on watchOS 26 the package's unit tests
# run through package-tests instead
# (docs/adr/0017-build-the-watchos-26-unit-tests-with-xcode-26.md).
#
# test, test-without-building, package-tests and store-tests each write the run's result
# bundle to <derived data>/Logs/Test/watchos<os>-<step>.xcresult, or
# watchos<os>-40mm-<step>.xcresult on the 40 mm screen, and fail after a
# passing run if any test target the run covers ran no test (#102).
#
# package-tests builds the package's own ChronoTarotKit-Package scheme, from
# Packages/ChronoTarotKit, for any watchOS simulator, into
# WATCH_SIM_PACKAGE_DERIVED_DATA (default .build/PackageDerivedData). It fails
# unless the selected Xcode's major version is the --os version, so the watchOS
# 26 unit tests build with Xcode 26 and the watchOS 26 SDK, and unless the
# .xctestrun file names every directory under Packages/ChronoTarotKit/Tests.
# Then it boots the simulator and runs them (#73).
#
# store-tests runs the app project's StoreKitTests scheme: tests of StoreKit
# itself, in an empty watch app of their own (docs/adr/0036). It refuses --os 27,
# because Apple's test store does not work on the watchOS 27 simulators (#253).
# It asks for the Xcode package-tests asks for, and for the same reason: they
# are Swift Testing tests, so Xcode 26 builds them (ADR-0017). It builds into
# WATCH_SIM_PACKAGE_DERIVED_DATA too, so CI keeps its result bundle.
#
# launch and test wait for the simulator to finish booting (simctl bootstatus
# -b) before they install anything. Left to boot a new simulator itself,
# xcodebuild launched the UI-test runner before its first boot on a freshly
# downloaded runtime had finished, and the launch failed with "Unknown
# application display identifier" (#85). bootstatus has no timeout of its own,
# so the wait fails with a clear error after WATCH_SIM_BOOT_TIMEOUT_S seconds
# (default 600) instead of hanging until the CI job's timeout cancels it (#89).
#
# Every simctl and xcodebuild call addresses the simulator by its unique device
# id, never its name: a Mac with this checkout's simulator left on another
# runtime from before the pin has two simulators of that name, and simctl could
# boot one while xcodebuild boots the other, the #85 race again (#89).
#
# Each checkout names its simulators for its own path, so runs at once from
# checkouts at different paths on one Mac never install, launch or tear down
# on the same device: one run's teardown killed the other's UI test with
# "signal kill" (#110). The name is "ChronoTarot Watch <os> (<dir> <hash>)",
# where <dir> is the checkout's directory name and <hash> the first 8 hex
# digits of the SHA-256 of its canonical path, in the main checkout, a linked
# worktree and CI's checkout alike (#114), whatever letter case or firmlink
# spelling the script was reached through (#140). WATCH_SIM_DEVICE_NAME
# replaces it when set, and must start with "ChronoTarot Watch ", so clean can
# never take a simulator someone named by hand, and must not be a name from
# before #114, so clean never takes one an older checkout may still use (#140).
# Two runs in one checkout still share one simulator. clean deletes this
# checkout's simulators on watchOS runtimes only, shutting a booted one down
# first. It lists, and never deletes, simulators
# named as before #114 ("ChronoTarot Watch <os>" or "... (<dir>)", with no
# hash), which a checkout running an older copy of this script may still use.
#
# Before building it checks free disk and available memory, and stops with a
# message rather than filling the disk. Short of memory, it first shuts down the
# simulators of this checkout that an earlier step left booted, and measures
# again: each holds over 1 GB that the build can have. A step that tests boots
# its simulator again. So do not run two of these at once in one checkout: they
# share a simulator, and the one short of memory would shut it down under the
# other. WATCH_SIM_MIN_FREE_MB and WATCH_SIM_MIN_RAM_MB change the limits
# (defaults 4096 and 3072).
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
readonly BOOT_TIMEOUT_S="${WATCH_SIM_BOOT_TIMEOUT_S:-600}"
# The test targets the scheme runs, besides the UI tests: one per directory here.
readonly PACKAGE_DIR="${ROOT}/Packages/ChronoTarotKit"
readonly PACKAGE_TESTS="${PACKAGE_DIR}/Tests"
# The scheme Xcode makes for every target of a package with more than one
# product (AppShell and Widgets, docs/adr/0028).
readonly PACKAGE_SCHEME="ChronoTarotKit-Package"
readonly PACKAGE_DERIVED_DATA="${WATCH_SIM_PACKAGE_DERIVED_DATA:-${ROOT}/.build/PackageDerivedData}"
readonly PACKAGE_PRODUCTS="${PACKAGE_DERIVED_DATA}/Build/Products"
readonly UI_TESTS="ChronoTarotUITests"
# The StoreKit tests' target, and the scheme that runs it and nothing else.
readonly STORE_TESTS="StoreKitTests"
# The Double Tap UI tests run on watchOS 26 only. The watchOS 27.2 simulator
# accepts XCUIDevice's Double Tap and reports supportsHandGestures, but
# delivers the gesture to no handGestureShortcut in the app, whatever the first
# touch, the wait or the paged TabView (#30, CI runs 48917277196 and
# 48919891663). So the watchOS 27 runs leave them out, and every watchOS 26 run
# fails unless they ran. Double Tap on watchOS 27 is a device check until a
# runtime delivers the gesture (#139).
readonly DOUBLE_TAP_TESTS="DoubleTapUITests"

# The pinned watchOS 26 runtime: WATCHOS_26_RUNTIME_VERSION and _BUILD.
# shellcheck source=scripts/tools/versions.env
source "${ROOT}/scripts/tools/versions.env"

die() {
  echo "watch-sim.sh: $*" >&2
  exit 1
}

usage() {
  sed -n '5,17p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

# The Python every parser of simctl, xcresulttool or .xctestrun output starts
# with: load(raw, what, shape) reads raw bytes as JSON, or as a property list
# with plist=True, and returns the dictionary, which must have the shape given:
# every part of it its caller reads (#140). fit(raw, what, value, shape,
# where) holds one part of it, found at <where>, to a shape of its own, so a
# caller holds to a strict shape only the entries it reads, the watchOS ones,
# and an odd entry on another platform cannot stop it (#156). A shape is a
# type, which the value must be; a string, a regular expression a string value
# must match whole; a list of one shape, which every item must have; or a
# dictionary of the keys the value must have, each with its shape, where a key
# starting "?" may be missing. Anything else stops the
# script with a message naming what it could not read, where, and how that
# begins, never with a Python traceback (#111).
# Python exits 1, so the assignment of the command substitution fails, and set
# -e ends the script there. Bash does not pass set -e into a command
# substitution, so a call to a function inside one turns it on again, as in
# "$(set -e && runtime)"; without it runtime would go on with an empty answer
# to a second, wrong error (docs/linting.md, "Shell").
# It runs under Python 3.9, the oldest a Mac's /usr/bin/python3 may be.
readonly LOAD_PY='
import json, plistlib, re, sys
def kind(value):
    name = type(value).__name__
    return ("an " if name[0] in "aeiou" else "a ") + name
def misfit(value, shape, where):
    if isinstance(shape, dict):
        if not isinstance(value, dict):
            return where + " is " + kind(value) + ", not a dict"
        for key, inner in shape.items():
            name = key.lstrip("?")
            if name in value:
                problem = misfit(value[name], inner, where + "[" + json.dumps(name) + "]")
            elif key.startswith("?"):
                problem = None
            elif where:
                problem = where + " has no " + json.dumps(name)
            else:
                problem = "it has no top-level " + json.dumps(name)
            if problem:
                return problem
        return None
    if isinstance(shape, list):
        if not isinstance(value, list):
            return where + " is " + kind(value) + ", not a list"
        return next((p for p in (misfit(v, shape[0], where + "[" + str(i) + "]") for i, v in enumerate(value)) if p), None)
    if isinstance(shape, str):
        if isinstance(value, str) and re.fullmatch(shape, value):
            return None
        return where + " is " + repr(value) + ", not of the form " + shape
    return None if isinstance(value, shape) else where + " is " + kind(value) + ", not a " + shape.__name__
def fail(raw, what, reason):
    begins = raw[:200].decode("utf-8", "replace")
    sys.exit("watch-sim.sh: cannot read " + what + " (" + reason + "); it begins " + repr(begins))
def fit(raw, what, value, shape, where):
    reason = misfit(value, shape, where)
    if reason is not None:
        fail(raw, what, reason if reason.startswith("it ") else "its " + reason)
def load(raw, what, shape=None, plist=False):
    try:
        doc = plistlib.loads(raw) if plist else json.loads(raw)
    except Exception as error:
        doc, reason = None, "it is empty" if not raw.strip() else type(error).__name__ + ": " + str(error)
    else:
        reason = None if isinstance(doc, dict) else "it holds " + kind(doc) + ", not a dictionary"
    if reason is not None:
        fail(raw, what, reason)
    fit(raw, what, doc, shape or {}, "")
    return doc
# The test tree xcresulttool prints: test nodes, each with any children.
TEST_NODE = {"?name": str, "?nodeType": str, "?result": str}
TEST_NODE["?children"] = [TEST_NODE]
TEST_TREE = {"testNodes": [TEST_NODE]}
'

# What this checkout's simulator names end with: the name of its directory and
# the first 8 hex digits of the SHA-256 of its path, as bytes. Checkouts in
# directories of one name, two worktrees called lane or two clones, still
# differ, and one checkout's name never changes from run to run (#114). The
# path is the canonical one, the one the filesystem stores: pwd -P keeps the
# spelling it was given, and macOS reaches one directory by many, through
# letter case (the filesystem ignores it) and through the /System/Volumes/Data
# firmlink. F_GETPATH asks the kernel for the directory's own path; where there
# is none (Linux, whose filesystems are case-sensitive), realpath is canonical
# (#140).
CHECKOUT_TAG="$(python3 -c '
import fcntl, hashlib, os, sys
path = os.fsencode(os.path.realpath(sys.argv[1]))
if hasattr(fcntl, "F_GETPATH"):
    handle = os.open(path, os.O_RDONLY)
    try:
        path = fcntl.fcntl(handle, fcntl.F_GETPATH, bytes(1024)).split(b"\0", 1)[0]
    finally:
        os.close(handle)
print(os.fsdecode(os.path.basename(path)), hashlib.sha256(path).hexdigest()[:8])
' "${ROOT}")"
readonly CHECKOUT_TAG
# Every simulator this script names starts with this, WATCH_SIM_DEVICE_NAME too.
readonly NAME_PREFIX="ChronoTarot Watch "
# Names as this script gave them before #114, "ChronoTarot Watch <os>" or
# "ChronoTarot Watch <os> (<dir>)", are those that match LEGACY_NAME and not
# HASHED_NAME. An older copy of the script may still use one, so none is ever
# this checkout's. Each is a regular expression that bash and Python read alike.
# A pre-#114 name for a directory whose own name ends in a space and 8 hex
# digits, "ChronoTarot Watch 26 (lane 0123abcd)", reads as hashed, and no
# pattern can tell the two apart: such a name is a valid name of today's form
# too. So clean does not list that simulator as left alone. It deletes it only
# if the name is also this checkout's own, which takes a checkout of that
# directory name whose path hashes to those digits (one in 2^32), or if
# WATCH_SIM_DEVICE_NAME names it, which it may, as it may name another
# checkout's simulator: set it to such a name only for a simulator clean may
# delete (#156).
readonly LEGACY_NAME='^ChronoTarot Watch (26|27)( \(.*\))?$'
readonly HASHED_NAME='^.* \(.* [0-9a-f]{8}\)$'

# The screen WATCH_SIM_SCREEN asks for, 46mm unless it is set. main() checks
# it is 46mm or 40mm before any simctl call.
readonly SCREEN="${WATCH_SIM_SCREEN-46mm}"

# What a simulator's name says of its screen <screen>: nothing for 46 mm, the
# size for 40 mm.
screen_suffix() {
  case "$1" in
    40mm) echo " 40mm" ;;
    *) echo "" ;;
  esac
}

# This checkout's simulator for watchOS <os>, with the screen <screen>
# (default SCREEN): WATCH_SIM_DEVICE_NAME if set, whatever the screen,
# otherwise "ChronoTarot Watch <os> (<CHECKOUT_TAG>)", or "ChronoTarot Watch
# <os> 40mm (<CHECKOUT_TAG>)" (#110, #114).
device_name() {
  if [[ -n ${WATCH_SIM_DEVICE_NAME:-} ]]; then
    echo "${WATCH_SIM_DEVICE_NAME}"
  else
    local suffix
    suffix="$(set -e && screen_suffix "${2-${SCREEN}}")"
    echo "${NAME_PREFIX}$1${suffix} (${CHECKOUT_TAG})"
  fi
}

# Set by --os in main().
WATCH_OS=26
DEVICE_NAME="$(set -e && device_name 26)"
DEVICE_TYPE_NAME="Apple Watch Series 11 (46mm)"
SCREENSHOT="${ROOT}/.build/screenshots/launch-watchos26.png"

select_os() {
  case "$1:${SCREEN}" in
    26:46mm) DEVICE_TYPE_NAME="Apple Watch Series 11 (46mm)" ;;
    27:46mm) DEVICE_TYPE_NAME="Apple Watch Series 12 (46mm)" ;;
    26:40mm | 27:40mm) DEVICE_TYPE_NAME="Apple Watch SE 3 (40mm)" ;;
    *)
      usage >&2
      exit 2
      ;;
  esac
  WATCH_OS="$1"
  DEVICE_NAME="$(set -e && device_name "$1")"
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
  disk="$(set -e && free_disk_mb)"
  ram="$(set -e && available_ram_mb)"
  echo "Free disk ${disk} MB (need ${MIN_FREE_MB}); available memory ${ram} MB (need ${MIN_RAM_MB})"
  ((disk >= MIN_FREE_MB)) ||
    die "not enough free disk to build; free some space, or run 'scripts/watch-sim.sh clean', which deletes the build products and also this checkout's simulators"
  if ((ram < MIN_RAM_MB)); then
    shut_down_own_simulators
    ram="$(set -e && available_ram_mb)"
    echo "With this checkout's simulators shut down: available memory ${ram} MB (need ${MIN_RAM_MB})"
  fi
  ((ram >= MIN_RAM_MB)) || die "not enough available memory to build; stop other builds and try again"
}

# The names this checkout gives its simulators, one a line, on both watchOS
# versions and both screens: one name if WATCH_SIM_DEVICE_NAME is set.
own_device_names() {
  local os screen
  for os in 26 27; do
    for screen in 46mm 40mm; do
      device_name "${os}" "${screen}"
    done
  done | awk '!seen[$0]++'
}

# Shuts down every booted simulator of this checkout, by id, and no other. One
# that will not shut down is reported; the caller measures what that leaves.
shut_down_own_simulators() {
  local listed name id names=()
  listed="$(set -e && own_device_names)"
  while IFS= read -r name; do names+=("${name}"); done <<<"${listed}"
  # One line per booted device: "<id><unit separator><name>".
  listed="$(xcrun simctl list -j devices | python3 -c "${LOAD_PY}"'
names = set(sys.argv[1:])
uuid = re.compile(r"[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}")
raw, what = sys.stdin.buffer.read(), "the output of \x27xcrun simctl list -j devices\x27"
listed = load(raw, what, {"devices": dict})
for runtime, devices in sorted(listed["devices"].items()):
    if not runtime.startswith("com.apple.CoreSimulator.SimRuntime.watchOS-"):
        continue
    fit(raw, what, devices, [{"name": str, "state": str}], "[\"devices\"][" + json.dumps(runtime) + "]")
    for d in devices:
        ids = [value for value in d.values() if isinstance(value, str) and uuid.fullmatch(value)]
        if d["name"] in names and d["state"] != "Shutdown" and len(ids) == 1:
            print(ids[0], d["name"], sep="\x1f")
' "${names[@]}")"
  while IFS=$'\x1f' read -r id name; do
    [[ -n ${id} ]] || continue
    if xcrun simctl shutdown "${id}"; then
      echo "Shut down simulator ${name} (${id})"
    else
      echo "watch-sim.sh: warning: could not shut down simulator ${name} (${id})" >&2
    fi
  done <<<"${listed}"
}

# The watchOS <os> runtime to use, as "<identifier> <version>": for watchOS 26
# the build pinned in versions.env and no other, so a newer 26.x on the machine
# never changes what is tested; for watchOS 27 the newest installed, the one
# that ships with the pinned Xcode 27.
runtime() {
  local found build=""
  [[ ${WATCH_OS} == "26" ]] && build="${WATCHOS_26_RUNTIME_BUILD}"
  found="$(xcrun simctl list -j runtimes | python3 -c "${LOAD_PY}"'
major, build = sys.argv[1], sys.argv[2]
raw, what = sys.stdin.buffer.read(), "the output of \x27xcrun simctl list -j runtimes\x27"
listed = load(raw, what, {"runtimes": [dict]})
shape = {"identifier": str, "version": "[0-9]+([.][0-9]+)*"}
watch = [(index, r) for index, r in enumerate(listed["runtimes"]) if r.get("platform") == "watchOS"]
for index, r in watch:
    fit(raw, what, r, shape, "[\"runtimes\"][" + str(index) + "]")
runtimes = [
    r for _, r in watch
    if r.get("isAvailable") and r["version"].split(".")[0] == major
    and (not build or r.get("buildversion") == build)
]
runtimes.sort(key=lambda r: [int(part) for part in r["version"].split(".")])
print(runtimes[-1]["identifier"] + " " + runtimes[-1]["version"] if runtimes else "")
' "${WATCH_OS}" "${build}")"
  if [[ -z ${found} ]]; then
    local hint
    hint="$(set -e && install_hint)"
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
  found="$(xcrun simctl list -j devicetypes | python3 -c "${LOAD_PY}"'
name = sys.argv[1]
shape = {"devicetypes": [{"identifier": str, "name": str}]}
listed = load(sys.stdin.buffer.read(), "the output of \x27xcrun simctl list -j devicetypes\x27", shape)
print(next((t["identifier"] for t in listed["devicetypes"] if t["name"] == name), ""))
' "${DEVICE_TYPE_NAME}")"
  [[ -n ${found} ]] || die "this Xcode has no device type \"${DEVICE_TYPE_NAME}\" for watchOS ${WATCH_OS}. Select Xcode 27 (xcode-select -s, or DEVELOPER_DIR)."
  echo "${found}"
}

# Makes sure the ChronoTarot simulator exists on that runtime, creating it if
# needed, and sets DEVICE_ID to its unique id and DESTINATION to its xcodebuild
# destination. A simulator of the same name on another runtime is left alone
# and never used. One on this runtime whose id cannot be told apart stops the
# script: creating another would add a same-named simulator on every run (#102).
DEVICE_ID=""
DESTINATION=""
ensure_device() {
  local found identifier type listed
  found="$(set -e && runtime)"
  identifier="${found%% *}"
  # The id is the one field of a simctl device whose whole value is a UUID.
  # Prints "id <uuid>", "none" when there is no such simulator, or "fields <n>"
  # when there is but n fields other than one hold a UUID.
  listed="$(xcrun simctl list -j devices available | python3 -c "${LOAD_PY}"'
import re
name, runtime = sys.argv[1], sys.argv[2]
uuid = re.compile(r"[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}")
raw, what = sys.stdin.buffer.read(), "the output of \x27xcrun simctl list -j devices available\x27"
listed = load(raw, what, {"devices": dict})
here = listed["devices"].get(runtime, [])
fit(raw, what, here, [{"name": str}], "[\"devices\"][" + json.dumps(runtime) + "]")
devices = [d for d in here if d["name"] == name]
ids = [value for d in devices[:1] for value in d.values() if isinstance(value, str) and uuid.fullmatch(value)]
print("none" if not devices else f"id {ids[0]}" if len(ids) == 1 else f"fields {len(ids)}")
' "${DEVICE_NAME}" "${identifier}")"
  case "${listed}" in
    "id "*) DEVICE_ID="${listed#id }" ;;
    none) DEVICE_ID="" ;;
    *)
      die "simctl lists a simulator ${DEVICE_NAME} on ${identifier}, but with ${listed#fields } UUID-valued fields, not one, so its id is unclear; creating another would leave two of that name. Look at 'xcrun simctl list -j devices available', and delete the simulator ('xcrun simctl delete <id>') if it is stale"
      ;;
  esac
  if [[ -z ${DEVICE_ID} ]]; then
    type="$(set -e && device_type)"
    DEVICE_ID="$(xcrun simctl create "${DEVICE_NAME}" "${type}" "${identifier}")"
    [[ -n ${DEVICE_ID} ]] || die "simctl created ${DEVICE_NAME} but printed no device id"
    echo "Created simulator ${DEVICE_NAME} (${DEVICE_TYPE_NAME}) on ${identifier}: ${DEVICE_ID}" >&2
  fi
  DESTINATION="platform=watchOS Simulator,id=${DEVICE_ID}"
}

# Shuts the 40 mm simulator down as the script exits. A shutdown that fails
# is reported and never changes the run's verdict: an EXIT trap that does not
# call exit leaves the script's exit status as it was.
shut_down_small_screen() {
  if xcrun simctl shutdown "${DEVICE_ID}" 2>/dev/null; then
    echo "Shut down simulator ${DEVICE_NAME}"
  else
    echo "watch-sim.sh: warning: could not shut down simulator ${DEVICE_NAME} (${DEVICE_ID}); scripts/watch-sim.sh clean deletes it" >&2
  fi
}

# Boots the simulator if it is not booted, and returns once it has finished
# booting, first-boot data migration included. simctl bootstatus waits for
# the simulator's own boot-finished signal, not for a set time, so this waits
# on a state, never on a sleep. It gives up after BOOT_TIMEOUT_S seconds.
boot_device() {
  local started="${SECONDS}" status=0
  # The 40 mm simulator is booted for one run, so from its boot on it is shut
  # down as the script exits, whatever ends it: a boot that fails or times
  # out, a launch, a test that passes or fails (headless, shut down after).
  [[ ${SCREEN} != "40mm" ]] || trap shut_down_small_screen EXIT
  python3 -c '
import subprocess, sys
try:
    sys.exit(subprocess.run(sys.argv[2:], stdout=subprocess.DEVNULL, timeout=int(sys.argv[1]), check=False).returncode)
except subprocess.TimeoutExpired:
    sys.exit(124)
' "${BOOT_TIMEOUT_S}" xcrun simctl bootstatus "${DEVICE_ID}" -b || status=$?
  if ((status == 124)); then
    die "simulator ${DEVICE_NAME} (${DEVICE_ID}) did not finish booting within ${BOOT_TIMEOUT_S} s (WATCH_SIM_BOOT_TIMEOUT_S)"
  fi
  ((status == 0)) || die "simulator ${DEVICE_NAME} (${DEVICE_ID}) did not finish booting"
  echo "Simulator booted: ${DEVICE_NAME} (${DESTINATION}), in $((SECONDS - started)) s"
}

step_device() {
  ensure_device
  echo "Simulator ready: ${DEVICE_NAME} (${DESTINATION})"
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
  id="$(set -e && bundle_id)"
  boot_device
  xcrun simctl install "${DEVICE_ID}" "${PRODUCT}"
  xcrun simctl launch "${DEVICE_ID}" "${id}"
  mkdir -p "$(dirname "${SCREENSHOT}")"
  xcrun simctl io "${DEVICE_ID}" screenshot "${SCREENSHOT}"
  echo "Launched ${id}; screenshot at ${SCREENSHOT#"${ROOT}/"}"
}

step_test() {
  local results scope
  ensure_device
  require_resources
  boot_device
  results="$(set -e && result_bundle "${DERIVED_DATA}" test)"
  scope="$(set -e && double_tap_scope)"
  echo "Testing on ${DESTINATION}"
  xcodebuild test \
    -project "${PROJECT}" \
    -scheme "${SCHEME}" \
    -destination "${DESTINATION}" \
    -derivedDataPath "${DERIVED_DATA}" \
    -resultBundlePath "${results}" \
    ${scope:+"${scope}"}
  check_test_targets "${results}" all
  check_double_tap_ran "${results}"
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
  xctestrun="$(set -e && test_run_file "${PRODUCTS}")"
  check_test_targets "${xctestrun}" all
  echo "Built the test products: ${xctestrun#"${ROOT}/"}"
}

# Checks the test targets <which> asks for: "all" (the UI tests and every
# ChronoTarotKit test target), "ui" (the UI tests), "package" (every
# ChronoTarotKit test target) or "store" (the StoreKit tests).
#
# Given an .xctestrun file, before a run, it fails unless the file names each
# of them. It reads both of the file's formats: 1 keeps one entry per target at
# the top level, 2 lists them under TestConfigurations.
#
# Given the .xcresult bundle of a run that passed, it fails unless each of them
# ran at least one test. A target is listed whether or not it has tests, so a
# target whose tests were all removed or disabled passes the first check with
# none run (#102). xcresulttool's test tree counts XCTest and Swift Testing
# tests alike; a skipped test did not run, and a target missing from the tree
# ran none.
check_test_targets() {
  local report what tree=""
  if [[ $1 == *.xcresult ]]; then
    tree="$(xcrun xcresulttool get test-results tests --path "$1")"
  fi
  report="$(python3 -c "${LOAD_PY}"'
from pathlib import Path
source, which, ui, store = sys.argv[1], sys.argv[3], sys.argv[4], sys.argv[5]
package = sorted(p.name for p in Path(sys.argv[2]).iterdir() if p.is_dir())
wanted = {"all": [ui, *package], "ui": [ui], "package": package, "store": [store]}[which]
if source.endswith(".xcresult"):
    def ran(node):
        here = node.get("nodeType") == "Test Case" and node.get("result") != "Skipped"
        return int(here) + sum(ran(child) for child in node.get("children", []))
    counts = {}
    what = f"the output of \x27xcrun xcresulttool get test-results tests --path {source}\x27"
    for plan in load(sys.stdin.buffer.read(), what, TEST_TREE)["testNodes"]:
        for bundle in plan.get("children", []):
            counts[bundle.get("name")] = counts.get(bundle.get("name"), 0) + ran(bundle)
    idle = [name for name in wanted if counts.get(name, 0) == 0]
    total = sum(counts.get(name, 0) for name in wanted)
    targets = f"{len(wanted)} test target" + ("s" if len(wanted) != 1 else "")
    tests = f"{total} test" + ("s" if total != 1 else "")
    print("idle " + ", ".join(idle) if idle else f"ran {targets}, {tests}")
    sys.exit(0)
with open(source, "rb") as handle:
    shape = {"?TestConfigurations": [{"?TestTargets": [dict]}]}
    run = load(handle.read(), f"the .xctestrun file {source}", shape, plist=True)
if "TestConfigurations" in run:
    named = {t.get("BlueprintName") for c in run["TestConfigurations"] for t in c.get("TestTargets", [])}
else:
    named = {v.get("BlueprintName") for k, v in run.items() if k != "__xctestrun_metadata__" and isinstance(v, dict)}
missing = [name for name in wanted if name not in named]
print("missing " + ", ".join(missing) if missing else f"ok {len(wanted)}")
' "$1" "${PACKAGE_TESTS}" "$2" "${UI_TESTS}" "${STORE_TESTS}" <<<"${tree}")"
  case "$2" in
    all) what="the UI tests and every ChronoTarotKit test target" ;;
    ui) what="the UI tests" ;;
    store) what="the StoreKit tests" ;;
    *) what="every ChronoTarotKit test target" ;;
  esac
  case "${report}" in
    ok*) echo "The test products run ${report#ok } test targets: ${what}" ;;
    ran*) echo "Every test target ran at least one test: ${report#ran }" ;;
    idle*)
      die "${report#idle } ran no tests (${1#"${ROOT}/"}); each must run at least one, so ${what} are tested, not only listed"
      ;;
    *) die "the test products leave out ${report#missing }; they must run ${what} (App/project.yml, Packages/ChronoTarotKit)" ;;
  esac
}

# The test runs' scope for this watchOS: the watchOS 27 runs leave out the
# Double Tap UI tests (see DOUBLE_TAP_TESTS). Prints one argument or none.
double_tap_scope() {
  if [[ ${WATCH_OS} == "27" ]]; then
    echo "-skip-testing:${UI_TESTS}/${DOUBLE_TAP_TESTS}"
  fi
}

# On watchOS 26, on either screen, fails unless the result bundle $1 shows
# the Double Tap UI tests ran: no watchOS 27 run runs them, so a run without
# them would leave Double Tap untested without a word.
check_double_tap_ran() {
  [[ ${WATCH_OS} == "26" ]] || return 0
  local count tree
  tree="$(xcrun xcresulttool get test-results tests --path "$1")"
  count="$(python3 -c "${LOAD_PY}"'
source, suite = sys.argv[1], sys.argv[2]
def ran(node, inside):
    here = inside and node.get("nodeType") == "Test Case" and node.get("result") != "Skipped"
    inside = inside or (node.get("nodeType") == "Test Suite" and node.get("name") == suite)
    return int(here) + sum(ran(child, inside) for child in node.get("children", []))
what = f"the output of \x27xcrun xcresulttool get test-results tests --path {source}\x27"
print(sum(ran(plan, False) for plan in load(sys.stdin.buffer.read(), what, TEST_TREE)["testNodes"]))
' "$1" "${DOUBLE_TAP_TESTS}" <<<"${tree}")"
  ((count > 0)) || die "${DOUBLE_TAP_TESTS} ran no tests on watchOS 26 (${1#"${ROOT}/"}); only this leg runs the Double Tap UI tests, so it must run them (#30)"
  echo "The Double Tap UI tests ran on watchOS 26: ${count} test$( ((count == 1)) || echo s)"
}

# A fresh path for a test run's result bundle, under <derived data>/Logs/Test
# where CI uploads it from. xcodebuild refuses a -resultBundlePath that
# exists, so a bundle an earlier run left there is removed first.
result_bundle() {
  local screen=""
  [[ ${SCREEN} == "46mm" ]] || screen="-${SCREEN}"
  local bundle="$1/Logs/Test/watchos${WATCH_OS}${screen}-$2.xcresult"
  rm -rf "${bundle}"
  mkdir -p "$(dirname "${bundle}")"
  echo "${bundle}"
}

# The one .xctestrun file in a build-products directory.
test_run_file() {
  local found
  shopt -s nullglob
  found=("$1"/*.xctestrun)
  shopt -u nullglob
  ((${#found[@]} > 0)) || die "no .xctestrun file in ${1#"${ROOT}/"}; run the build-for-testing step first"
  ((${#found[@]} == 1)) || die "${#found[@]} .xctestrun files in ${1#"${ROOT}/"}, expected one: ${found[*]}"
  echo "${found[0]}"
}

# Runs the UI test from the products build-for-testing made. Only the UI test:
# on watchOS 26 those products come from Xcode 27.2 and run under Xcode 26.6,
# which cannot load the package's Swift Testing bundles (ADR-0017); the package
# tests run through package-tests.
step_test_without_building() {
  local xctestrun results scope
  xctestrun="$(set -e && test_run_file "${PRODUCTS}")"
  check_test_targets "${xctestrun}" ui
  ensure_device
  require_resources
  boot_device
  results="$(set -e && result_bundle "${DERIVED_DATA}" test-without-building)"
  scope="$(set -e && double_tap_scope)"
  echo "Testing ${UI_TESTS} in ${xctestrun#"${ROOT}/"} on ${DESTINATION}"
  xcodebuild test-without-building \
    -xctestrun "${xctestrun}" \
    -only-testing:"${UI_TESTS}" \
    -destination "${DESTINATION}" \
    -derivedDataPath "${DERIVED_DATA}" \
    -resultBundlePath "${results}" \
    ${scope:+"${scope}"}
  check_test_targets "${results}" ui
  check_double_tap_ran "${results}"
}

# Fails unless the selected Xcode's major version is the --os version, for the
# tests $1 names: the Swift Testing tests for watchOS 26 build with Xcode 26 and
# its watchOS 26 SDK (ADR-0017), and those for watchOS 27 with Xcode 27.
require_matching_xcode() {
  local version
  version="$(xcodebuild -version | awk 'NR == 1 { print $2 }')"
  [[ ${version%%.*} == "${WATCH_OS}" ]] ||
    die "the watchOS ${WATCH_OS} $1 build with Xcode ${WATCH_OS} (ADR-0017), but the selected Xcode is Xcode ${version}. Select Xcode ${WATCH_OS} with DEVELOPER_DIR or xcode-select -s."
  echo "Building the $1 with Xcode ${version}"
}

# Builds ChronoTarotKit's test targets with the selected Xcode from the
# package's own scheme, checks the .xctestrun file names every one, then boots
# the simulator and runs them on it.
step_package_tests() {
  require_matching_xcode "package tests"
  ensure_device
  require_resources
  (
    cd "${PACKAGE_DIR}"
    xcodebuild build-for-testing \
      -scheme "${PACKAGE_SCHEME}" \
      -destination "generic/platform=watchOS Simulator" \
      -derivedDataPath "${PACKAGE_DERIVED_DATA}" \
      -quiet
  )
  local xctestrun results
  xctestrun="$(set -e && test_run_file "${PACKAGE_PRODUCTS}")"
  check_test_targets "${xctestrun}" package
  boot_device
  results="$(set -e && result_bundle "${PACKAGE_DERIVED_DATA}" package-tests)"
  echo "Testing ${xctestrun#"${ROOT}/"} on ${DESTINATION}"
  xcodebuild test-without-building \
    -xctestrun "${xctestrun}" \
    -destination "${DESTINATION}" \
    -derivedDataPath "${PACKAGE_DERIVED_DATA}" \
    -resultBundlePath "${results}"
  check_test_targets "${results}" package
}

# Builds the StoreKit tests and the empty watch app that hosts them with the
# selected Xcode, and runs them on the simulator, whose StoreKit service answers
# them from App/Products.storekit in place of the App Store (docs/adr/0036).
step_store_tests() {
  local results
  require_matching_xcode "StoreKit tests"
  ensure_device
  require_resources
  boot_device
  results="$(set -e && result_bundle "${PACKAGE_DERIVED_DATA}" store-tests)"
  echo "Testing ${STORE_TESTS} on ${DESTINATION}"
  xcodebuild test \
    -project "${PROJECT}" \
    -scheme "${STORE_TESTS}" \
    -destination "${DESTINATION}" \
    -derivedDataPath "${PACKAGE_DERIVED_DATA}" \
    -resultBundlePath "${results}"
  check_test_targets "${results}" store
}

# Deletes this checkout's simulators: those named as device_name names them for
# watchOS 26 and 27, on any watchOS runtime, available or not. A simulator on
# any other platform's runtime is never touched, whatever its name (#114). A
# booted one is shut down first, as simctl will not delete a booted device.
# Every simulator of another name, another checkout's among them, is left
# alone (#110). Like ensure_device, it takes a device's one UUID-valued field
# as its id, and stops before deleting anything if a matching device has not
# exactly one.
#
# Simulators named as before #114, "ChronoTarot Watch <os>" or "ChronoTarot
# Watch <os> (<dir>)" with no hash, belong to no checkout's clean now. A
# checkout still running an older copy of this script may be using one, so
# they are listed with the command that deletes each, and never deleted.
delete_simulators() {
  local listed kind id state name deleted_any=0 names=()
  listed="$(set -e && own_device_names)"
  while IFS= read -r name; do names+=("${name}"); done <<<"${listed}"
  # One line per watchOS device of this checkout's ("own") or named as before
  # #114 ("legacy"): "<kind> <id> <state> <name>", or "<kind> unclear <n>
  # <name>" when n fields other than one hold a UUID. The fields are separated
  # by the unit separator (0x1F), not a tab: read folds runs of whitespace in
  # IFS into one, so an empty state would have shifted the name into it (#140).
  listed="$(xcrun simctl list -j devices | python3 -c "${LOAD_PY}"'
legacy, hashed, names = sys.argv[1], sys.argv[2], set(sys.argv[3:])
uuid = re.compile(r"[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}")
raw, what = sys.stdin.buffer.read(), "the output of \x27xcrun simctl list -j devices\x27"
listed = load(raw, what, {"devices": dict})
prefix = "com.apple.CoreSimulator.SimRuntime.watchOS-"
watch = sorted((r, d) for r, d in listed["devices"].items() if r.startswith(prefix))
for runtime, devices in watch:
    fit(raw, what, devices, [{"name": str, "state": str}], "[\"devices\"][" + json.dumps(runtime) + "]")
for runtime, devices in watch:
    for d in devices:
        name = d["name"]
        if name in names:
            kind = "own"
        elif re.fullmatch(legacy, name) and not re.fullmatch(hashed, name):
            kind = "legacy"
        else:
            continue
        ids = [value for value in d.values() if isinstance(value, str) and uuid.fullmatch(value)]
        first = ids[0] if len(ids) == 1 else "unclear"
        second = d["state"] if len(ids) == 1 else str(len(ids))
        print(kind, first, second, name, sep="\x1f")
' "${LEGACY_NAME}" "${HASHED_NAME}" "${names[@]}")"
  while IFS=$'\x1f' read -r kind id state name; do
    [[ ${kind} != "own" || ${id} != "unclear" ]] ||
      die "simctl lists a simulator ${name} with ${state} UUID-valued fields, not one, so its id is unclear; nothing was deleted. Look at 'xcrun simctl list -j devices', and delete it with 'xcrun simctl delete <id>'"
  done <<<"${listed}"
  while IFS=$'\x1f' read -r kind id state name; do
    [[ ${kind} == "own" ]] || continue
    deleted_any=1
    [[ ${state} == "Shutdown" ]] || xcrun simctl shutdown "${id}"
    xcrun simctl delete "${id}"
    echo "Deleted simulator ${name} (${id})"
  done <<<"${listed}"
  if ((deleted_any == 0)); then
    local joined="${names[0]}" index
    for ((index = 1; index < ${#names[@]}; index++)); do
      if ((index == ${#names[@]} - 1)); then
        joined+=" or ${names[index]}"
      else
        joined+=", ${names[index]}"
      fi
    done
    echo "No simulator named ${joined} to delete"
  fi
  while IFS=$'\x1f' read -r kind id state name; do
    [[ ${kind} == "legacy" ]] || continue
    if [[ ${id} == "unclear" ]]; then
      echo "Not deleted: ${name}, named as before #114, with ${state} UUID-valued fields; find its id with 'xcrun simctl list -j devices' and, if no checkout still uses it, delete it with 'xcrun simctl delete <id>'"
    else
      echo "Not deleted: ${name} (${id}), named as before #114; if no checkout still uses it, delete it with 'xcrun simctl delete ${id}'"
    fi
  done <<<"${listed}"
}

step_clean() {
  rm -rf "${DERIVED_DATA}" "${PACKAGE_DERIVED_DATA}" "${ROOT}/.build/screenshots"
  echo "Removed ${DERIVED_DATA#"${ROOT}/"} and ${PACKAGE_DERIVED_DATA#"${ROOT}/"}"
  delete_simulators
  # The 40 mm simulator a step before this one booted is gone, so nothing is
  # left to shut down as the script exits. A later step that boots one sets the
  # trap again (#185).
  trap - EXIT
}

main() {
  # Before select_os and any simctl call, so a mistyped screen never quietly
  # tests on the 46 mm one.
  [[ ${SCREEN} == "46mm" || ${SCREEN} == "40mm" ]] ||
    die "WATCH_SIM_SCREEN is '${SCREEN}'; it takes 46mm (the default) or 40mm"
  # WATCH_SIM_DEVICE_NAME names one simulator, whatever its screen, so with
  # it a 40 mm run could test on a 46 mm watch without a word.
  [[ ${SCREEN} == "46mm" || -z ${WATCH_SIM_DEVICE_NAME:-} ]] ||
    die "WATCH_SIM_DEVICE_NAME and WATCH_SIM_SCREEN=40mm cannot be combined: the name picks one simulator whatever its screen. Unset WATCH_SIM_DEVICE_NAME for the 40 mm run"
  if [[ ${1:-} == "--os" ]]; then
    select_os "${2:-}"
    shift 2
  else
    select_os 26
  fi
  [[ $# -gt 0 ]] || {
    usage >&2
    exit 2
  }
  local requested
  for requested in "$@"; do
    [[ ${SCREEN} == "46mm" || ! ${requested} =~ ^(test|package-tests|store-tests)$ ]] ||
      die "WATCH_SIM_SCREEN=40mm runs the UI tests, through test-without-building; ${requested} runs on the 46 mm screen"
    [[ ${WATCH_OS} != "27" || ${requested} != "store-tests" ]] ||
      die "store-tests runs on watchOS 26 only: Apple's test store does not work on the watchOS 27 simulators, so no automated test covers real StoreKit there (docs/adr/0036, #253)"
  done
  [[ ${BOOT_TIMEOUT_S} =~ ^[1-9][0-9]*$ ]] ||
    die "WATCH_SIM_BOOT_TIMEOUT_S is '${BOOT_TIMEOUT_S}'; it takes a whole number of seconds (default 600)"
  # Before any simctl call: clean deletes simulators of this name, so a name
  # anyone might give a simulator by hand must never be this checkout's (#114),
  # nor a name this script gave before #114, which a checkout running an older
  # copy of it may still use (#140). Nor may a name hold a control character:
  # clean lists each simulator as one line of fields split by 0x1F, so a name
  # holding a newline and 0x1F could add a line naming another simulator's id
  # as this checkout's (#156).
  if [[ -n ${WATCH_SIM_DEVICE_NAME:-} ]]; then
    [[ ${WATCH_SIM_DEVICE_NAME} != *[[:cntrl:]]* ]] ||
      die "WATCH_SIM_DEVICE_NAME holds a control character (a newline, a tab or another); a simulator name must not, so clean can list each simulator on one line"
  else
    [[ ${CHECKOUT_TAG} != *[[:cntrl:]]* ]] ||
      die "this checkout's directory name holds a control character (a newline, a tab or another), and its simulators are named for it; move the checkout to a directory whose name has none, or set WATCH_SIM_DEVICE_NAME"
  fi
  [[ -z ${WATCH_SIM_DEVICE_NAME:-} || ${WATCH_SIM_DEVICE_NAME} == "${NAME_PREFIX}"* ]] ||
    die "WATCH_SIM_DEVICE_NAME is '${WATCH_SIM_DEVICE_NAME}'; it must start with '${NAME_PREFIX}', so clean never deletes a simulator this script did not name"
  [[ -z ${WATCH_SIM_DEVICE_NAME:-} || ! ${WATCH_SIM_DEVICE_NAME} =~ ${LEGACY_NAME} || ${WATCH_SIM_DEVICE_NAME} =~ ${HASHED_NAME} ]] ||
    die "WATCH_SIM_DEVICE_NAME is '${WATCH_SIM_DEVICE_NAME}', a name this script gave simulators before #114, which a checkout running an older copy of it may still use; give one that is not \"ChronoTarot Watch <os>\" or \"ChronoTarot Watch <os> (<dir>)\", so clean never deletes that simulator"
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
      package-tests) step_package_tests ;;
      store-tests) step_store_tests ;;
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
