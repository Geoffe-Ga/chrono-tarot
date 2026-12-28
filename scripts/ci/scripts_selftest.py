#!/usr/bin/env python3
"""Prove that the test scripts fail loudly and that CI runs them the way the spec asks.

The simulator scripts (scripts/test-watch.sh and scripts/watch-sim.sh) run here
against fake ``xcrun``,
``xcodebuild``, ``uname`` and ``vm_stat`` commands placed first on the PATH, so
the self-test runs on Linux too and never touches a real simulator. The fakes
answer from a JSON state file that each case writes, and ``xcodebuild`` logs
every call it receives.

Each case asserts an exit status and the text the script must print. A missing
runtime or device type must fail with an install hint; nothing may report a
skip. The last cases read .github/workflows/ci.yml and check the jobs, the
matrix, the pinned Xcode, and that nothing retries, sleeps or continues on error.

Usage: scripts/ci/scripts_selftest.py
"""

from __future__ import annotations

import hashlib
import json
import os
import plistlib
import re
import signal
import stat
import subprocess
import sys
import tempfile
from dataclasses import dataclass, field
from pathlib import Path
from typing import TYPE_CHECKING, Any

# Python puts this script's directory first on sys.path, so the sibling module imports.
import coverage_gate

if TYPE_CHECKING:
    from collections.abc import Callable

ROOT = Path(__file__).resolve().parents[2]
WORKFLOW = ROOT / ".github" / "workflows" / "ci.yml"
CHECK_ALL = ROOT / "scripts" / "check-all.sh"
STRICT_BUILD = ROOT / "scripts" / "strict-build.sh"
# Every case finishes in about a second; one that runs this long did not stop.
CASE_TIMEOUT_SECONDS = 60

WATCH_26 = {
    "identifier": "com.apple.CoreSimulator.SimRuntime.watchOS-26-2",
    "version": "26.2",
    "buildversion": "23S303",
    "platform": "watchOS",
    "isAvailable": True,
}
# Newer watchOS 26 runtimes the macos-26 image also ships. The leg must not
# drift onto them: watchOS 26 is pinned to 26.2 (23S303) in versions.env.
WATCH_26_4 = {
    "identifier": "com.apple.CoreSimulator.SimRuntime.watchOS-26-4",
    "version": "26.4",
    "buildversion": "23T240b",
    "platform": "watchOS",
    "isAvailable": True,
}
WATCH_26_5 = {
    "identifier": "com.apple.CoreSimulator.SimRuntime.watchOS-26-5",
    "version": "26.5",
    "buildversion": "23T570",
    "platform": "watchOS",
    "isAvailable": True,
}
WATCH_27_0 = {
    "identifier": "com.apple.CoreSimulator.SimRuntime.watchOS-27-0",
    "version": "27.0",
    "buildversion": "24R100",
    "platform": "watchOS",
    "isAvailable": True,
}
WATCH_27_2 = {
    "identifier": "com.apple.CoreSimulator.SimRuntime.watchOS-27-2",
    "version": "27.2",
    "buildversion": "24R300",
    "platform": "watchOS",
    "isAvailable": True,
}
SERIES_11 = {
    "name": "Apple Watch Series 11 (46mm)",
    "identifier": "com.apple.CoreSimulator.SimDeviceType.Apple-Watch-Series-11-46mm",
}
SERIES_12 = {
    "name": "Apple Watch Series 12 (46mm)",
    "identifier": "com.apple.CoreSimulator.SimDeviceType.Apple-Watch-Series-12-46mm",
}
# The smallest screen watchOS 26 runs on, which WATCH_SIM_SCREEN=40mm picks
# (owner ruling on #36).
SE_3_40 = {
    "name": "Apple Watch SE 3 (40mm)",
    "identifier": "com.apple.CoreSimulator.SimDeviceType.Apple-Watch-SE-3-40mm",
}
# The file build-for-testing leaves in the build products, named as Xcode 27.2 names it.
XCTESTRUN = "ChronoTarot Watch App_watchsimulator27.2-arm64.xctestrun"
# The test targets the watch scheme must run: the UI tests and every package
# test target (#73). scripts/xcodeproj/check.py holds the scheme to this list.
PACKAGE_TEST_TARGETS = sorted(path.name for path in (ROOT / "Packages" / "ChronoTarotKit" / "Tests").iterdir())
SCHEME_TARGETS = ["ChronoTarotUITests", *PACKAGE_TEST_TARGETS]
# The one test target of the StoreKit tests' own scheme (docs/adr/0036).
STORE_TARGETS = ["StoreKitTests"]
# The watchOS 26 package tests build with Xcode 26 on macos-26 (ADR-0017).
XCODE_26 = {"xcode_version": "Xcode 26.6"}
PACKAGE_SCHEME_DESTINATION = "generic/platform=watchOS Simulator"
# Simulators a case starts with, by id, as simctl lists them.
PINNED_26_ID = "26026026-0000-4000-8000-000000000262"
# The main checkout's 40 mm simulators (owner ruling on #36).
SMALL_26_ID = "40404026-0000-4000-8000-000000000262"
SMALL_27_ID = "40404027-0000-4000-8000-000000000272"
STALE_26_ID = "26026026-0000-4000-8000-000000000265"
# Simulators that other checkouts' runs made: the main checkout's on watchOS 27,
# and two linked worktrees' (#110).
DEFAULT_27_ID = "27027027-0000-4000-8000-000000000272"
LANE_A_26_ID = "a26a26a2-0000-4000-8000-00000000026a"
LANE_B_26_ID = "b26b26b2-0000-4000-8000-00000000026b"
LANE_B_27_ID = "b27b27b2-0000-4000-8000-00000000027b"
# Simulators named as watch-sim.sh named them before #114, with no hash of the
# checkout's path: the main checkout's two, and a worktree lane-c's.
LEGACY_26_ID = "1e9a2600-0000-4000-8000-000000000026"
LEGACY_27_ID = "1e9a2700-0000-4000-8000-000000000027"
LEGACY_LANE_C_26_ID = "1e9ac260-0000-4000-8000-00000000026c"
# Another checkout's simulator, at another path, and iPhone simulators.
ELSEWHERE_26_ID = "e15e2600-0000-4000-8000-000000000026"
IOS_ID = "10510510-0000-4000-8000-000000000105"
IOS_LEGACY_ID = "10510510-0000-4000-8000-000000000106"
IOS_26 = {
    "identifier": "com.apple.CoreSimulator.SimRuntime.iOS-26-2",
    "version": "26.2",
    "buildversion": "23C54",
    "platform": "iOS",
    "isAvailable": True,
}
# The directory checkout() makes the main checkout in.
MAIN = "chrono-tarot"
# A stand-in for a checkout's simulator name in a case: run() replaces it with
# the real name, which depends on the case's temporary directory, before the
# script runs, and puts it back in what the script printed and left behind.
PLACEHOLDER = re.compile(r"<(\S+) watchOS (\d+)(?: (40mm))? simulator>")


def created_id(number: int) -> str:
    """The id the fake simctl gives the ``number``th simulator it creates."""
    return f"00000000-0000-4000-8000-{number:012d}"


def sim(checkout: str, os_version: int, screen: str = "") -> str:
    """The simulator name watch-sim.sh gives the checkout in this directory of a case's scratch directory.

    ``screen`` is "40mm" for the simulator WATCH_SIM_SCREEN=40mm makes, and
    empty for the default 46 mm one. A placeholder: run() works out the real
    name with simulator_name().
    """
    return f"<{checkout} watchOS {os_version}{' ' + screen if screen else ''} simulator>"


def simulator_name(top: Path, os_version: int, screen: str = "") -> str:
    """The name of a checkout's simulator, from its canonical path, worked out apart from watch-sim.sh (#114).

    The directory's name and the first 8 hex digits of the SHA-256 of the
    canonical path's bytes, the one the filesystem stores, so two checkouts in
    directories of one name still differ (#140). A 40 mm simulator's name
    says so after the OS (owner ruling on #36).
    """
    path = top.resolve()
    digest = hashlib.sha256(os.fsencode(path)).hexdigest()[:8]
    return f"ChronoTarot Watch {os_version}{' ' + screen if screen else ''} ({path.name} {digest})"


def real_names(scratch: Path, own: str, given: str) -> dict[str, str]:
    """Each placeholder in ``given``, and the case's own checkout's four, with the real name it stands for."""
    found = {match[0]: (match[1], int(match[2]), match[3] or "") for match in PLACEHOLDER.finditer(given)}
    found |= {sim(own, version, screen): (own, version, screen) for version in (26, 27) for screen in ("", "40mm")}
    return {
        placeholder: simulator_name(scratch / where, version, screen)
        for placeholder, (where, version, screen) in found.items()
    }


def replaced(text: str, names: dict[str, str]) -> str:
    """The text with each key of ``names`` replaced by its value."""
    for old, new in names.items():
        text = text.replace(old, new)
    return text


def simulator(name: str, device_id: str, state: str = "Shutdown") -> dict[str, str]:
    """A simulator as simctl lists it, shut down unless ``state`` says otherwise."""
    return {"name": name, "state": state, "id": device_id, "dataPath": f"/Devices/{device_id}/data"}


def xctestrun(targets: list[str], *, configurations: bool = False) -> bytes:
    """An .xctestrun file naming these test targets: format 1, as Xcode 26 writes it, or format 2's configurations."""
    if configurations:
        configuration = {"Name": "Test Scheme Action", "TestTargets": [{"BlueprintName": name} for name in targets]}
        run: dict[str, Any] = {"__xctestrun_metadata__": {"FormatVersion": 2}, "TestConfigurations": [configuration]}
    else:
        run = {"__xctestrun_metadata__": {"FormatVersion": 1}, **{name: {"BlueprintName": name} for name in targets}}
    return plistlib.dumps(run)


# The fake xcrun: answers `simctl` from the state file, records created devices,
# and logs each call in "calls" (shared with the fake xcodebuild), so a case can
# check what ran in which order. Each device has a unique "id", as simctl's
# devices do. `create` prints the new device's id. `bootstatus <device> -b`
# boots a device given by id, or by name as simctl allows (the first of that
# name, whatever its runtime); it fails with the case's "bootstatus_status", or
# never returns when the case sets "bootstatus_hangs". `xcresulttool get
# test-results tests --path <bundle>` prints the test tree the fake xcodebuild
# wrote into that result bundle, or, from its second call on, the case's
# "result_tree_later_raw" when the case gives one. `list -j devices` lists every device, as
# `list -j devices available` does here. `shutdown <id>` shuts a booted device
# down and, as simctl does, fails on one already shut down, or fails with the
# case's "shutdown_status"; `install`, `launch` and `io` succeed; `delete <id>`
# removes a shut-down device and, as simctl does, fails on a booted one. Both
# record the id, in "shutdown" and "deleted". A simctl command whose
# arguments, joined by spaces, are a key of the case's "raw_output" prints that
# value instead, as a simctl that printed something this script cannot read.
# `llvm-cov export -instr-profile <profile> <binary> -object <binary>...`
# records the binaries it was given, in "llvm_cov", fails as llvm-cov does when
# the profile or a binary does not exist, and prints the case's "export", or
# else its "codecov", narrowed, when the case gives "covers", to the modules
# the given binaries cover.
FAKE_XCRUN = r"""#!/usr/bin/env python3
import json, os, sys, threading
path = os.environ["FAKE_STATE"]
with open(path, encoding="utf-8") as handle:
    state = json.load(handle)
args = sys.argv[1:]
if args[:5] == ["xcresulttool", "get", "test-results", "tests", "--path"] and len(args) == 6:
    tree = os.path.join(args[5], "tests.json")
    if not os.path.isfile(tree):
        sys.exit(f"Error: {args[5]} is not a result bundle")
    reads = state.get("tree_reads", 0)
    state["tree_reads"] = reads + 1
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(state, handle)
    if reads > 0 and "result_tree_later_raw" in state:
        print(state["result_tree_later_raw"])
        sys.exit(0)
    with open(tree, encoding="utf-8") as handle:
        print(handle.read())
    sys.exit(0)
if args[:2] == ["llvm-cov", "export"]:
    rest, profile, binaries = args[2:], None, []
    while rest:
        word, rest = rest[0], rest[1:]
        if word == "-instr-profile":
            profile, rest = rest[0], rest[1:]
        elif word == "-object":
            binaries.append(rest[0])
            rest = rest[1:]
        elif not word.startswith("-"):
            binaries.append(word)
    state["llvm_cov"].append([os.path.basename(binary) for binary in binaries])
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(state, handle)
    if profile is None or not os.path.isfile(profile):
        sys.exit(f"error: {profile}: No such file or directory")
    if not binaries or not all(os.path.isfile(binary) for binary in binaries):
        sys.exit(f"error: missing a binary among {binaries}")
    report = state.get("export", state["codecov"])
    if "covers" in state:
        modules = {module for binary in binaries for module in state["covers"].get(os.path.basename(binary), [])}
        files = [f for f in report["data"][0]["files"] if os.path.basename(os.path.dirname(f["filename"])) in modules]
        report = {**report, "data": [{"files": files}]}
    print(json.dumps(report))
    sys.exit(0)
if args[:1] != ["simctl"]:
    sys.exit(f"fake xcrun: unexpected {args}")
args = args[1:]
state["calls"].append(["simctl", *args])
def save():
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(state, handle)
def device(ref):
    every = [d for devices in state["devices"].values() for d in devices]
    return next((d for d in every if d["id"] == ref), None) or next((d for d in every if d["name"] == ref), None)
save()
if " ".join(args) in state.get("raw_output", {}):
    print(state["raw_output"][" ".join(args)])
elif args == ["list", "-j", "runtimes"]:
    print(json.dumps({"runtimes": state["runtimes"]}))
elif args == ["list", "-j", "devicetypes"]:
    print(json.dumps({"devicetypes": state["devicetypes"]}))
elif args in (["list", "-j", "devices", "available"], ["list", "-j", "devices"]):
    print(json.dumps({"devices": state["devices"]}))
elif args == ["list", "runtimes"]:
    print("== Runtimes ==")
    for runtime in state["runtimes"]:
        print(f'{runtime["platform"]} {runtime["version"]} ({runtime["buildversion"]})')
elif args[:1] == ["create"]:
    name, device_type, runtime = args[1:4]
    created = f"00000000-0000-4000-8000-{len(state['created']) + 1:012d}"
    state["devices"].setdefault(runtime, []).append(
        {"name": name, "state": "Shutdown", "id": created, "dataPath": f"/Devices/{created}/data"}
    )
    state["created"].append({"name": name, "type": device_type, "runtime": runtime})
    save()
    print(created)
elif args[:1] == ["bootstatus"] and args[2:] == ["-b"]:
    found = device(args[1])
    if found is None:
        sys.exit(f"Invalid device: {args[1]}")
    if state.get("bootstatus_hangs"):
        threading.Event().wait()
    if state.get("bootstatus_status"):
        print("Failed to boot", file=sys.stderr)
        sys.exit(state["bootstatus_status"])
    found["state"] = "Booted"
    state["booted"].append(found["id"])
    save()
    print("Device booted.")
elif args[:1] == ["shutdown"] and len(args) == 2:
    found = next((d for devices in state["devices"].values() for d in devices if d["id"] == args[1]), None)
    if found is None:
        sys.exit(f"Invalid device: {args[1]}")
    if state.get("shutdown_status"):
        print("Failed to shut down", file=sys.stderr)
        sys.exit(state["shutdown_status"])
    if found["state"] == "Shutdown":
        print("Unable to shutdown device in current state: Shutdown", file=sys.stderr)
        sys.exit(149)
    found["state"] = "Shutdown"
    state["shutdown"].append(args[1])
    save()
elif args[:1] == ["delete"] and len(args) == 2:
    found = next((d for devices in state["devices"].values() for d in devices if d["id"] == args[1]), None)
    if found is None:
        sys.exit(f"Invalid device: {args[1]}")
    if found["state"] != "Shutdown":
        print(f"Unable to delete a device in the current state: {found['state']}", file=sys.stderr)
        sys.exit(149)
    state["devices"] = {
        runtime: [d for d in devices if d["id"] != args[1]] for runtime, devices in state["devices"].items()
    }
    state["deleted"].append(args[1])
    save()
elif args[:1] in (["install"], ["launch"], ["io"]):
    pass
else:
    sys.exit(f"fake xcrun: unexpected simctl {args}")
"""

# The fake xcodebuild: logs its arguments. It runs the test targets a real run
# would: `test` those the scheme's test action lists in the real project, and
# `test-without-building` those the .xctestrun file names, narrowed by any
# -only-testing, so a case's "failing_target" fails a run only if that run
# includes it, as a failing unit test would. A successful build-for-testing
# writes the .xctestrun files the case names (one, as Xcode does, by default)
# into the build products under -derivedDataPath, naming the scheme's test
# targets, or the case's "xctestrun_targets". Without -project it builds the
# package's own scheme from the current directory, as Xcode does: every
# directory under Tests, in format 2, or the case's "package_xctestrun_targets".
# `-version` prints the case's "xcode_version" (default Xcode 27.2). A test run
# given -resultBundlePath writes the test tree xcresulttool reads from it: one
# test per target run, or the case's "executed_tests" and "skipped_tests"
# counts by target. A UI test bundle also holds a DoubleTapUITests suite of one
# test, or the case's "double_tap_tests" passed and "double_tap_skipped"
# skipped, named "double_tap_suite" if the case says, unless -skip-testing
# names DoubleTapUITests (#30).
# Like Xcode, it refuses a result bundle path that exists.
# The case's "xctestrun_raw" replaces the .xctestrun files a build writes, and
# its "result_tree_raw" the test tree, each verbatim, as output this script
# cannot read.
FAKE_XCODEBUILD = r"""#!/usr/bin/env python3
import json, os, plistlib, re, sys
from pathlib import Path
path = os.environ["FAKE_STATE"]
with open(path, encoding="utf-8") as handle:
    state = json.load(handle)
args = sys.argv[1:]
state["xcodebuild"].append(args)
state["calls"].append(["xcodebuild", *args])
def option(name):
    return args[args.index(name) + 1] if name in args else None
def scheme_targets():
    if option("-project") is None:
        return sorted(p.name for p in (Path.cwd() / "Tests").iterdir() if p.is_dir())
    scheme = Path(option("-project")) / "xcshareddata" / "xcschemes" / f"{option('-scheme')}.xcscheme"
    testable = r'<TestableReference\s+skipped = "NO"[^>]*>\s*<BuildableReference[^>]*BlueprintName = "([^"]+)"'
    return re.findall(testable, scheme.read_text(encoding="utf-8"))
def xctestrun_targets():
    with open(option("-xctestrun"), "rb") as handle:
        run = plistlib.load(handle)
    if "TestConfigurations" in run:
        return [t["BlueprintName"] for c in run["TestConfigurations"] for t in c["TestTargets"]]
    return [v["BlueprintName"] for k, v in run.items() if k != "__xctestrun_metadata__"]
if args[:1] == ["build-for-testing"] and not state.get("xcodebuild_status"):
    products = Path(option("-derivedDataPath")) / "Build" / "Products"
    products.mkdir(parents=True, exist_ok=True)
    if option("-project") is None:
        targets = state.get("package_xctestrun_targets") or scheme_targets()
        configuration = {"Name": "Test Scheme Action", "TestTargets": [{"BlueprintName": n} for n in targets]}
        run = {"__xctestrun_metadata__": {"FormatVersion": 2}, "TestConfigurations": [configuration]}
        written = ["ChronoTarotKit-Package_ChronoTarotKit-Package_watchsimulator26.2-arm64.xctestrun"]
    else:
        targets = state.get("xctestrun_targets") or scheme_targets()
        run = {"__xctestrun_metadata__": {"FormatVersion": 1}, **{n: {"BlueprintName": n} for n in targets}}
        written = state.get("build_writes", ["ChronoTarot Watch App_watchsimulator27.2-arm64.xctestrun"])
    for name in written:
        raw = state.get("xctestrun_raw")
        (products / name).write_bytes(plistlib.dumps(run) if raw is None else raw.encode())
status = state.get("xcodebuild_status", 0)
if args[:1] in (["test"], ["test-without-building"]):
    ran = scheme_targets() if args[:1] == ["test"] else xctestrun_targets()
    only = [arg.split(":", 1)[1] for arg in args if arg.startswith("-only-testing:")]
    ran = [name for name in ran if not only or any(scope.split("/")[0] == name for scope in only)]
    # A suite named after the target ("Target/Suite") narrows the run to it.
    suites_only = {scope.split("/")[0]: scope.split("/")[1] for scope in only if "/" in scope}
    state["tested_targets"].append(ran)
    failing = state.get("failing_target")
    if failing in ran:
        print(f'✘ Test "a deliberately broken test" recorded an issue in {failing}: Expectation failed')
        print("** TEST FAILED **")
        status = status or 65
    bundle = option("-resultBundlePath")
    if bundle is not None:
        if Path(bundle).exists():
            sys.exit(f"xcodebuild: error: Existing file at -resultBundlePath \"{bundle}\"")
        def case(name, result):
            return {"name": name, "nodeType": "Test Case", "result": result}
        def target(name):
            ran_here = state.get("executed_tests", {}).get(name, 1)
            skipped = state.get("skipped_tests", {}).get(name, 0)
            cases = [case(f"test{i}()", "Passed") for i in range(ran_here)]
            cases += [case(f"disabled{i}()", "Skipped") for i in range(skipped)]
            kind = "UI test bundle" if name.endswith("UITests") else "Unit test bundle"
            suites = [{"name": f"{name}Suite", "nodeType": "Test Suite", "children": cases}] if cases else []
            taps = [case(f"testDoubleTap{i}()", "Passed") for i in range(state.get("double_tap_tests", 1))]
            taps += [case(f"disabledDoubleTap{i}()", "Skipped") for i in range(state.get("double_tap_skipped", 0))]
            if kind == "UI test bundle" and taps and f"-skip-testing:{name}/DoubleTapUITests" not in args:
                taps_suite = state.get("double_tap_suite", "DoubleTapUITests")
                suites.append({"name": taps_suite, "nodeType": "Test Suite", "children": taps})
            if name in suites_only:
                suites = [{**suite, "name": suites_only[name]} for suite in suites[:1]]
            return {"name": name, "nodeType": kind, "children": suites}
        plan = {"name": "Test Plan", "nodeType": "Test Plan", "children": [target(name) for name in ran]}
        Path(bundle).mkdir(parents=True)
        tree = state.get("result_tree_raw", json.dumps({"devices": [], "testNodes": [plan]}))
        (Path(bundle) / "tests.json").write_text(tree, encoding="utf-8")
with open(path, "w", encoding="utf-8") as handle:
    json.dump(state, handle)
if args == ["-version"]:
    print(state.get("xcode_version", "Xcode 27.2"))
    print("Build version 00A000")
    sys.exit(0)
sys.exit(status)
"""

# The fake swift: `swift test` passes (or fails with the case's status), the
# coverage report SwiftPM writes is the one the case wrote, and dump-package
# describes the modules the case declares, each with a test target, or the
# case's "test_targets". The build directory is build/debug beside the state
# file, and the report is in its codecov directory, as SwiftPM's are. A
# passing `swift test` builds the test bundles of the case's "layout":
# "combined", one ChronoTarotKitPackageTests bundle as SwiftPM's native build
# system makes (the default); "per-target", a bundle per test target, less the
# case's "missing_bundles", as Swift Build makes; or "none". It also builds the
# case's "stale_bundles", as an earlier build would have left them, and writes
# default.profdata beside the report unless the case sets "no_profdata". With
# "stale_profdata", the codecov-path query finds a profile already there, as
# an earlier run leaves one. It logs every call it receives.
FAKE_SWIFT = r"""#!/usr/bin/env python3
import json, os, sys
from pathlib import Path
path = Path(os.environ["FAKE_STATE"])
state = json.loads(path.read_text(encoding="utf-8"))
args = sys.argv[1:]
state["calls"].append(["swift", *args])
path.write_text(json.dumps(state), encoding="utf-8")
products = path.parent / "build" / "debug"
codecov = products / "codecov"
test_targets = state.get("test_targets", [f"{name}Tests" for name in state.get("declared", [])])
def bundle(name):
    binary = products / f"{name}.xctest" / "Contents" / "MacOS" / name
    binary.parent.mkdir(parents=True, exist_ok=True)
    binary.write_text("", encoding="utf-8")
if args == ["--version"]:
    print("Swift version 6.2 (fake)")
elif args[:1] == ["test"] and "--show-codecov-path" in args:
    codecov.mkdir(parents=True, exist_ok=True)
    report = codecov / "ChronoTarotKit.json"
    report.write_text(json.dumps(state["codecov"]), encoding="utf-8")
    if state.get("stale_profdata"):
        (codecov / "default.profdata").write_text("", encoding="utf-8")
    print(report)
elif args[:1] == ["test"]:
    if state.get("swift_test_status", 0):
        sys.exit(state["swift_test_status"])
    layout = state.get("layout", "combined")
    if layout == "combined":
        bundle("ChronoTarotKitPackageTests")
    elif layout == "per-target":
        for name in test_targets:
            if name not in state.get("missing_bundles", []):
                bundle(name)
    for name in state.get("stale_bundles", []):
        bundle(name)
    codecov.mkdir(parents=True, exist_ok=True)
    if not state.get("no_profdata"):
        (codecov / "default.profdata").write_text("", encoding="utf-8")
elif args[:1] == ["package"] and args[-1:] == ["dump-package"]:
    targets = [{"name": name, "type": "regular"} for name in state["declared"]]
    targets += [{"name": name, "type": "test"} for name in test_targets]
    print(json.dumps({"name": "ChronoTarotKit", "targets": targets}))
else:
    sys.exit(f"fake swift: unexpected {args}")
"""

FAKE_UNAME = "#!/bin/sh\necho Darwin\n"

# Memory is plentiful, unless the case gives "memory_mb", what is available with
# no simulator booted: each booted one then takes BOOTED_MB of it.
BOOTED_MB = 1300
FAKE_VM_STAT = f"""#!/usr/bin/env python3
import json, os
with open(os.environ["FAKE_STATE"], encoding="utf-8") as handle:
    state = json.load(handle)
booted = sum(d["state"] == "Booted" for devices in state["devices"].values() for d in devices)
free = (state["memory_mb"] - {BOOTED_MB} * booted) * 64 if "memory_mb" in state else 2000000
print("Mach Virtual Memory Statistics: (page size of 16384 bytes)")
print(f"Pages free:                              {{free}}.")
print("Pages inactive:                                0.")
print("Pages speculative:                             0.")
"""


@dataclass
class Result:
    """What a script did: its exit status, its output, and the final fake state."""

    status: int
    output: str
    state: dict[str, Any]


@dataclass
class Case:
    """One scenario: the fake world, the command, and what must hold afterwards."""

    name: str
    command: list[str]
    check: Callable[[Result], list[str]]
    runtimes: list[dict[str, Any]] = field(default_factory=list)
    devicetypes: list[dict[str, str]] = field(default_factory=lambda: [SERIES_11, SERIES_12, SE_3_40])
    extra_state: dict[str, Any] = field(default_factory=dict)
    env: dict[str, str] = field(default_factory=dict)
    # .xctestrun files already in the build products, as a build on another
    # machine would leave them, the test targets they name, and their format.
    xctestruns: list[str] = field(default_factory=list)
    xctestrun_targets: list[str] = field(default_factory=lambda: list(SCHEME_TARGETS))
    xctestrun_configurations: bool = False
    # The watch app already built into the build products, as the build step
    # leaves it, for the steps that install it.
    built_app: bool = False
    # The watch scripts run from a checkout made for the case: the main
    # checkout, whose .git is a directory as CI's is, or, given a path, a linked
    # worktree in that directory of the scratch directory, whose .git is a file
    # (#110). Its simulators are sim(MAIN, <os>), or sim(<path>, <os>).
    worktree: str | None = None
    # Run the script through another spelling of the checkout's path, which
    # reaches the same directory: "case", its directory name in capitals, or
    # "firmlink", by way of macOS's /System/Volumes/Data. Where the filesystem
    # has no such spelling (a case-sensitive one, or Linux), a symbolic link
    # of that spelling stands in for it (#140). pwd -P already resolves such a
    # link, so there these cases also pass against a script that names the
    # simulator for the spelling it was given, without F_GETPATH: on Ubuntu,
    # CI's self-test leg, they are vacuous for that mutant (M1 in #155). Only
    # the macOS gate, where the spelling is real, catches it (#156).
    spelling: str | None = None
    # Commands run first, each in its own process, in the same fake world and
    # checkout; the case checks the last command, ``command`` (#140).
    before: list[list[str]] = field(default_factory=list)


def write_executable(path: Path, text: str) -> None:
    """Write a script and make it executable."""
    path.write_text(text, encoding="utf-8")
    path.chmod(path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


# The scripts whose simulator depends on the checkout they run from (#110).
WATCH_SCRIPTS = {"scripts/watch-sim.sh", "scripts/test-watch.sh"}


def checkout(scratch: Path, worktree: str | None) -> Path:
    """Make a checkout of this repository in ``scratch`` and return its top.

    It links to the real scripts, app and package, so the scripts under test
    are this tree's. Without ``worktree`` it is a main checkout, whose .git is a
    directory, as CI's is; with one it is a linked worktree in a directory of
    that path, whose .git is a file naming the main checkout's git directory.
    """
    top = scratch / (worktree or MAIN)
    top.mkdir(parents=True)
    for part in ("scripts", "App", "Packages"):
        (top / part).symlink_to(ROOT / part)
    if worktree is None:
        (top / ".git").mkdir()
    else:
        (top / ".git").write_text(f"gitdir: {scratch}/chrono-tarot/.git/worktrees/{worktree}\n", encoding="utf-8")
    return top


# Where macOS's data volume, which holds every user's files, is also mounted.
DATA_VOLUME = Path("/System/Volumes/Data")


def spelled(top: Path, spelling: str | None) -> Path:
    """Another path to the checkout at ``top``: the same directory, spelled as ``spelling`` says (see Case.spelling)."""
    if spelling is None:
        return top
    if spelling == "case":
        other = top.with_name(top.name.upper())
        if not other.exists():
            other.symlink_to(top)
        return other
    real = top.resolve()
    other = DATA_VOLUME / real.relative_to(real.anchor)
    if other.exists() and other.samefile(real):
        return other
    link = top.parent / "System-Volumes-Data"
    link.symlink_to(top.parent)
    return link / top.name


def execute(argv: list[str], cwd: Path, env: dict[str, str]) -> tuple[int, str]:
    """Run one command and return its exit status and output, stopping it if it runs too long."""
    # Its own process group, so a script that runs on when it should have
    # stopped (check-all running the whole gate, which runs this self-test
    # again) is ended with everything it started.
    with subprocess.Popen(
        argv,
        cwd=cwd,
        env=env,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        start_new_session=True,
    ) as process:
        try:
            output, _ = process.communicate(timeout=CASE_TIMEOUT_SECONDS)
        except subprocess.TimeoutExpired:
            os.killpg(process.pid, signal.SIGKILL)
            output, _ = process.communicate()
            output += f"\n[still running after {CASE_TIMEOUT_SECONDS} s; stopped]"
    return process.returncode, output


def run(case: Case) -> Result:
    """Run one case's command inside its fake world."""
    script = ROOT / case.command[0]
    if not script.is_file():
        return Result(
            127,
            f"{case.command[0]} does not exist",
            {"created": [], "booted": [], "xcodebuild": [], "calls": [], "shutdown": [], "deleted": []},
        )
    with tempfile.TemporaryDirectory() as scratch:
        names = real_names(Path(scratch), case.worktree or MAIN, json.dumps([case.extra_state, case.env]))
        given_state, given_env = json.loads(replaced(json.dumps([case.extra_state, case.env]), names))
        top = ROOT
        if case.command[0] in WATCH_SCRIPTS:
            top = spelled(checkout(Path(scratch), case.worktree), case.spelling)
        bin_dir = Path(scratch) / "bin"
        bin_dir.mkdir()
        write_executable(bin_dir / "xcrun", FAKE_XCRUN)
        write_executable(bin_dir / "xcodebuild", FAKE_XCODEBUILD)
        write_executable(bin_dir / "swift", FAKE_SWIFT)
        write_executable(bin_dir / "uname", FAKE_UNAME)
        write_executable(bin_dir / "vm_stat", FAKE_VM_STAT)
        state_path = Path(scratch) / "state.json"
        state = {
            "runtimes": case.runtimes,
            "devicetypes": case.devicetypes,
            "devices": {},
            "created": [],
            "booted": [],
            "xcodebuild": [],
            "tested_targets": [],
            "calls": [],
            "shutdown": [],
            "deleted": [],
            "llvm_cov": [],
            **given_state,
        }
        state_path.write_text(json.dumps(state), encoding="utf-8")
        # The build products live in the scratch directory, never in the tree.
        derived_data = Path(scratch) / "DerivedData"
        products = derived_data / "Build" / "Products"
        products.mkdir(parents=True)
        if case.built_app:
            (products / "Debug-watchsimulator" / "ChronoTarot Watch App.app").mkdir(parents=True)
        for name in case.xctestruns:
            (products / name).write_bytes(
                xctestrun(case.xctestrun_targets, configurations=case.xctestrun_configurations)
            )
        # A WATCH_SIM_DEVICE_NAME in the caller's environment would rename
        # every case's simulator; a case that wants one sets it in case.env.
        env = {
            **{name: value for name, value in os.environ.items() if name != "WATCH_SIM_DEVICE_NAME"},
            "PATH": f"{bin_dir}{os.pathsep}{os.environ['PATH']}",
            "FAKE_STATE": str(state_path),
            "WATCH_SIM_MIN_FREE_MB": "0",
            "WATCH_SIM_DERIVED_DATA": str(derived_data),
            "WATCH_SIM_PACKAGE_DERIVED_DATA": str(Path(scratch) / "PackageDerivedData"),
            **given_env,
        }
        env.pop("DEVELOPER_DIR", None)
        status, output = 0, ""
        for command in [*case.before, case.command]:
            status, output = execute([str(top / command[0]), *command[1:]], top, env)
            if status != 0:
                break
        placeholders = {name: placeholder for placeholder, name in names.items()}
        final = json.loads(replaced(state_path.read_text(encoding="utf-8"), placeholders))
    return Result(status, replaced(output, placeholders), final)


TEST_ACTIONS = (["test"], ["test-without-building"])


def tests_run(result: Result) -> list[list[str]]:
    """The xcodebuild calls that ran tests, with or without building first."""
    return [args for args in result.state["xcodebuild"] if args[:1] in TEST_ACTIONS]


def builds(result: Result) -> list[list[str]]:
    """The xcodebuild calls that built anything."""
    return [args for args in result.state["xcodebuild"] if args[:1] in (["build"], ["build-for-testing"], ["test"])]


def expect(*, status: str, contains: tuple[str, ...] = (), tests: int | None = None) -> Callable[[Result], list[str]]:
    """Build a check: exit status ("zero", "nonzero" or a number), output text, and test runs."""

    def check(result: Result) -> list[str]:
        problems: list[str] = []
        if status == "zero" and result.status != 0:
            problems.append(f"exited {result.status}, expected 0")
        elif status == "nonzero" and result.status == 0:
            problems.append("exited 0, expected a failure")
        elif status not in {"zero", "nonzero"} and str(result.status) != status:
            problems.append(f"exited {result.status}, expected {status}")
        problems += [f"output lacks {text!r}" for text in contains if text not in result.output]
        if re.search(r"(?i)\bskip", result.output):
            problems.append("output reports a skip")
        if tests is not None and len(tests_run(result)) != tests:
            problems.append(f"ran xcodebuild test {len(tests_run(result))} times, expected {tests}")
        return problems

    return check


def lacks(text: str) -> Callable[[Result], list[str]]:
    """Check that the output does not contain ``text``."""
    return lambda result: [f"output has {text!r}"] if text in result.output else []


def one_error(result: Result) -> list[str]:
    """Check that the script printed exactly one error line: the first error stopped it, and no second one followed."""
    errors = [line for line in result.output.splitlines() if line.startswith("watch-sim.sh: ")]
    return [] if len(errors) == 1 else [f"printed {len(errors)} errors, expected one: {errors}"]


# The gate never runs the StoreKit tests on watchOS 27, and nor does CI, so its
# ending says so whatever legs it ran (docs/adr/0036, #253).
STORE_NOT_RUN = (
    "NOT RUN: the StoreKit tests on watchOS 27, whose simulators Apple's test store does not work on "
    "(docs/adr/0036). CI does not run them either (#253)."
)
# What the scripts say when asked for them there.
# The jobs that run what Linux cannot, both of the strict build's among them (ADR-0041).
MACOS_JOBS = (
    'CI runs them in the "Domain tests", "Package tests and strict build (macOS)", "Strict build (watchOS 27)", '
    '"Test (watchOS 27)" and "Test (watchOS 26)" jobs; scripts/test-package.sh runs the domain tests here in Docker.'
)
STORE_REFUSAL = ("store-tests runs on watchOS 26 only", "docs/adr/0036", "#253")
STORE_VERDICT = "Run nowhere: the StoreKit tests on watchOS 27 (#253)."


def verdict_after_not_run(*, not_run: tuple[str, ...], verdict: tuple[str, ...]) -> Callable[[Result], list[str]]:
    """Check check-all's ending: each NOT RUN line, then a last line, the verdict, that names what did not run (#74).

    A NOT RUN line printed after the verdict reads as an afterthought to a
    result that has already claimed everything passed.
    """

    def check(result: Result) -> list[str]:
        lines = [line for line in result.output.splitlines() if line.strip()]
        if not lines:
            return ["printed nothing"]
        last = lines[-1]
        problems = [f"output lacks the line {line!r}" for line in not_run if line not in lines]
        problems += [f"the verdict {last!r} does not name {text!r}" for text in verdict if text not in last]
        if any(line.startswith("NOT RUN") for line in lines[lines.index(last) :]):
            problems.append(f"a NOT RUN line is the last line, after no verdict: {last!r}")
        return problems

    return check


# The compiler flags that make every profile counter update atomic (#202).
# Swift Testing runs tests in parallel threads, and LLVM's plain counter
# increments lose updates when two threads race on one counter, so the
# coverage counts, and the lines llvm-cov derives from them, changed from run
# to run on the same code.
ATOMIC_COUNTERS = ["-Xswiftc", "-Xllvm", "-Xswiftc", "-instrprof-atomic-counter-update-all"]


def coverage_run_is_atomic(result: Result) -> list[str]:
    """Check that the coverage run, and the codecov-path query beside it, build with atomic profile counters (#202)."""
    tests = [call for call in result.state["calls"] if call[:2] == ["swift", "test"]]
    if not tests:
        return ["ran no swift test"]
    width = len(ATOMIC_COUNTERS)
    return [
        f"swift test without atomic profile counters: {call}"
        for call in tests
        if not any(call[i : i + width] == ATOMIC_COUNTERS for i in range(len(call)))
    ]


def all_of(*checks: Callable[[Result], list[str]]) -> Callable[[Result], list[str]]:
    """Combine checks."""
    return lambda result: [problem for check in checks for problem in check(result)]


def created_only(name: str, device_type: str, runtime: dict[str, Any]) -> Callable[[Result], list[str]]:
    """Check that the script created exactly this simulator, once."""

    def check(result: Result) -> list[str]:
        wanted = {"name": name, "type": device_type, "runtime": runtime["identifier"]}
        return (
            [] if result.state["created"] == [wanted] else [f"created {result.state['created']}, expected [{wanted}]"]
        )

    return check


def created_on(name: str, device_type: str, runtime: dict[str, Any]) -> Callable[[Result], list[str]]:
    """Check that the script created exactly this simulator and tested on it."""
    return all_of(created_only(name, device_type, runtime), tested_on(f"platform=watchOS Simulator,id={created_id(1)}"))


def booted_before_test(device_id: str) -> Callable[[Result], list[str]]:
    """Check that `simctl bootstatus <id> -b`, and no other boot, finished before xcodebuild test started (#85).

    The simulator is addressed by its id, never its name: a same-named
    simulator left on another runtime would make the name ambiguous, and simctl
    could boot one while xcodebuild boots the other (#89).

    Left to itself, xcodebuild boots a shut-down destination and installs and
    launches the test runner while that boot is still finishing. On a new
    simulator's first boot on a freshly downloaded runtime, the launch then
    failed with "Unknown application display identifier" (run 47009720309).
    """

    def check(result: Result) -> list[str]:
        calls = result.state["calls"]
        boot = ["simctl", "bootstatus", device_id, "-b"]
        test = next(
            (index for index, call in enumerate(calls) if call[:1] == ["xcodebuild"] and call[1:2] in TEST_ACTIONS),
            None,
        )
        if boot not in calls:
            return [
                f"never waited for {device_id} to finish booting (`simctl bootstatus {device_id} -b`); calls: {calls}"
            ]
        if test is None or calls.index(boot) > test:
            return [f"xcodebuild test did not come after `simctl bootstatus {device_id} -b`; calls: {calls}"]
        if result.state["booted"] != [device_id]:
            return [f"booted {result.state['booted']}, expected only [{device_id!r}]"]
        return []

    return check


def ran_no_simctl(result: Result) -> list[str]:
    """Check that the script stopped before it ran any simctl command."""
    calls = [call for call in result.state["calls"] if call[:1] == ["simctl"]]
    return [f"ran {calls} before stopping"] if calls else []


def created_nothing(result: Result) -> list[str]:
    """Check that the script reused the simulator it found."""
    return [f"created {result.state['created']} although the simulator existed"] if result.state["created"] else []


def deleted(device_ids: list[str], *, shut_down: list[str]) -> Callable[[Result], list[str]]:
    """Check that the script deleted exactly these simulators, shutting down first exactly the booted ones."""

    def check(result: Result) -> list[str]:
        problems: list[str] = []
        if sorted(result.state["deleted"]) != sorted(device_ids):
            problems.append(f"deleted {sorted(result.state['deleted'])}, expected {sorted(device_ids)}")
        if sorted(result.state["shutdown"]) != sorted(shut_down):
            problems.append(f"shut down {sorted(result.state['shutdown'])}, expected {sorted(shut_down)}")
        return problems

    return check


def tested_on(destination: str) -> Callable[[Result], list[str]]:
    """Check that xcodebuild tested on exactly this destination."""

    def check(result: Result) -> list[str]:
        found = [args[args.index("-destination") + 1] for args in tests_run(result) if "-destination" in args]
        return [] if found == [destination] else [f"tested on {found}, expected [{destination!r}]"]

    return check


def ran_built_products(xctestrun: str) -> Callable[[Result], list[str]]:
    """Check that the tests ran once, without building, from this .xctestrun file, and nothing was built (ADR-0013)."""

    def check(result: Result) -> list[str]:
        runs = tests_run(result)
        problems = [f"built {builds(result)}; the products were already built"] if builds(result) else []
        if [args[:1] for args in runs] != [["test-without-building"]]:
            return [*problems, f"ran {runs}, expected one xcodebuild test-without-building"]
        args = runs[0]
        given = Path(args[args.index("-xctestrun") + 1]).name if "-xctestrun" in args else None
        if given != xctestrun:
            problems.append(f"ran -xctestrun {given!r}, expected {xctestrun!r}")
        return problems

    return check


def ran_targets(targets: list[str]) -> Callable[[Result], list[str]]:
    """Check that the one test run ran exactly these test targets."""

    def check(result: Result) -> list[str]:
        ran = result.state["tested_targets"]
        return [] if [sorted(run) for run in ran] == [sorted(targets)] else [f"ran {ran}, expected [{targets}]"]

    return check


def shut_down_only(*device_ids: str) -> Callable[[Result], list[str]]:
    """Check that the script shut down exactly these simulators, each once."""

    def check(result: Result) -> list[str]:
        found = result.state["shutdown"]
        return [] if sorted(found) == sorted(device_ids) else [f"shut down {found}, expected {sorted(device_ids)}"]

    return check


def shut_down_after_test(device_id: str) -> Callable[[Result], list[str]]:
    """Check that the script shut down exactly `device_id`, after its xcodebuild test run."""

    def check(result: Result) -> list[str]:
        if result.state["shutdown"] != [device_id]:
            return [f"shut down {result.state['shutdown']}, expected [{device_id!r}]"]
        calls = result.state["calls"]
        shutdown = calls.index(["simctl", "shutdown", device_id]) if ["simctl", "shutdown", device_id] in calls else -1
        tests = [i for i, call in enumerate(calls) if call[:2] == ["xcodebuild", "test-without-building"]]
        if not tests or shutdown < tests[-1]:
            return [f"the shutdown of {device_id} should follow the test run: {calls}"]
        return []

    return check


def tried_to_shut_down(device_id: str) -> Callable[[Result], list[str]]:
    """Check that the script asked simctl to shut `device_id` down, as its last simctl call."""

    def check(result: Result) -> list[str]:
        simctl = [call for call in result.state["calls"] if call[:1] == ["simctl"]]
        if not simctl or simctl[-1] != ["simctl", "shutdown", device_id]:
            return [f"the last simctl call should shut {device_id} down: {simctl}"]
        return []

    return check


def never_shut_down(result: Result) -> list[str]:
    """Check that the script never asked simctl to shut any simulator down, whether or not simctl would have."""
    calls = [call for call in result.state["calls"] if call[:2] == ["simctl", "shutdown"]]
    return [f"ran {calls}, expected no simctl shutdown"] if calls else []


def bundle_named(name: str) -> Callable[[Result], list[str]]:
    """Every test run wrote its result bundle to a path ending in `name`."""

    def check(result: Result) -> list[str]:
        runs = [args for args in result.state["xcodebuild"] if args[:1] in (["test"], ["test-without-building"])]
        if not runs:
            return ["no test run to check"]
        paths = [args[args.index("-resultBundlePath") + 1] for args in runs if "-resultBundlePath" in args]
        wrong = [path for path in paths if not path.endswith(f"/{name}")]
        return [f"result bundles {wrong}, expected each to be {name}"] if wrong or not paths else []

    return check


def only_tested(scope: str) -> Callable[[Result], list[str]]:
    """Every test run passed -only-testing for exactly `scope`."""

    def check(result: Result) -> list[str]:
        runs = [args for args in result.state["xcodebuild"] if args[:1] in (["test"], ["test-without-building"])]
        if not runs:
            return ["no test run to check"]
        wrong = [
            args for args in runs if [a for a in args if a.startswith("-only-testing:")] != [f"-only-testing:{scope}"]
        ]
        return [f"each test run should test only {scope}, but this one did not: {wrong[0]}"] if wrong else []

    return check


def double_tap_left_out(*, left_out: bool) -> Callable[[Result], list[str]]:
    """Every UI test run passed -skip-testing for the Double Tap UI tests, or none did (#30)."""

    def check(result: Result) -> list[str]:
        skip = "-skip-testing:ChronoTarotUITests/DoubleTapUITests"
        runs = [args for args in result.state["xcodebuild"] if args[:1] in (["test"], ["test-without-building"])]
        if not runs:
            return ["no test run to check"]
        wrong = [args for args in runs if (skip in args) != left_out]
        if wrong:
            verb = "leave out" if left_out else "run"
            return [f"each test run should {verb} the Double Tap UI tests, but this one did not: {wrong[0]}"]
        return []

    return check


def built_package_tests_then_ran_them(device_id: str) -> Callable[[Result], list[str]]:
    """Check the watchOS 26 package-test path (ADR-0017).

    One build-for-testing of the package's own ChronoTarotKit-Package scheme, from the
    package directory, for any watchOS simulator; then one test-without-building
    of the .xctestrun file it wrote, on this simulator, after its boot.
    """

    def check(result: Result) -> list[str]:
        calls = result.state["xcodebuild"]
        builds_ = [args for args in calls if args[:1] == ["build-for-testing"]]
        runs = [args for args in calls if args[:1] == ["test-without-building"]]
        problems: list[str] = []
        wanted_build = [
            "build-for-testing",
            "-scheme",
            "ChronoTarotKit-Package",
            "-destination",
            PACKAGE_SCHEME_DESTINATION,
        ]
        if len(builds_) != 1 or builds_[0][:5] != wanted_build or "-project" in builds_[0]:
            problems.append(f"built {builds_}, expected one {wanted_build} from the package directory")
        if len(runs) != 1:
            return [*problems, f"ran {runs}, expected one test-without-building"]
        given = Path(runs[0][runs[0].index("-xctestrun") + 1]).name if "-xctestrun" in runs[0] else ""
        if not given.startswith("ChronoTarotKit-Package_"):
            problems.append(f"ran -xctestrun {given!r}, expected the package scheme's .xctestrun file")
        if calls.index(builds_[0]) > calls.index(runs[0]) if builds_ else False:
            problems.append("ran the package tests before building them")
        return problems + tested_on(f"platform=watchOS Simulator,id={device_id}")(result)

    return check


def ran_store_tests(device_id: str) -> Callable[[Result], list[str]]:
    """Check the StoreKit test path (docs/adr/0036).

    One xcodebuild test of the StoreKitTests scheme, on this simulator, after
    its boot, with its result bundle where CI keeps the package tests'.
    """

    def check(result: Result) -> list[str]:
        runs = [args for args in result.state["xcodebuild"] if args != ["-version"]]
        if len(runs) != 1 or runs[0][:1] != ["test"] or "StoreKitTests" not in runs[0]:
            return [f"ran {runs}, expected one xcodebuild test of the StoreKitTests scheme"]
        derived_data = Path(runs[0][runs[0].index("-derivedDataPath") + 1]).name
        problems = [] if derived_data == "PackageDerivedData" else [f"built into {derived_data}"]
        return (
            problems
            + ran_targets(STORE_TARGETS)(result)
            + booted_before_test(device_id)(result)
            + tested_on(f"platform=watchOS Simulator,id={device_id}")(result)
        )

    return check


def built_for_any_simulator(result: Result) -> list[str]:
    """Check that build-for-testing built for a generic watchOS simulator, and needed no runtime or device."""
    generic = "generic/platform=watchOS Simulator"
    found = [args for args in result.state["xcodebuild"] if args[:1] == ["build-for-testing"]]
    problems = []
    if len(found) != 1 or "-destination" not in found[0] or found[0][found[0].index("-destination") + 1] != generic:
        problems.append(f"built with {found}, expected one build-for-testing for {generic!r}")
    if result.state["created"]:
        problems.append(f"created {result.state['created']}; building for testing needs no simulator")
    if any(call[:2] == ["simctl", "bootstatus"] for call in result.state["calls"]):
        problems.append("booted a simulator; building for testing needs none")
    return problems


# A Mac where the main checkout and two linked worktrees, lane-a and lane-b,
# have each run the gate: every checkout's simulators, two of them booted. It
# also holds simulators named as before #114, with no hash: the main
# checkout's, and those of a worktree lane-c that ran the older script.
EVERY_CHECKOUT = {
    "devices": {
        WATCH_26["identifier"]: [
            simulator(sim(MAIN, 26), PINNED_26_ID),
            simulator(sim("lane-a", 26), LANE_A_26_ID, "Booted"),
            simulator(sim("lane-b", 26), LANE_B_26_ID, "Booted"),
            simulator("ChronoTarot Watch 26", LEGACY_26_ID),
            simulator("ChronoTarot Watch 26 (lane-c)", LEGACY_LANE_C_26_ID),
        ],
        WATCH_27_2["identifier"]: [
            simulator(sim(MAIN, 27), DEFAULT_27_ID),
            simulator(sim("lane-b", 27), LANE_B_27_ID),
            simulator("ChronoTarot Watch 27", LEGACY_27_ID),
        ],
    }
}
# What clean prints for a simulator named as before #114, which it leaves alone.
LEGACY_HINT = "named as before #114"


def legacy_listed(*device_ids: str) -> Callable[[Result], list[str]]:
    """Check that clean named exactly these simulators as left alone, each with the command that deletes it."""

    def check(result: Result) -> list[str]:
        listed = [line for line in result.output.splitlines() if LEGACY_HINT in line]
        wanted = [f"'xcrun simctl delete {device_id}'" for device_id in device_ids]
        problems = [f"lists no line with {text}" for text in wanted if not any(text in line for line in listed)]
        if len(listed) != len(device_ids):
            problems.append(f"listed {len(listed)} simulators as left alone, expected {len(device_ids)}: {listed}")
        return problems

    return check


# Output that watch-sim.sh cannot read: text that is not JSON, and JSON without
# the top-level key the script reads.
NOT_JSON = "{not json"
NO_KEY = "{}"
# Each simctl listing watch-sim.sh reads, the step that reads it, and its key.
SIMCTL_LISTINGS = [
    ("list -j runtimes", ["--os", "26", "device"], "runtimes"),
    ("list -j devicetypes", ["--os", "26", "device"], "devicetypes"),
    ("list -j devices available", ["--os", "26", "device"], "devices"),
    ("list -j devices", ["clean"], "devices"),
]


# JSON with the top-level key, but not the shape beneath it that the script
# reads: each simctl listing, the step that reads it, the output, and what the
# message must name (#140).
WATCH_26_ID = WATCH_26["identifier"]
MISSHAPEN_LISTINGS = [
    ("list -j runtimes", ["--os", "26", "device"], {"runtimes": {}}, '["runtimes"] is a dict, not a list'),
    (
        "list -j runtimes",
        ["--os", "26", "device"],
        {"runtimes": [{key: value for key, value in WATCH_26.items() if key != "version"}]},
        '["runtimes"][0] has no "version"',
    ),
    (
        "list -j runtimes",
        ["--os", "26", "device"],
        {"runtimes": [{**WATCH_26, "version": "26.x"}]},
        """["runtimes"][0]["version"] is '26.x'""",
    ),
    ("list -j devicetypes", ["--os", "26", "device"], {"devicetypes": ["x"]}, '["devicetypes"][0] is a str'),
    (
        "list -j devicetypes",
        ["--os", "26", "device"],
        {"devicetypes": [{"identifier": SERIES_11["identifier"]}]},
        '["devicetypes"][0] has no "name"',
    ),
    ("list -j devices available", ["--os", "26", "device"], {"devices": []}, '["devices"] is a list, not a dict'),
    (
        "list -j devices available",
        ["--os", "26", "device"],
        {"devices": {WATCH_26_ID: [{"state": "Shutdown", "id": PINNED_26_ID}]}},
        f'["devices"]["{WATCH_26_ID}"][0] has no "name"',
    ),
    ("list -j devices", ["clean"], {"devices": []}, '["devices"] is a list, not a dict'),
    ("list -j devices", ["clean"], {"devices": {WATCH_26_ID: ["x"]}}, f'["devices"]["{WATCH_26_ID}"][0] is a str'),
]


def unreadable_output_cases() -> list[Case]:
    """One case per place watch-sim.sh parses a tool's output, given output it cannot read (#111).

    Each must stop the script with a message that names the command, not a
    Python traceback. A simctl listing or an .xctestrun file it cannot read
    stops it before it creates, shuts down or deletes anything.
    """
    stopped = all_of(one_error, lacks("Traceback"), created_nothing, deleted([], shut_down=[]))
    cases = [
        Case(
            f"unreadable output of simctl {listing} ({raw}) stops {' '.join(step)} with a message naming it",
            ["scripts/watch-sim.sh", *step],
            all_of(
                expect(
                    status="nonzero",
                    contains=(
                        f"watch-sim.sh: cannot read the output of 'xcrun simctl {listing}'",
                        *([f'"{key}"'] if raw == NO_KEY else []),
                    ),
                    tests=0,
                ),
                stopped,
            ),
            runtimes=[WATCH_26],
            extra_state={"raw_output": {listing: raw}},
        )
        for listing, step, key in SIMCTL_LISTINGS
        for raw in (NOT_JSON, NO_KEY)
    ]
    cases += [
        Case(
            f"misshapen output of simctl {listing} ({named}) stops {' '.join(step)} with a message naming it",
            ["scripts/watch-sim.sh", *step],
            all_of(
                expect(
                    status="nonzero",
                    contains=(f"watch-sim.sh: cannot read the output of 'xcrun simctl {listing}'", named),
                    tests=0,
                ),
                stopped,
            ),
            runtimes=[WATCH_26],
            extra_state={"raw_output": {listing: json.dumps(raw)}},
        )
        for listing, step, raw, named in MISSHAPEN_LISTINGS
    ]
    cases += [
        Case(
            f"an unreadable xcresulttool test tree ({raw}) fails the test run with a message naming it",
            ["scripts/watch-sim.sh", "--os", "26", "test-without-building"],
            all_of(
                expect(
                    status="nonzero",
                    contains=(
                        "watch-sim.sh: ",
                        "xcresulttool get test-results tests",
                        *(['"testNodes"'] if raw == NO_KEY else []),
                    ),
                    tests=1,
                ),
                one_error,
                lacks("Traceback"),
            ),
            runtimes=[WATCH_26],
            extra_state={"result_tree_raw": raw},
            xctestruns=[XCTESTRUN],
        )
        for raw in (NOT_JSON, NO_KEY)
    ]
    cases += [
        Case(
            f"a misshapen xcresulttool test tree ({named}) fails the test run with a message naming it",
            ["scripts/watch-sim.sh", "--os", "26", "test-without-building"],
            all_of(
                expect(
                    status="nonzero",
                    contains=("watch-sim.sh: cannot read the output of 'xcrun xcresulttool get test-results", named),
                    tests=1,
                ),
                one_error,
                lacks("Traceback"),
            ),
            runtimes=[WATCH_26],
            extra_state={"result_tree_raw": json.dumps(raw)},
            xctestruns=[XCTESTRUN],
        )
        for raw, named in (
            ({"testNodes": {}}, '["testNodes"] is a dict, not a list'),
            ({"testNodes": [{"children": "x"}]}, '["testNodes"][0]["children"] is a str, not a list'),
            (
                {"testNodes": [{"children": [{"name": "ChronoTarotUITests", "children": [7]}]}]},
                '["testNodes"][0]["children"][0]["children"][0] is an int, not a dict',
            ),
        )
    ]
    # check_test_targets reads the tree first and rejects a misshapen one, so
    # the cases above never reach check_double_tap_ran. Here only its read is
    # misshapen, so its own shape check must stop it (#156).
    cases += [
        Case(
            f"a misshapen test tree that only the Double Tap check reads ({named}) fails the run naming it",
            ["scripts/watch-sim.sh", "--os", "26", "test-without-building"],
            all_of(
                expect(
                    status="nonzero",
                    contains=(
                        "Every test target ran at least one test",
                        "watch-sim.sh: cannot read the output of 'xcrun xcresulttool get test-results",
                        named,
                    ),
                    tests=1,
                ),
                one_error,
                lacks("Traceback"),
            ),
            runtimes=[WATCH_26],
            extra_state={"result_tree_later_raw": json.dumps(raw)},
            xctestruns=[XCTESTRUN],
        )
        for raw, named in (
            ({"testNodes": {}}, '["testNodes"] is a dict, not a list'),
            ({"testNodes": [{"children": "x"}]}, '["testNodes"][0]["children"] is a str, not a list'),
        )
    ]
    # The message names the file and why it cannot be read, so a case passes
    # only on the parse error, not on any other message about .xctestrun files.
    cases += [
        Case(
            f"an unreadable .xctestrun file ({reason}) fails build-for-testing with a message naming it",
            ["scripts/watch-sim.sh", "build-for-testing"],
            all_of(
                expect(
                    status="nonzero",
                    contains=("watch-sim.sh: cannot read the .xctestrun file ", f"{XCTESTRUN} ({named}"),
                    tests=0,
                ),
                stopped,
            ),
            extra_state={"xctestrun_raw": raw},
        )
        for reason, raw, named in (
            ("not a property list", "not a property list", "InvalidFileException"),
            ("a list, not a dictionary", plistlib.dumps([]).decode(), "it holds a list, not a dictionary"),
            (
                "configurations that are not a list",
                plistlib.dumps({"TestConfigurations": {}}).decode(),
                'its ["TestConfigurations"] is a dict, not a list',
            ),
            (
                "a test target that is not a dictionary",
                plistlib.dumps({"TestConfigurations": [{"TestTargets": ["x"]}]}).decode(),
                'its ["TestConfigurations"][0]["TestTargets"][0] is a str, not a dict',
            ),
        )
    ]
    return cases


PACKAGE_SOURCES = ROOT / "Packages" / "ChronoTarotKit" / "Sources"
EVERY_MODULE_COVERED = dict.fromkeys(coverage_gate.THRESHOLDS, (3, 3))


def codecov(sources: Path, lines: dict[str, tuple[int, int]]) -> dict[str, Any]:
    """An llvm-cov export with one file per module under ``sources``: (count, covered) lines."""
    files = [
        {
            "filename": str(sources / module / f"{module}Module.swift"),
            "summary": {"lines": {"count": count, "covered": covered}},
        }
        for module, (count, covered) in lines.items()
    ]
    return {"type": coverage_gate.REPORT_TYPE, "version": "2.0.1", "data": [{"files": files}]}


EVERY_MODULE = [*coverage_gate.THRESHOLDS, *sorted(coverage_gate.UNMEASURED)]


def package_tests(
    lines: dict[str, tuple[int, int]],
    sources: Path = PACKAGE_SOURCES,
    declared: list[str] = EVERY_MODULE,
) -> dict[str, Any]:
    """The fake world for scripts/test-package.sh on macOS: the modules declared, and this report."""
    return {"codecov": codecov(sources, lines), "declared": declared}


def rename_modules(modules: list[str], old: str, new: str) -> list[str]:
    """The same declared modules, with one renamed."""
    return [new if name == old else name for name in modules]


def rename_lines(lines: dict[str, tuple[int, int]], old: str, new: str) -> dict[str, tuple[int, int]]:
    """The same report lines, with one module renamed."""
    return {new if name == old else name: counts for name, counts in lines.items()}


def without(module: str) -> dict[str, tuple[int, int]]:
    """Every module covered, except that ``module`` is missing from the report."""
    return {name: lines for name, lines in EVERY_MODULE_COVERED.items() if name != module}


EVERY_TEST_TARGET = [f"{module}Tests" for module in EVERY_MODULE]


def per_target(overrides: dict[str, Any] | None = None) -> dict[str, Any]:
    """Swift Build's layout, a test bundle per test target, as CI's Swift 6.4 builds it (#223).

    Each bundle covers its own module, and AppShellTests every module but
    Widgets, as AppShell links them. SwiftPM 6.4.0 to 6.4.3 exports coverage
    from one binary at a time into one file, so its report holds only what
    the last bundle run, AppShellTests, covers; an export over every bundle
    holds every module.
    """
    covers = {f"{module}Tests": [module] for module in EVERY_MODULE}
    covers["AppShellTests"] = [module for module in EVERY_MODULE if module != "Widgets"]
    return {
        **package_tests(without("Widgets")),
        "export": codecov(PACKAGE_SOURCES, EVERY_MODULE_COVERED),
        "covers": covers,
        "layout": "per-target",
        **(overrides or {}),
    }


def exported(binaries: list[str]) -> Callable[[Result], list[str]]:
    """Check that coverage was exported once, from exactly these binaries, or, given none, never."""

    def check(result: Result) -> list[str]:
        calls = result.state["llvm_cov"]
        if not binaries:
            return [f"llvm-cov export ran {calls}, and should not have"] if calls else []
        if len(calls) != 1 or sorted(calls[0]) != sorted(binaries):
            return [f"llvm-cov export ran {calls}, not once over {sorted(binaries)}"]
        return []

    return check


CASES = [
    # scripts/test-package.sh enforces coverage and never passes for want of data (#15).
    Case(
        "the package tests pass when every module meets its threshold",
        ["scripts/test-package.sh"],
        expect(status="zero", contains=("Coverage gate passed",)),
        extra_state=package_tests(EVERY_MODULE_COVERED),
    ),
    Case(
        "the package tests measure coverage with atomic profile counters, so parallel tests count exactly (#202)",
        ["scripts/test-package.sh"],
        all_of(expect(status="zero"), coverage_run_is_atomic),
        extra_state=package_tests(EVERY_MODULE_COVERED),
    ),
    Case(
        "the package tests fail when no coverage entry is under Sources (a path mismatch)",
        ["scripts/test-package.sh"],
        expect(status="nonzero", contains=("the report's paths do not match this checkout", "/workspace/Packages")),
        extra_state=package_tests(EVERY_MODULE_COVERED, Path("/workspace/Packages/ChronoTarotKit/Sources")),
    ),
    Case(
        "the package tests fail when a measured module has no executable lines",
        ["scripts/test-package.sh"],
        expect(status="nonzero", contains=("TarotCore has no executable lines",)),
        extra_state=package_tests({**EVERY_MODULE_COVERED, "TarotCore": (0, 0)}),
    ),
    Case(
        "the package tests fail when a measured module is missing from the report",
        ["scripts/test-package.sh"],
        expect(status="nonzero", contains=("DrawService has a 95% threshold and is missing",)),
        extra_state=package_tests(without("DrawService")),
    ),
    Case(
        "the package tests fail when a module is below its threshold",
        ["scripts/test-package.sh"],
        expect(status="nonzero", contains=("Journal covers 94.00% of its lines, below its 95% threshold",)),
        extra_state=package_tests({**EVERY_MODULE_COVERED, "Journal": (100, 94)}),
    ),
    Case(
        "the package tests fail on macOS when a thresholded module is renamed in Package.swift",
        ["scripts/test-package.sh"],
        expect(
            status="nonzero",
            contains=(
                "DrawService has a 95% threshold but Package.swift does not declare it",
                "Drawing is declared in Package.swift but has no threshold",
            ),
        ),
        extra_state=package_tests(
            rename_lines({**EVERY_MODULE_COVERED, "DrawService": (100, 0)}, "DrawService", "Drawing"),
            declared=rename_modules(EVERY_MODULE, "DrawService", "Drawing"),
        ),
    ),
    Case(
        "the package tests fail when swift test fails",
        ["scripts/test-package.sh"],
        expect(status="nonzero"),
        extra_state={**package_tests(EVERY_MODULE_COVERED), "swift_test_status": 1},
    ),
    # scripts/test-package.sh exports coverage itself, over every test binary
    # the run built, and never takes SwiftPM 6.4.0-6.4.3's report of the last
    # one (#223).
    Case(
        "the package tests export coverage from the one combined test binary of SwiftPM's native build",
        ["scripts/test-package.sh"],
        all_of(expect(status="zero", contains=("Coverage gate passed",)), exported(["ChronoTarotKitPackageTests"])),
        extra_state=package_tests(EVERY_MODULE_COVERED),
    ),
    Case(
        "the package tests export coverage from every test binary when each test target has its own (#223)",
        ["scripts/test-package.sh"],
        all_of(
            expect(status="zero", contains=("Coverage gate passed", "Widgets ")),
            lacks("Widgets has a 95% threshold and is missing"),
            exported(EVERY_TEST_TARGET),
        ),
        extra_state=per_target(),
    ),
    Case(
        "the package tests leave out a test bundle an earlier build left for a test target since removed",
        ["scripts/test-package.sh"],
        all_of(expect(status="zero", contains=("Coverage gate passed",)), exported(EVERY_TEST_TARGET)),
        extra_state=per_target({"stale_bundles": ["RetiredTests"]}),
    ),
    Case(
        "the package tests fail when a test target's binary is missing",
        ["scripts/test-package.sh"],
        all_of(expect(status="nonzero", contains=("no test binary", "WidgetsTests")), exported([])),
        # SwiftPM's own report is whole here, so only a script that checks the binaries fails.
        extra_state=per_target(
            {"missing_bundles": ["WidgetsTests"], "codecov": codecov(PACKAGE_SOURCES, EVERY_MODULE_COVERED)}
        ),
    ),
    Case(
        "the package tests fail when the run built no test binary at all",
        ["scripts/test-package.sh"],
        all_of(expect(status="nonzero", contains=("no test binary", "ChronoTarotKitPackageTests")), exported([])),
        extra_state={**package_tests(EVERY_MODULE_COVERED), "layout": "none"},
    ),
    Case(
        "the package tests fail when the run wrote no coverage profile",
        ["scripts/test-package.sh"],
        all_of(expect(status="nonzero", contains=("no coverage profile", "default.profdata")), exported([])),
        extra_state={**package_tests(EVERY_MODULE_COVERED), "no_profdata": True},
    ),
    Case(
        "the package tests fail when the only coverage profile is an earlier run's",
        ["scripts/test-package.sh"],
        all_of(expect(status="nonzero", contains=("no coverage profile", "default.profdata")), exported([])),
        extra_state={**package_tests(EVERY_MODULE_COVERED), "no_profdata": True, "stale_profdata": True},
    ),
    Case(
        "watchOS 26 requested, only watchOS 27 installed",
        ["scripts/test-watch.sh", "26"],
        expect(
            status="nonzero",
            contains=("watchOS 26.2 (23S303)", "is not installed", "-downloadPlatform watchOS -buildVersion 26.2"),
            tests=0,
        ),
        runtimes=[WATCH_27_2],
    ),
    Case(
        "watchOS 27 requested, only watchOS 26 installed",
        ["scripts/test-watch.sh", "27"],
        expect(
            status="nonzero", contains=("no watchOS 27 simulator runtime", "Install the watchOS 27 runtime"), tests=0
        ),
        runtimes=[WATCH_26],
    ),
    Case(
        "watchOS 27 requested, no Series 12 device type",
        ["scripts/test-watch.sh", "27"],
        expect(status="nonzero", contains=("Apple Watch Series 12 (46mm)",), tests=0),
        runtimes=[WATCH_27_2],
        devicetypes=[SERIES_11],
    ),
    Case(
        "watchOS 27 tests run on a Series 12 on the newest watchOS 27",
        ["scripts/test-watch.sh", "27"],
        all_of(
            expect(status="zero", contains=("Xcode 27.2", "watchOS 27.2"), tests=1),
            created_on(sim(MAIN, 27), SERIES_12["identifier"], WATCH_27_2),
        ),
        runtimes=[WATCH_26, WATCH_27_2, WATCH_27_0],
    ),
    Case(
        "watchOS 26 tests run on a Series 11 on watchOS 26",
        ["scripts/test-watch.sh", "26"],
        all_of(
            expect(status="zero", tests=1),
            created_on(sim(MAIN, 26), SERIES_11["identifier"], WATCH_26),
        ),
        runtimes=[WATCH_26, WATCH_27_2],
    ),
    # S1 and S2 must hold on the smallest screen watchOS 26 runs on (owner
    # ruling on #36), so CI runs every UI test on a 40 mm simulator too, its
    # own device (#175).
    Case(
        "WATCH_SIM_SCREEN=40mm runs every UI test on its own SE 3 (40mm) simulator",
        ["scripts/test-watch.sh", "26", "--without-building"],
        all_of(
            expect(status="zero", contains=("The Double Tap UI tests ran on watchOS 26: 3 tests",), tests=1),
            created_on(sim(MAIN, 26, "40mm"), SE_3_40["identifier"], WATCH_26),
            booted_before_test(created_id(1)),
            only_tested("ChronoTarotUITests"),
            # Its own bundle, so CI keeps both screens' results.
            bundle_named("watchos26-40mm-test-without-building.xcresult"),
            # Never left booted after its one step.
            shut_down_after_test(created_id(1)),
        ),
        runtimes=[WATCH_26],
        extra_state={
            "devices": {WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID)]},
            "double_tap_tests": 3,
        },
        xctestruns=[XCTESTRUN],
        env={"WATCH_SIM_SCREEN": "40mm"},
    ),
    # Double Tap is S2's other half, and the 40 mm watches deliver it on
    # watchOS 26 as the 46 mm ones do, so a 40 mm run that ran none fails.
    Case(
        "a 40 mm run on watchOS 26 with no Double Tap UI test fails",
        ["scripts/test-watch.sh", "26", "--without-building"],
        all_of(
            expect(status="nonzero", contains=("DoubleTapUITests ran no tests on watchOS 26",), tests=1),
            shut_down_after_test(created_id(1)),
        ),
        runtimes=[WATCH_26],
        extra_state={"double_tap_tests": 0},
        xctestruns=[XCTESTRUN],
        env={"WATCH_SIM_SCREEN": "40mm"},
    ),
    Case(
        "a failed 40 mm run still shuts its simulator down, and fails",
        ["scripts/test-watch.sh", "26", "--without-building"],
        all_of(expect(status="nonzero", tests=1), shut_down_after_test(created_id(1))),
        runtimes=[WATCH_26],
        extra_state={"xcodebuild_status": 65},
        xctestruns=[XCTESTRUN],
        env={"WATCH_SIM_SCREEN": "40mm"},
    ),
    Case(
        "a 40 mm simulator that fails to boot is still shut down, and the run fails",
        ["scripts/test-watch.sh", "26", "--without-building"],
        all_of(
            expect(status="nonzero", contains=("did not finish booting",), tests=0),
            tried_to_shut_down(created_id(1)),
        ),
        runtimes=[WATCH_26],
        extra_state={"bootstatus_status": 1},
        xctestruns=[XCTESTRUN],
        env={"WATCH_SIM_SCREEN": "40mm"},
    ),
    Case(
        "a shutdown that fails after a passing 40 mm run is reported, and the run still passes",
        ["scripts/test-watch.sh", "26", "--without-building"],
        all_of(
            expect(status="zero", contains=("could not shut down simulator",), tests=1),
            tried_to_shut_down(created_id(1)),
        ),
        runtimes=[WATCH_26],
        extra_state={"shutdown_status": 1},
        xctestruns=[XCTESTRUN],
        env={"WATCH_SIM_SCREEN": "40mm"},
    ),
    # clean has already shut the simulator down and deleted it, so there is
    # nothing left to shut down or to warn about (#185).
    Case(
        "a 40 mm run that ends with clean does not warn that its simulator could not be shut down",
        ["scripts/watch-sim.sh", "--os", "26", "test-without-building", "clean"],
        all_of(
            expect(status="zero", contains=(f"Deleted simulator {sim(MAIN, 26, '40mm')}",), tests=1),
            lacks("could not shut down simulator"),
            deleted([created_id(1)], shut_down=[created_id(1)]),
        ),
        runtimes=[WATCH_26],
        xctestruns=[XCTESTRUN],
        env={"WATCH_SIM_SCREEN": "40mm"},
    ),
    Case(
        "a shutdown that fails is still reported when clean ran before the 40 mm simulator booted",
        ["scripts/watch-sim.sh", "--os", "26", "clean", "build-for-testing", "test-without-building"],
        all_of(
            expect(status="zero", contains=("could not shut down simulator",), tests=1),
            tried_to_shut_down(created_id(1)),
        ),
        runtimes=[WATCH_26],
        extra_state={"shutdown_status": 1},
        env={"WATCH_SIM_SCREEN": "40mm"},
    ),
    Case(
        "a 40 mm launch shuts its simulator down as the script exits",
        ["scripts/watch-sim.sh", "--os", "26", "launch"],
        all_of(expect(status="zero", tests=0), tried_to_shut_down(created_id(1))),
        runtimes=[WATCH_26],
        built_app=True,
        env={"WATCH_SIM_SCREEN": "40mm"},
    ),
    # Only the 40 mm simulator is shut down as the script exits (#185).
    Case(
        "a 46 mm run leaves its simulator booted",
        ["scripts/test-watch.sh", "26", "--without-building"],
        all_of(expect(status="zero", tests=1), booted_before_test(created_id(1)), never_shut_down),
        runtimes=[WATCH_26],
        xctestruns=[XCTESTRUN],
    ),
    Case(
        "WATCH_SIM_DEVICE_NAME with WATCH_SIM_SCREEN=40mm stops before any simctl call",
        ["scripts/watch-sim.sh", "--os", "26", "test-without-building"],
        all_of(
            expect(status="nonzero", contains=("WATCH_SIM_DEVICE_NAME and WATCH_SIM_SCREEN=40mm",), tests=0),
            one_error,
            ran_no_simctl,
        ),
        runtimes=[WATCH_26],
        xctestruns=[XCTESTRUN],
        env={"WATCH_SIM_SCREEN": "40mm", "WATCH_SIM_DEVICE_NAME": "ChronoTarot Watch custom"},
    ),
    Case(
        "the 46 mm screen still runs every UI test",
        ["scripts/test-watch.sh", "26", "--without-building"],
        all_of(
            expect(status="zero", tests=1),
            only_tested("ChronoTarotUITests"),
            bundle_named("watchos26-test-without-building.xcresult"),
        ),
        runtimes=[WATCH_26],
        extra_state={"devices": {WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID)]}},
        xctestruns=[XCTESTRUN],
    ),
    *(
        Case(
            f"WATCH_SIM_SCREEN=40mm refuses {step}, which runs on the 46 mm screen",
            ["scripts/watch-sim.sh", "--os", "26", step],
            all_of(
                expect(status="nonzero", contains=(f"; {step} runs on the 46 mm screen",), tests=0),
                one_error,
                ran_no_simctl,
            ),
            runtimes=[WATCH_26],
            env={"WATCH_SIM_SCREEN": "40mm"},
        )
        for step in ("test", "package-tests")
    ),
    Case(
        "WATCH_SIM_SCREEN=40mm on watchOS 27 is an SE 3 (40mm) too",
        ["scripts/watch-sim.sh", "--os", "27", "device"],
        all_of(
            expect(status="zero", contains=(sim(MAIN, 27, "40mm"),)),
            created_only(sim(MAIN, 27, "40mm"), SE_3_40["identifier"], WATCH_27_2),
        ),
        runtimes=[WATCH_27_2],
        env={"WATCH_SIM_SCREEN": "40mm"},
    ),
    *(
        Case(
            f"WATCH_SIM_SCREEN={value!r} stops the script before any simctl call",
            ["scripts/watch-sim.sh", "--os", "26", "test"],
            all_of(
                expect(status="nonzero", contains=(f"WATCH_SIM_SCREEN is '{value}'",), tests=0),
                one_error,
                ran_no_simctl,
            ),
            runtimes=[WATCH_26],
            env={"WATCH_SIM_SCREEN": value},
        )
        for value in ("41mm", "", "40MM")
    ),
    Case(
        "clean deletes this checkout's 40mm simulators with its 46mm ones",
        ["scripts/watch-sim.sh", "clean"],
        all_of(
            expect(
                status="zero",
                contains=(
                    f"Deleted simulator {sim(MAIN, 26)}",
                    f"Deleted simulator {sim(MAIN, 26, '40mm')}",
                    f"Deleted simulator {sim(MAIN, 27, '40mm')}",
                ),
                tests=0,
            ),
            deleted([PINNED_26_ID, SMALL_26_ID, SMALL_27_ID], shut_down=[SMALL_26_ID]),
        ),
        runtimes=[WATCH_26, WATCH_27_2],
        extra_state={
            "devices": {
                WATCH_26["identifier"]: [
                    simulator(sim(MAIN, 26), PINNED_26_ID),
                    simulator(sim(MAIN, 26, "40mm"), SMALL_26_ID, "Booted"),
                    simulator(sim("lane-a", 26, "40mm"), LANE_A_26_ID),
                ],
                WATCH_27_2["identifier"]: [simulator(sim(MAIN, 27, "40mm"), SMALL_27_ID)],
            }
        },
    ),
    Case(
        "the watchOS 26 simulator has finished booting before xcodebuild test starts",
        ["scripts/test-watch.sh", "26"],
        all_of(expect(status="zero", tests=1), booted_before_test(created_id(1))),
        runtimes=[WATCH_26, WATCH_27_2],
    ),
    Case(
        "the watchOS 27 simulator has finished booting before xcodebuild test starts",
        ["scripts/test-watch.sh", "27"],
        all_of(expect(status="zero", tests=1), booted_before_test(created_id(1))),
        runtimes=[WATCH_27_2],
    ),
    Case(
        "an existing simulator is reused, and booted before the tests run on it",
        ["scripts/test-watch.sh", "26"],
        all_of(
            expect(status="zero", tests=1),
            created_nothing,
            booted_before_test(PINNED_26_ID),
            tested_on(f"platform=watchOS Simulator,id={PINNED_26_ID}"),
        ),
        runtimes=[WATCH_26],
        extra_state={"devices": {WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID)]}},
    ),
    # A Mac that had this checkout's simulator on another runtime before the pin
    # has two simulators of that name. Addressed by name, simctl could boot one and
    # xcodebuild the other, which brings back the #85 race (#89).
    Case(
        "a same-named simulator on another watchOS 26 runtime is never booted or tested on",
        ["scripts/test-watch.sh", "26"],
        all_of(
            expect(status="zero", tests=1),
            created_nothing,
            booted_before_test(PINNED_26_ID),
            tested_on(f"platform=watchOS Simulator,id={PINNED_26_ID}"),
        ),
        runtimes=[WATCH_26_5, WATCH_26],
        extra_state={
            "devices": {
                WATCH_26_5["identifier"]: [simulator(sim(MAIN, 26), STALE_26_ID)],
                WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID)],
            }
        },
    ),
    # A simulator whose id cannot be told apart, because simctl lists a second
    # UUID-valued field or none, must stop the script. Treating it as missing
    # would create another simulator of the same name on every run (#102).
    Case(
        "a same-named simulator with two UUID-valued fields stops the script instead of creating a duplicate",
        ["scripts/test-watch.sh", "26"],
        all_of(
            expect(status="nonzero", contains=(sim(MAIN, 26), "2 UUID-valued fields"), tests=0),
            created_nothing,
        ),
        runtimes=[WATCH_26],
        extra_state={
            "devices": {WATCH_26["identifier"]: [{**simulator(sim(MAIN, 26), PINNED_26_ID), "pairedId": STALE_26_ID}]}
        },
    ),
    Case(
        "a same-named simulator with no UUID-valued field stops the script instead of creating a duplicate",
        ["scripts/watch-sim.sh", "--os", "26", "device"],
        all_of(
            expect(status="nonzero", contains=(sim(MAIN, 26), "0 UUID-valued fields"), tests=0),
            created_nothing,
        ),
        runtimes=[WATCH_26],
        extra_state={"devices": {WATCH_26["identifier"]: [simulator(sim(MAIN, 26), "not-a-uuid")]}},
    ),
    Case(
        "with only a same-named simulator on another runtime, one is created on the pinned runtime and used",
        ["scripts/test-watch.sh", "26", "--without-building"],
        all_of(
            expect(status="zero", tests=1),
            created_on(sim(MAIN, 26), SERIES_11["identifier"], WATCH_26),
            booted_before_test(created_id(1)),
        ),
        runtimes=[WATCH_26_5, WATCH_26],
        extra_state={"devices": {WATCH_26_5["identifier"]: [simulator(sim(MAIN, 26), STALE_26_ID)]}},
        xctestruns=[XCTESTRUN],
    ),
    # Two gates running at once from two checkouts of one Mac shared the one
    # simulator, and one run's install, launch or teardown killed the other's
    # UI test with "signal kill" (#110). Each checkout now has its own, named
    # for its directory and a hash of its path, the main checkout too (#114).
    Case(
        "the main checkout tests on its own simulator, and no worktree's, nor the one named as before #114",
        ["scripts/test-watch.sh", "26"],
        all_of(
            expect(status="zero", tests=1),
            created_nothing,
            booted_before_test(PINNED_26_ID),
            tested_on(f"platform=watchOS Simulator,id={PINNED_26_ID}"),
        ),
        runtimes=[WATCH_26, WATCH_27_2],
        extra_state=EVERY_CHECKOUT,
    ),
    Case(
        "a linked worktree tests on a simulator of its own, named for its directory and path, not as before #114",
        ["scripts/test-watch.sh", "26"],
        all_of(
            expect(status="zero", contains=(sim("lane-c", 26),), tests=1),
            created_on(sim("lane-c", 26), SERIES_11["identifier"], WATCH_26),
            booted_before_test(created_id(1)),
        ),
        runtimes=[WATCH_26, WATCH_27_2],
        extra_state=EVERY_CHECKOUT,
        worktree="lane-c",
    ),
    Case(
        "a linked worktree reuses its own simulator and no other checkout's",
        ["scripts/test-watch.sh", "27"],
        all_of(
            expect(status="zero", tests=1),
            created_nothing,
            booted_before_test(LANE_B_27_ID),
            tested_on(f"platform=watchOS Simulator,id={LANE_B_27_ID}"),
        ),
        runtimes=[WATCH_26, WATCH_27_2],
        extra_state=EVERY_CHECKOUT,
        worktree="lane-b",
    ),
    Case(
        "WATCH_SIM_DEVICE_NAME names the simulator, in place of the worktree's name",
        ["scripts/test-watch.sh", "26"],
        all_of(
            expect(status="zero", contains=("ChronoTarot Watch run-7",), tests=1),
            created_on("ChronoTarot Watch run-7", SERIES_11["identifier"], WATCH_26),
            booted_before_test(created_id(1)),
        ),
        runtimes=[WATCH_26, WATCH_27_2],
        extra_state=EVERY_CHECKOUT,
        worktree="lane-b",
        env={"WATCH_SIM_DEVICE_NAME": "ChronoTarot Watch run-7"},
    ),
    Case(
        "WATCH_SIM_DEVICE_NAME names the simulator in the main checkout too",
        ["scripts/test-watch.sh", "27"],
        all_of(
            expect(status="zero", tests=1),
            created_on("ChronoTarot Watch run-7", SERIES_12["identifier"], WATCH_27_2),
            booted_before_test(created_id(1)),
        ),
        runtimes=[WATCH_26, WATCH_27_2],
        extra_state=EVERY_CHECKOUT,
        env={"WATCH_SIM_DEVICE_NAME": "ChronoTarot Watch run-7"},
    ),
    Case(
        "clean in a linked worktree deletes that worktree's simulators, shutting down the booted one, and no other",
        ["scripts/watch-sim.sh", "clean"],
        all_of(
            expect(
                status="zero",
                contains=(
                    f"Deleted simulator {sim('lane-b', 26)}",
                    f"Deleted simulator {sim('lane-b', 27)}",
                ),
                tests=0,
            ),
            deleted([LANE_B_26_ID, LANE_B_27_ID], shut_down=[LANE_B_26_ID]),
        ),
        runtimes=[WATCH_26, WATCH_27_2],
        extra_state=EVERY_CHECKOUT,
        worktree="lane-b",
    ),
    Case(
        "clean in the main checkout deletes its own simulators, and lists those named as before #114",
        ["scripts/watch-sim.sh", "clean"],
        all_of(
            expect(
                status="zero",
                contains=(f"Deleted simulator {sim(MAIN, 26)}", f"Deleted simulator {sim(MAIN, 27)}"),
                tests=0,
            ),
            deleted([PINNED_26_ID, DEFAULT_27_ID], shut_down=[]),
            legacy_listed(LEGACY_26_ID, LEGACY_27_ID, LEGACY_LANE_C_26_ID),
        ),
        runtimes=[WATCH_26, WATCH_27_2],
        extra_state=EVERY_CHECKOUT,
    ),
    Case(
        "clean deletes the WATCH_SIM_DEVICE_NAME simulator and no other",
        ["scripts/watch-sim.sh", "--os", "26", "clean"],
        all_of(expect(status="zero", tests=0), deleted([LANE_A_26_ID], shut_down=[LANE_A_26_ID])),
        runtimes=[WATCH_26, WATCH_27_2],
        extra_state=EVERY_CHECKOUT,
        worktree="lane-b",
        env={"WATCH_SIM_DEVICE_NAME": sim("lane-a", 26)},
    ),
    Case(
        "clean stops before deleting anything when one of this checkout's simulators has an unclear id",
        ["scripts/watch-sim.sh", "clean"],
        all_of(
            expect(status="nonzero", contains=(sim("lane-b", 27), "2 UUID-valued fields"), tests=0),
            deleted([], shut_down=[]),
        ),
        runtimes=[WATCH_26, WATCH_27_2],
        extra_state={
            "devices": {
                **EVERY_CHECKOUT["devices"],
                WATCH_27_2["identifier"]: [{**simulator(sim("lane-b", 27), LANE_B_27_ID), "pairedId": DEFAULT_27_ID}],
            }
        },
        worktree="lane-b",
    ),
    Case(
        "clean in a worktree that made no simulator deletes nothing, and says so",
        ["scripts/watch-sim.sh", "clean"],
        all_of(
            expect(
                status="zero",
                contains=(
                    (
                        f"No simulator named {sim('lane-c', 26)}, {sim('lane-c', 26, '40mm')}, "
                        f"{sim('lane-c', 27)} or {sim('lane-c', 27, '40mm')}"
                    ),
                ),
                tests=0,
            ),
            deleted([], shut_down=[]),
            legacy_listed(LEGACY_26_ID, LEGACY_27_ID, LEGACY_LANE_C_26_ID),
        ),
        runtimes=[WATCH_26, WATCH_27_2],
        extra_state=EVERY_CHECKOUT,
        worktree="lane-c",
    ),
    # Names are unique per checkout path, not per directory name: two
    # worktrees named lane, or two clones, never share a simulator (#114).
    Case(
        "a worktree never takes the simulator of a worktree of the same directory name at another path",
        ["scripts/watch-sim.sh", "--os", "26", "device"],
        all_of(
            expect(status="zero", contains=(sim("a/lane", 26),)),
            created_only(sim("a/lane", 26), SERIES_11["identifier"], WATCH_26),
        ),
        runtimes=[WATCH_26],
        extra_state={
            "devices": {
                WATCH_26["identifier"]: [
                    simulator(sim("b/lane", 26), ELSEWHERE_26_ID),
                    simulator("ChronoTarot Watch 26 (lane)", LEGACY_LANE_C_26_ID),
                ]
            }
        },
        worktree="a/lane",
    ),
    Case(
        "a main checkout never takes the simulator of another clone, nor the unhashed default",
        ["scripts/watch-sim.sh", "--os", "26", "device"],
        all_of(
            expect(status="zero", contains=(sim(MAIN, 26),)),
            created_only(sim(MAIN, 26), SERIES_11["identifier"], WATCH_26),
        ),
        runtimes=[WATCH_26],
        extra_state={
            "devices": {
                WATCH_26["identifier"]: [
                    simulator(sim(f"elsewhere/{MAIN}", 26), ELSEWHERE_26_ID),
                    simulator("ChronoTarot Watch 26", LEGACY_26_ID),
                ]
            }
        },
    ),
    Case(
        "the name is stable: a second run in the same checkout, its own process, reuses the simulator the first made",
        ["scripts/watch-sim.sh", "--os", "26", "device"],
        all_of(
            expect(status="zero", contains=(f"Simulator ready: {sim(MAIN, 26)}",)),
            lacks("Created simulator"),
            created_only(sim(MAIN, 26), SERIES_11["identifier"], WATCH_26),
        ),
        runtimes=[WATCH_26],
        before=[["scripts/watch-sim.sh", "--os", "26", "device"]],
    ),
    # One checkout reached through another spelling of its path is still one
    # checkout: macOS's filesystem ignores letter case, and the data volume's
    # firmlink gives every path a second spelling. pwd -P keeps the spelling it
    # was given, so the name comes from the canonical path (#140).
    *[
        Case(
            f"a checkout reached through its path spelled {how} keeps its own simulator",
            ["scripts/watch-sim.sh", "--os", "26", "device"],
            all_of(expect(status="zero", contains=(f"Simulator ready: {sim(MAIN, 26)}",)), created_nothing),
            runtimes=[WATCH_26],
            extra_state={"devices": {WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID)]}},
            spelling=spelling,
        )
        for how, spelling in (("in capitals", "case"), ("through /System/Volumes/Data", "firmlink"))
    ],
    Case(
        "clean in a checkout reached through its path in capitals deletes its own simulators",
        ["scripts/watch-sim.sh", "clean"],
        all_of(expect(status="zero", tests=0), deleted([PINNED_26_ID, DEFAULT_27_ID], shut_down=[])),
        runtimes=[WATCH_26, WATCH_27_2],
        extra_state=EVERY_CHECKOUT,
        spelling="case",
    ),
    # clean deletes only watchOS simulators: a same-named iPhone simulator,
    # which watch-sim.sh never makes, is never its to delete (#114).
    Case(
        "clean never deletes a simulator on a runtime other than watchOS, even one of this checkout's names",
        ["scripts/watch-sim.sh", "clean"],
        all_of(expect(status="zero", tests=0), deleted([PINNED_26_ID], shut_down=[]), legacy_listed()),
        runtimes=[WATCH_26, IOS_26],
        extra_state={
            "devices": {
                WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID)],
                IOS_26["identifier"]: [
                    simulator(sim(MAIN, 26), IOS_ID, "Booted"),
                    simulator("ChronoTarot Watch 26", IOS_LEGACY_ID),
                ],
            }
        },
    ),
    Case(
        "clean never deletes an iPhone simulator of the WATCH_SIM_DEVICE_NAME name",
        ["scripts/watch-sim.sh", "clean"],
        all_of(expect(status="zero", tests=0), deleted([LANE_A_26_ID], shut_down=[])),
        runtimes=[WATCH_26, IOS_26],
        extra_state={
            "devices": {
                WATCH_26["identifier"]: [simulator("ChronoTarot Watch run-7", LANE_A_26_ID)],
                IOS_26["identifier"]: [simulator("ChronoTarot Watch run-7", IOS_ID)],
            }
        },
        env={"WATCH_SIM_DEVICE_NAME": "ChronoTarot Watch run-7"},
    ),
    *[
        Case(
            f"a WATCH_SIM_DEVICE_NAME without the ChronoTarot prefix stops {step} before any simctl command",
            ["scripts/watch-sim.sh", "--os", "26", step],
            all_of(
                expect(status="nonzero", contains=("WATCH_SIM_DEVICE_NAME", "'ChronoTarot Watch '"), tests=0),
                ran_no_simctl,
                created_nothing,
                deleted([], shut_down=[]),
            ),
            runtimes=[WATCH_26, IOS_26],
            extra_state={
                "devices": {
                    WATCH_26["identifier"]: [simulator("Apple Watch Series 11 (46mm)", LANE_A_26_ID, "Booted")],
                    IOS_26["identifier"]: [simulator("Apple Watch Series 11 (46mm)", IOS_ID, "Booted")],
                }
            },
            env={"WATCH_SIM_DEVICE_NAME": "Apple Watch Series 11 (46mm)"},
        )
        for step in ("device", "test", "clean")
    ],
    # A simulator named as before #114 may still be in use by a checkout that
    # runs an older copy of this script, so no name of that form is this
    # checkout's to create, test on or delete (#140).
    *[
        Case(
            f"a WATCH_SIM_DEVICE_NAME named as before #114, {name!r}, stops {step} before any simctl command",
            ["scripts/watch-sim.sh", "--os", "26", step],
            all_of(
                expect(status="nonzero", contains=("WATCH_SIM_DEVICE_NAME", f"'{name}'", "before #114"), tests=0),
                one_error,
                ran_no_simctl,
                created_nothing,
                deleted([], shut_down=[]),
            ),
            runtimes=[WATCH_26, WATCH_27_2],
            extra_state=EVERY_CHECKOUT,
            env={"WATCH_SIM_DEVICE_NAME": name},
        )
        for name in ("ChronoTarot Watch 26", "ChronoTarot Watch 27", "ChronoTarot Watch 26 (lane-c)")
        for step in ("device", "clean")
    ],
    # A missing state used to leave an empty field, which bash's read folds
    # away with the tab around it, so the name was read as the state (#140).
    Case(
        "clean stops before deleting anything when simctl lists a device with no state",
        ["scripts/watch-sim.sh", "clean"],
        all_of(
            expect(status="nonzero", contains=("'xcrun simctl list -j devices'", '"state"'), tests=0),
            one_error,
            lacks("Traceback"),
            deleted([], shut_down=[]),
        ),
        runtimes=[WATCH_26, WATCH_27_2],
        extra_state={
            "devices": {
                WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID)],
                WATCH_27_2["identifier"]: [
                    {key: value for key, value in simulator(sim(MAIN, 27), DEFAULT_27_ID).items() if key != "state"}
                ],
            }
        },
    ),
    Case(
        "clean reads an empty state as a state, and the name as the name",
        ["scripts/watch-sim.sh", "clean"],
        all_of(
            expect(status="zero", contains=(f"Deleted simulator {sim(MAIN, 27)} ({DEFAULT_27_ID})",), tests=0),
            deleted([DEFAULT_27_ID], shut_down=[DEFAULT_27_ID]),
        ),
        runtimes=[WATCH_27_2],
        extra_state={"devices": {WATCH_27_2["identifier"]: [simulator(sim(MAIN, 27), DEFAULT_27_ID, "")]}},
    ),
    # The strict shapes hold watchOS entries only: watch-sim.sh reads nothing
    # else, so an odd entry on an iOS runtime in a future simctl must not stop
    # device or clean, while the same fault on a watchOS one still does (#156).
    *[
        Case(
            f"device reads its watchOS runtime beside an iOS runtime {how}",
            ["scripts/watch-sim.sh", "--os", "26", "device"],
            all_of(
                expect(status="zero", contains=(f"Simulator ready: {sim(MAIN, 26)}",)),
                created_only(sim(MAIN, 26), SERIES_11["identifier"], WATCH_26),
            ),
            runtimes=[odd, WATCH_26],
        )
        for how, odd in (
            ("with no version", {key: value for key, value in IOS_26.items() if key != "version"}),
            ("with a version that is not dotted numbers", {**IOS_26, "version": "26.x"}),
            ("with no identifier", {key: value for key, value in IOS_26.items() if key != "identifier"}),
        )
    ],
    Case(
        "a misshapen watchOS runtime after a malformed iOS one still stops device, named by its own index",
        ["scripts/watch-sim.sh", "--os", "26", "device"],
        all_of(
            expect(
                status="nonzero",
                contains=("'xcrun simctl list -j runtimes'", """["runtimes"][1]["version"] is '26.x'"""),
                tests=0,
            ),
            one_error,
            lacks("Traceback"),
            created_nothing,
        ),
        runtimes=[{**IOS_26, "version": "26.x"}, {**WATCH_26, "version": "26.x"}],
    ),
    Case(
        "device reads its watchOS simulators beside an iOS simulator with no name",
        ["scripts/watch-sim.sh", "--os", "26", "device"],
        all_of(expect(status="zero", contains=(f"Simulator ready: {sim(MAIN, 26)}",)), created_nothing),
        runtimes=[IOS_26, WATCH_26],
        extra_state={
            "devices": {
                IOS_26["identifier"]: [{"state": "Shutdown", "id": IOS_ID}],
                WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID)],
            }
        },
    ),
    Case(
        "clean deletes this checkout's simulators beside an iOS simulator with no state and no name",
        ["scripts/watch-sim.sh", "clean"],
        all_of(
            expect(status="zero", contains=(f"Deleted simulator {sim(MAIN, 26)} ({PINNED_26_ID})",), tests=0),
            deleted([PINNED_26_ID], shut_down=[]),
        ),
        runtimes=[IOS_26, WATCH_26],
        extra_state={
            "devices": {
                IOS_26["identifier"]: [{"id": IOS_ID}],
                WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID)],
            }
        },
    ),
    Case(
        "clean beside an iOS runtime whose devices are not a list still deletes this checkout's simulators",
        ["scripts/watch-sim.sh", "clean"],
        all_of(expect(status="zero", tests=0), deleted([PINNED_26_ID], shut_down=[])),
        runtimes=[IOS_26, WATCH_26],
        extra_state={
            "devices": {WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID)]},
            "raw_output": {
                "list -j devices": json.dumps(
                    {
                        "devices": {
                            IOS_26["identifier"]: {"unexpected": True},
                            WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID)],
                        }
                    }
                )
            },
        },
    ),
    # A name is one line of clean's listing, its fields split by 0x1F. A name
    # holding a newline and 0x1F would add a line of its own choosing, naming
    # any simulator's id as this checkout's, so no name this script uses may
    # hold a control character (#156).
    Case(
        "a WATCH_SIM_DEVICE_NAME holding a newline and 0x1F stops clean before any simctl command",
        ["scripts/watch-sim.sh", "clean"],
        all_of(
            expect(status="nonzero", contains=("WATCH_SIM_DEVICE_NAME", "control character"), tests=0),
            one_error,
            ran_no_simctl,
            deleted([], shut_down=[]),
        ),
        runtimes=[WATCH_26],
        extra_state={
            "devices": {
                WATCH_26["identifier"]: [
                    simulator(f"ChronoTarot Watch x\nown\x1f{ELSEWHERE_26_ID}\x1fShutdown\x1fvictim", LANE_A_26_ID),
                    simulator("Another checkout's simulator", ELSEWHERE_26_ID),
                ]
            }
        },
        env={"WATCH_SIM_DEVICE_NAME": f"ChronoTarot Watch x\nown\x1f{ELSEWHERE_26_ID}\x1fShutdown\x1fvictim"},
    ),
    Case(
        "a checkout whose directory name holds 0x1F stops device before any simctl command",
        ["scripts/watch-sim.sh", "--os", "26", "device"],
        all_of(
            expect(status="nonzero", contains=("directory name", "control character"), tests=0),
            one_error,
            ran_no_simctl,
            created_nothing,
        ),
        runtimes=[WATCH_26],
        worktree="lane\x1fd",
    ),
    Case(
        "short of disk, the build says clean would also delete this checkout's simulators",
        ["scripts/watch-sim.sh", "build-for-testing"],
        expect(status="nonzero", contains=("not enough free disk", "clean", "this checkout's simulators"), tests=0),
        env={"WATCH_SIM_MIN_FREE_MB": "999999999"},
    ),
    # The gate's watch tests leave the 46 mm simulator booted, and the memory it
    # held once stopped the StoreKit step that came next.
    Case(
        "short of memory, a step shuts down the simulator an earlier step left booted, and boots it again to test",
        ["scripts/test-watch.sh", "26", "--store-tests"],
        all_of(
            expect(
                status="zero", contains=(f"Shut down simulator {sim(MAIN, 26)}", "available memory 4000 MB"), tests=1
            ),
            shut_down_only(PINNED_26_ID),
            booted_before_test(PINNED_26_ID),
            created_nothing,
        ),
        runtimes=[WATCH_26],
        extra_state={
            **XCODE_26,
            "executed_tests": {"StoreKitTests": 5},
            "memory_mb": 4000,
            "devices": {WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID, "Booted")]},
        },
    ),
    Case(
        "short of memory, a build shuts down this checkout's booted simulators and no other",
        ["scripts/watch-sim.sh", "--os", "26", "build-for-testing"],
        all_of(
            expect(status="zero", contains=("available memory 4300 MB",), tests=0),
            shut_down_only(SMALL_26_ID, DEFAULT_27_ID),
        ),
        runtimes=[WATCH_26],
        extra_state={
            "memory_mb": 5600,
            "devices": {
                WATCH_26["identifier"]: [
                    simulator(sim(MAIN, 26), PINNED_26_ID),
                    simulator(sim(MAIN, 26, "40mm"), SMALL_26_ID, "Booted"),
                    simulator("WW Large", ELSEWHERE_26_ID, "Booted"),
                ],
                WATCH_27_2["identifier"]: [simulator(sim(MAIN, 27), DEFAULT_27_ID, "Booted")],
            },
        },
    ),
    Case(
        "short of memory with its own simulator shut down, a step still refuses to build",
        ["scripts/test-watch.sh", "26", "--store-tests"],
        all_of(
            expect(status="nonzero", contains=("available memory 3000 MB", "not enough available memory"), tests=0),
            shut_down_only(PINNED_26_ID),
        ),
        runtimes=[WATCH_26],
        extra_state={
            **XCODE_26,
            "memory_mb": 3000,
            "devices": {WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID, "Booted")]},
        },
    ),
    Case(
        "short of memory, a simulator that will not shut down is reported, and the step refuses to build",
        ["scripts/test-watch.sh", "26", "--store-tests"],
        expect(status="nonzero", contains=("could not shut down simulator", "not enough available memory"), tests=0),
        runtimes=[WATCH_26],
        extra_state={
            **XCODE_26,
            "shutdown_status": 1,
            "memory_mb": 4000,
            "devices": {WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID, "Booted")]},
        },
    ),
    Case(
        "with memory to spare, a step uses the simulator an earlier step left booted",
        ["scripts/test-watch.sh", "26", "--store-tests"],
        all_of(expect(status="zero", tests=1), never_shut_down),
        runtimes=[WATCH_26],
        extra_state={
            **XCODE_26,
            "executed_tests": {"StoreKitTests": 5},
            "memory_mb": 6000,
            "devices": {WATCH_26["identifier"]: [simulator(sim(MAIN, 26), PINNED_26_ID, "Booted")]},
        },
    ),
    Case(
        "a simulator that fails to boot fails the script before any test runs",
        ["scripts/test-watch.sh", "26"],
        expect(status="nonzero", contains=("did not finish booting",), tests=0),
        runtimes=[WATCH_26],
        extra_state={"bootstatus_status": 149},
    ),
    # simctl bootstatus -b has no timeout of its own, and a job that times out
    # concludes as cancelled with no evidence kept (#89).
    Case(
        "a boot that never finishes fails the script, with a clear error, once the boot timeout passes",
        ["scripts/test-watch.sh", "26"],
        expect(status="nonzero", contains=("did not finish booting within 1 s",), tests=0),
        runtimes=[WATCH_26],
        extra_state={"bootstatus_hangs": True},
        env={"WATCH_SIM_BOOT_TIMEOUT_S": "1"},
    ),
    Case(
        "a boot timeout that is not a whole number of seconds is rejected before anything runs",
        ["scripts/test-watch.sh", "26"],
        expect(status="nonzero", contains=("WATCH_SIM_BOOT_TIMEOUT_S",), tests=0),
        runtimes=[WATCH_26],
        env={"WATCH_SIM_BOOT_TIMEOUT_S": "ten"},
    ),
    Case(
        "a failing watchOS 26 test run fails the script with xcodebuild's status",
        ["scripts/test-watch.sh", "26"],
        all_of(expect(status="65", tests=1), booted_before_test(created_id(1))),
        runtimes=[WATCH_26],
        extra_state={"xcodebuild_status": 65},
    ),
    Case(
        "a failing test run fails the script with xcodebuild's status",
        ["scripts/test-watch.sh", "27"],
        expect(status="65", tests=1),
        runtimes=[WATCH_27_2],
        extra_state={"xcodebuild_status": 65},
    ),
    # The package's unit tests run under xcodebuild on each simulator leg, not
    # only with swift test on the Mac host (#73). The fake xcodebuild runs the
    # targets the real scheme lists, so these fail if the scheme drops them.
    Case(
        "a failing package unit test fails the watchOS 27 leg",
        ["scripts/test-watch.sh", "27"],
        expect(status="65", contains=("recorded an issue in TarotCoreTests", "TEST FAILED"), tests=1),
        runtimes=[WATCH_27_2],
        extra_state={"failing_target": "TarotCoreTests"},
    ),
    # On watchOS 26 the package tests build with Xcode 26 on macos-26 and run
    # there: Swift Testing bundles built by Xcode 27.2 do not load under Xcode
    # 26.6 (ADR-0017). The app and the UI test keep ADR-0013's split.
    Case(
        "a failing package unit test fails the watchOS 26 package tests",
        ["scripts/test-watch.sh", "26", "--package-tests"],
        expect(status="65", contains=("recorded an issue in AppShellTests", "TEST FAILED"), tests=1),
        runtimes=[WATCH_26],
        extra_state={**XCODE_26, "failing_target": "AppShellTests"},
    ),
    Case(
        "the watchOS 26 package tests build with Xcode 26 from the package scheme and run every package target",
        ["scripts/test-watch.sh", "26", "--package-tests"],
        all_of(
            expect(status="zero", contains=("Xcode 26.6", f"run {len(PACKAGE_TEST_TARGETS)} test targets"), tests=1),
            built_package_tests_then_ran_them(created_id(1)),
            booted_before_test(created_id(1)),
            ran_targets(PACKAGE_TEST_TARGETS),
            created_on(sim(MAIN, 26), SERIES_11["identifier"], WATCH_26),
        ),
        runtimes=[WATCH_26_5, WATCH_26],
        extra_state=XCODE_26,
    ),
    Case(
        "the watchOS 26 package tests refuse to build with an Xcode other than 26",
        ["scripts/test-watch.sh", "26", "--package-tests"],
        all_of(
            expect(status="nonzero", contains=("with Xcode 26", "Xcode 27.2", "ADR-0017"), tests=0),
            lambda result: [f"built {builds(result)}"] if builds(result) else [],
        ),
        runtimes=[WATCH_26],
        extra_state={"xcode_version": "Xcode 27.2"},
    ),
    Case(
        "the watchOS 26 package tests fail, before testing, when the .xctestrun file leaves out a package target",
        ["scripts/test-watch.sh", "26", "--package-tests"],
        expect(status="nonzero", contains=("leave out DrawServiceTests",), tests=0),
        runtimes=[WATCH_26],
        extra_state={
            **XCODE_26,
            "package_xctestrun_targets": [name for name in PACKAGE_TEST_TARGETS if name != "DrawServiceTests"],
        },
    ),
    Case(
        "a failed build of the watchOS 26 package tests fails the script",
        ["scripts/test-watch.sh", "26", "--package-tests"],
        expect(status="65", tests=0),
        runtimes=[WATCH_26],
        extra_state={**XCODE_26, "xcodebuild_status": 65},
    ),
    Case(
        "the watchOS 26 split runs only the UI test, never the package bundles Xcode 27.2 built",
        ["scripts/test-watch.sh", "26", "--without-building"],
        all_of(expect(status="zero", tests=1), ran_targets(["ChronoTarotUITests"])),
        runtimes=[WATCH_26],
        extra_state={"failing_target": "AppShellTests"},
        xctestruns=[XCTESTRUN],
    ),
    Case(
        "a failing UI test fails the watchOS 26 split",
        ["scripts/test-watch.sh", "26", "--without-building"],
        expect(status="65", contains=("recorded an issue in ChronoTarotUITests",), tests=1),
        runtimes=[WATCH_26],
        extra_state={"failing_target": "ChronoTarotUITests"},
        xctestruns=[XCTESTRUN],
    ),
    Case(
        "the watchOS 27 leg runs the UI tests and every package test target",
        ["scripts/test-watch.sh", "27"],
        all_of(
            expect(
                status="zero",
                contains=(
                    (
                        f"Every test target ran at least one test: {len(SCHEME_TARGETS)} test targets, "
                        f"{len(SCHEME_TARGETS)} tests"
                    ),
                ),
                tests=1,
            ),
            ran_targets(SCHEME_TARGETS),
        ),
        runtimes=[WATCH_27_2],
    ),
    # The watchOS 27.2 simulator accepts a Double Tap and delivers it to no
    # shortcut (#30: runs 48917277196 and 48919891663), so the Double Tap UI
    # tests run on the watchOS 26 leg only, and that leg fails without them.
    Case(
        "the watchOS 27 leg leaves out the Double Tap UI tests, whose gesture its runtime does not deliver",
        ["scripts/test-watch.sh", "27"],
        all_of(expect(status="zero", tests=1), double_tap_left_out(left_out=True), lacks("Double Tap UI tests ran")),
        runtimes=[WATCH_27_2],
    ),
    # CI's watchOS 27 leg runs as the watchOS 26 leg does, in a build job and
    # a test job, with Xcode 27.2 in both (ADR-0023).
    Case(
        "the watchOS 27 split runs only the UI tests, less the Double Tap UI tests",
        ["scripts/test-watch.sh", "27", "--without-building"],
        all_of(
            expect(status="zero", tests=1),
            ran_built_products(XCTESTRUN),
            ran_targets(["ChronoTarotUITests"]),
            double_tap_left_out(left_out=True),
            lacks("Double Tap UI tests ran"),
        ),
        runtimes=[WATCH_27_2],
        xctestruns=[XCTESTRUN],
    ),
    Case(
        "a failing UI test fails the watchOS 27 split",
        ["scripts/test-watch.sh", "27", "--without-building"],
        expect(status="65", contains=("recorded an issue in ChronoTarotUITests",), tests=1),
        runtimes=[WATCH_27_2],
        extra_state={"failing_target": "ChronoTarotUITests"},
        xctestruns=[XCTESTRUN],
    ),
    Case(
        "the watchOS 27 package tests build with Xcode 27 from the package scheme and run every package target",
        ["scripts/test-watch.sh", "27", "--package-tests"],
        all_of(
            expect(status="zero", contains=("Xcode 27.2", f"run {len(PACKAGE_TEST_TARGETS)} test targets"), tests=1),
            built_package_tests_then_ran_them(created_id(1)),
            booted_before_test(created_id(1)),
            ran_targets(PACKAGE_TEST_TARGETS),
        ),
        runtimes=[WATCH_27_2],
    ),
    Case(
        "a failing package unit test fails the watchOS 27 package tests",
        ["scripts/test-watch.sh", "27", "--package-tests"],
        expect(status="65", contains=("recorded an issue in TarotCoreTests", "TEST FAILED"), tests=1),
        runtimes=[WATCH_27_2],
        extra_state={"failing_target": "TarotCoreTests"},
    ),
    Case(
        "the watchOS 27 package tests refuse to build with an Xcode other than 27",
        ["scripts/test-watch.sh", "27", "--package-tests"],
        all_of(
            expect(status="nonzero", contains=("with Xcode 27", "Xcode 26.6", "ADR-0017"), tests=0),
            lambda result: [f"built {builds(result)}"] if builds(result) else [],
        ),
        runtimes=[WATCH_27_2],
        extra_state=XCODE_26,
    ),
    Case(
        "the watchOS 26 split runs the Double Tap UI tests and says so",
        ["scripts/test-watch.sh", "26", "--without-building"],
        all_of(
            expect(status="zero", contains=("The Double Tap UI tests ran on watchOS 26: 3 tests",), tests=1),
            double_tap_left_out(left_out=False),
        ),
        runtimes=[WATCH_26],
        extra_state={"double_tap_tests": 3},
        xctestruns=[XCTESTRUN],
    ),
    Case(
        "a watchOS 26 split that runs no Double Tap UI test fails, since no other leg runs them",
        ["scripts/test-watch.sh", "26", "--without-building"],
        expect(status="nonzero", contains=("DoubleTapUITests ran no tests on watchOS 26",), tests=1),
        runtimes=[WATCH_26],
        extra_state={"double_tap_tests": 0},
        xctestruns=[XCTESTRUN],
    ),
    Case(
        "a local watchOS 26 run that runs no Double Tap UI test fails too",
        ["scripts/test-watch.sh", "26"],
        all_of(
            expect(status="nonzero", contains=("DoubleTapUITests ran no tests on watchOS 26",), tests=1),
            double_tap_left_out(left_out=False),
        ),
        runtimes=[WATCH_26],
        extra_state={"double_tap_tests": 0},
    ),
    Case(
        "a watchOS 26 run whose every Double Tap UI test was skipped fails, since skipped is not run",
        ["scripts/test-watch.sh", "26", "--without-building"],
        expect(status="nonzero", contains=("DoubleTapUITests ran no tests on watchOS 26",), tests=1),
        runtimes=[WATCH_26],
        extra_state={"double_tap_tests": 0, "double_tap_skipped": 3},
        xctestruns=[XCTESTRUN],
    ),
    Case(
        "a watchOS 26 run counts only the DoubleTapUITests suite, not one whose name merely contains it",
        ["scripts/test-watch.sh", "26", "--without-building"],
        expect(status="nonzero", contains=("DoubleTapUITests ran no tests on watchOS 26",), tests=1),
        runtimes=[WATCH_26],
        extra_state={"double_tap_tests": 3, "double_tap_suite": "DoubleTapUITestsX"},
        xctestruns=[XCTESTRUN],
    ),
    # The StoreKit tests run in a host app of their own, built with the watchOS
    # 26 leg's own Xcode, as the package tests are (docs/adr/0036, ADR-0017).
    Case(
        "the watchOS 26 StoreKit tests build with Xcode 26 and run from their own scheme",
        ["scripts/test-watch.sh", "26", "--store-tests"],
        all_of(
            expect(status="zero", contains=("Xcode 26.6", "ran at least one test: 1 test target, 5 tests"), tests=1),
            ran_store_tests(created_id(1)),
            bundle_named("PackageDerivedData/Logs/Test/watchos26-store-tests.xcresult"),
            created_on(sim(MAIN, 26), SERIES_11["identifier"], WATCH_26),
        ),
        runtimes=[WATCH_26],
        extra_state={**XCODE_26, "executed_tests": {"StoreKitTests": 5}},
    ),
    # Apple's test store does not work on the watchOS 27 simulators (#253), so
    # asking for the tests there fails with the reason, and touches nothing.
    Case(
        "the StoreKit tests refuse watchOS 27, and say why",
        ["scripts/test-watch.sh", "27", "--store-tests"],
        all_of(
            expect(status="nonzero", contains=STORE_REFUSAL, tests=0),
            lambda result: [f"built {builds(result)}"] if builds(result) else [],
            created_nothing,
        ),
        runtimes=[WATCH_27_2],
    ),
    Case(
        "watch-sim.sh refuses the StoreKit tests on watchOS 27 before it runs any step",
        ["scripts/watch-sim.sh", "--os", "27", "device", "store-tests"],
        all_of(
            expect(status="nonzero", contains=STORE_REFUSAL, tests=0),
            ran_no_simctl,
        ),
        runtimes=[WATCH_27_2],
    ),
    Case(
        "a failing StoreKit test fails the script",
        ["scripts/test-watch.sh", "26", "--store-tests"],
        expect(status="65", contains=("recorded an issue in StoreKitTests", "TEST FAILED"), tests=1),
        runtimes=[WATCH_26],
        extra_state={**XCODE_26, "failing_target": "StoreKitTests"},
    ),
    Case(
        "StoreKit tests that run no tests fail the script",
        ["scripts/test-watch.sh", "26", "--store-tests"],
        expect(status="nonzero", contains=("StoreKitTests ran no tests",), tests=1),
        runtimes=[WATCH_26],
        extra_state={**XCODE_26, "executed_tests": {"StoreKitTests": 0}},
    ),
    Case(
        "StoreKit tests that were every one disabled fail the script",
        ["scripts/test-watch.sh", "26", "--store-tests"],
        expect(status="nonzero", contains=("StoreKitTests ran no tests",), tests=1),
        runtimes=[WATCH_26],
        extra_state={**XCODE_26, "executed_tests": {"StoreKitTests": 0}, "skipped_tests": {"StoreKitTests": 5}},
    ),
    Case(
        "the watchOS 26 StoreKit tests refuse to build with an Xcode other than 26",
        ["scripts/test-watch.sh", "26", "--store-tests"],
        all_of(
            expect(status="nonzero", contains=("StoreKit tests build with Xcode 26", "Xcode 27.2"), tests=0),
            lambda result: [f"built {builds(result)}"] if builds(result) else [],
        ),
        runtimes=[WATCH_26],
        extra_state={"xcode_version": "Xcode 27.2"},
    ),
    Case(
        "the StoreKit tests refuse the 40 mm screen, which is for the UI tests",
        ["scripts/watch-sim.sh", "--os", "26", "store-tests"],
        all_of(expect(status="nonzero", contains=("store-tests runs on the 46 mm screen",), tests=0), ran_no_simctl),
        runtimes=[WATCH_26],
        extra_state=XCODE_26,
        env={"WATCH_SIM_SCREEN": "40mm"},
    ),
    # Listed is not executed: a target whose tests were all removed or disabled
    # is still named in the .xctestrun file and passes with none run (#102).
    Case(
        "a package test target that runs no tests fails the watchOS 27 leg",
        ["scripts/test-watch.sh", "27"],
        expect(status="nonzero", contains=("TarotCoreTests ran no tests",), tests=1),
        runtimes=[WATCH_27_2],
        extra_state={"executed_tests": {"TarotCoreTests": 0}},
    ),
    Case(
        "a package test target whose every test is disabled fails the watchOS 26 package tests",
        ["scripts/test-watch.sh", "26", "--package-tests"],
        expect(status="nonzero", contains=("DeckLibraryTests ran no tests",), tests=1),
        runtimes=[WATCH_26],
        extra_state={**XCODE_26, "executed_tests": {"DeckLibraryTests": 0}, "skipped_tests": {"DeckLibraryTests": 3}},
    ),
    Case(
        "a UI test target that runs no tests fails the watchOS 26 split",
        ["scripts/test-watch.sh", "26", "--without-building"],
        expect(status="nonzero", contains=("ChronoTarotUITests ran no tests",), tests=1),
        runtimes=[WATCH_26],
        extra_state={"executed_tests": {"ChronoTarotUITests": 0}, "double_tap_tests": 0},
        xctestruns=[XCTESTRUN],
    ),
    Case(
        "a second test run replaces the result bundle the first left, which xcodebuild would refuse to overwrite",
        ["scripts/watch-sim.sh", "--os", "26", "test-without-building", "test-without-building"],
        expect(status="zero", contains=("Every test target ran at least one test: 1 test target, 2 tests",), tests=2),
        runtimes=[WATCH_26],
        xctestruns=[XCTESTRUN],
    ),
    Case(
        "build-for-testing puts the UI tests and every package test target in the .xctestrun file",
        ["scripts/watch-sim.sh", "build-for-testing"],
        expect(status="zero", contains=(f"run {len(SCHEME_TARGETS)} test targets",), tests=0),
    ),
    Case(
        "build-for-testing fails when the .xctestrun file leaves out a package test target",
        ["scripts/watch-sim.sh", "build-for-testing"],
        expect(status="nonzero", contains=("leave out TarotCoreTests", "App/project.yml"), tests=0),
        extra_state={"xctestrun_targets": [name for name in SCHEME_TARGETS if name != "TarotCoreTests"]},
    ),
    Case(
        "testing without building fails, before testing, when the products leave out the UI test",
        ["scripts/test-watch.sh", "26", "--without-building"],
        expect(status="nonzero", contains=("leave out ChronoTarotUITests",), tests=0),
        runtimes=[WATCH_26],
        xctestruns=[XCTESTRUN],
        xctestrun_targets=PACKAGE_TEST_TARGETS,
    ),
    Case(
        "testing without building reads an .xctestrun file in format 2",
        ["scripts/test-watch.sh", "26", "--without-building"],
        all_of(expect(status="zero", tests=1), ran_targets(["ChronoTarotUITests"])),
        runtimes=[WATCH_26],
        xctestruns=[XCTESTRUN],
        xctestrun_configurations=True,
    ),
    Case(
        "no runtime argument",
        ["scripts/test-watch.sh"],
        expect(status="2", contains=("Usage",), tests=0),
        runtimes=[WATCH_26, WATCH_27_2],
    ),
    Case(
        "an unsupported runtime argument",
        ["scripts/test-watch.sh", "25"],
        expect(status="2", contains=("Usage",), tests=0),
        runtimes=[WATCH_26, WATCH_27_2],
    ),
    Case(
        "an unknown second argument",
        ["scripts/test-watch.sh", "26", "--no-build"],
        expect(status="2", contains=("Usage",), tests=0),
        runtimes=[WATCH_26],
        xctestruns=[XCTESTRUN],
    ),
    # The watchOS 26 leg builds on xcode-27 and tests on macos-26 (ADR-0013).
    Case(
        "build-for-testing builds for any watchOS simulator, with no runtime installed",
        ["scripts/watch-sim.sh", "build-for-testing"],
        all_of(
            expect(status="zero", contains=("Built the test products", XCTESTRUN), tests=0), built_for_any_simulator
        ),
        runtimes=[],
    ),
    Case(
        "a failed build-for-testing fails the script",
        ["scripts/watch-sim.sh", "build-for-testing"],
        expect(status="65", tests=0),
        extra_state={"xcodebuild_status": 65},
    ),
    Case(
        "a build-for-testing that leaves no .xctestrun file fails",
        ["scripts/watch-sim.sh", "build-for-testing"],
        expect(status="nonzero", contains=("no .xctestrun file",), tests=0),
        extra_state={"build_writes": []},
    ),
    Case(
        "watchOS 26 tests run from the built products on a Series 11, after the boot, without building",
        ["scripts/test-watch.sh", "26", "--without-building"],
        all_of(
            expect(status="zero", contains=("Test the built products on watchOS 26",), tests=1),
            ran_built_products(XCTESTRUN),
            created_on(sim(MAIN, 26), SERIES_11["identifier"], WATCH_26),
            booted_before_test(created_id(1)),
        ),
        runtimes=[WATCH_26],
        xctestruns=[XCTESTRUN],
    ),
    Case(
        "a failing watchOS 26 test run from the built products fails with xcodebuild's status",
        ["scripts/test-watch.sh", "26", "--without-building"],
        all_of(expect(status="65", tests=1), ran_built_products(XCTESTRUN)),
        runtimes=[WATCH_26],
        extra_state={"xcodebuild_status": 65},
        xctestruns=[XCTESTRUN],
    ),
    Case(
        "watchOS 26 tests run on the pinned 26.2 (23S303), not the newest watchOS 26",
        ["scripts/test-watch.sh", "26", "--without-building"],
        all_of(
            expect(status="zero", tests=1),
            created_on(sim(MAIN, 26), SERIES_11["identifier"], WATCH_26),
        ),
        runtimes=[WATCH_26_5, WATCH_26, WATCH_26_4],
        xctestruns=[XCTESTRUN],
    ),
    Case(
        "watchOS 26 fails, and never falls back, when the pinned build is not installed",
        ["scripts/test-watch.sh", "26", "--without-building"],
        expect(status="nonzero", contains=("watchOS 26.2 (23S303)", "is not installed"), tests=0),
        runtimes=[WATCH_26_5, WATCH_26_4],
        xctestruns=[XCTESTRUN],
    ),
    Case(
        "testing without building fails when there are no built products",
        ["scripts/test-watch.sh", "26", "--without-building"],
        expect(status="nonzero", contains=("no .xctestrun file", "build-for-testing"), tests=0),
        runtimes=[WATCH_26],
    ),
    Case(
        "testing without building fails when it cannot tell which .xctestrun file to run",
        ["scripts/test-watch.sh", "26", "--without-building"],
        expect(status="nonzero", contains=("2 .xctestrun files",), tests=0),
        runtimes=[WATCH_26],
        xctestruns=[XCTESTRUN, "ChronoTarot Watch App_watchsimulator26.5-arm64.xctestrun"],
    ),
    Case(
        "testing without building fails when no watchOS 26 runtime is installed",
        ["scripts/test-watch.sh", "26", "--without-building"],
        expect(status="nonzero", contains=("watchOS 26.2 (23S303)", "is not installed"), tests=0),
        runtimes=[WATCH_27_2],
        xctestruns=[XCTESTRUN],
    ),
    # check-all's last lines: what did not run, then the verdict, which names it (#74).
    Case(
        "check-all's verdict on macOS with watchOS 27 left out names it, after its NOT RUN line",
        ["scripts/ci/gate-verdict.sh", "macos", "26"],
        all_of(
            expect(status="zero"),
            verdict_after_not_run(
                not_run=(
                    'NOT RUN: the watch tests on watchOS 27, left out by CHECK_ALL_WATCH_OS="26". CI runs them.',
                    'NOT RUN: the archive itself (scripts/archive-guard.sh). CI runs it in the "Archive guard" job.',
                    STORE_NOT_RUN,
                ),
                verdict=("All checks that ran passed.", "the watch tests on watchOS 27", STORE_VERDICT),
            ),
        ),
    ),
    Case(
        "check-all's verdict on macOS with watchOS 26 left out names it, after its NOT RUN line",
        ["scripts/ci/gate-verdict.sh", "macos", "27"],
        verdict_after_not_run(
            not_run=(
                'NOT RUN: the watch tests on watchOS 26, left out by CHECK_ALL_WATCH_OS="27". CI runs them.',
                STORE_NOT_RUN,
            ),
            verdict=("All checks that ran passed.", "the watch tests on watchOS 26", STORE_VERDICT),
        ),
    ),
    Case(
        "check-all's verdict on macOS with both legs run names only the archive and the StoreKit tests on watchOS 27",
        ["scripts/ci/gate-verdict.sh", "macos", "26 27"],
        all_of(
            verdict_after_not_run(
                not_run=(
                    'NOT RUN: the archive itself (scripts/archive-guard.sh). CI runs it in the "Archive guard" job.',
                    STORE_NOT_RUN,
                ),
                verdict=("All checks that ran passed.", "Not run here: the archive.", STORE_VERDICT),
            ),
            lacks("the watch tests on watchOS"),
        ),
    ),
    Case(
        "check-all's verdict on Linux names everything that needs macOS, after the NOT RUN line",
        ["scripts/ci/gate-verdict.sh", "linux", "26 27"],
        verdict_after_not_run(
            not_run=(
                "NOT RUN on Linux: the package tests, the strict build and the watch tests need macOS.",
                # The verdict names the archive, so a NOT RUN line must too (#102).
                'NOT RUN: the archive itself (scripts/archive-guard.sh). CI runs it in the "Archive guard" job.',
                MACOS_JOBS,
                STORE_NOT_RUN,
            ),
            verdict=(
                "All static checks passed.",
                "the package tests",
                "the archive",
                "the watch tests on watchOS 26 and 27",
                STORE_VERDICT,
            ),
        ),
    ),
    Case(
        "check-all's verdict rejects a platform it does not know",
        ["scripts/ci/gate-verdict.sh", "windows", "26"],
        expect(status="2", contains=("Usage",)),
    ),
    Case(
        "check-all rejects a watchOS leg it does not know",
        ["scripts/check-all.sh"],
        expect(status="2", contains=("CHECK_ALL_WATCH_OS",), tests=0),
        env={"CHECK_ALL_WATCH_OS": "26 25"},
    ),
    Case(
        "check-all rejects an empty list of watchOS legs",
        ["scripts/check-all.sh"],
        expect(status="2", contains=("CHECK_ALL_WATCH_OS",), tests=0),
        env={"CHECK_ALL_WATCH_OS": " "},
    ),
    # result_bundle runs inside "$(...)", where bash turns set -e off unless the
    # call turns it on again. Without that, its failed mkdir was passed over and
    # the test run started with a result path that could not be made.
    # Only mkdir's name is looked for: Linux's message leaves out the path.
    Case(
        "a result directory that cannot be made stops the test step before any test runs",
        ["scripts/watch-sim.sh", "--os", "26", "test"],
        all_of(
            expect(status="nonzero", contains=("mkdir: ",), tests=0),
            lacks("Testing on "),
        ),
        runtimes=[WATCH_26],
        env={"WATCH_SIM_DERIVED_DATA": "/dev/null/DerivedData"},
    ),
    *unreadable_output_cases(),
]


def job_block(text: str, job: str) -> str:
    """The lines of one job in the workflow, from its key to the next job's key."""
    match = re.search(rf"(?ms)^  {re.escape(job)}:\n(.*?)(?=^  \S|\Z)", text)
    return match.group(1) if match else ""


# Each job, and text its block must contain.
REQUIRED_JOBS = {
    "domain-tests": ["name: Domain tests", "runs-on: ubuntu-latest", "scripts/test-package.sh"],
    "strict-build-watchos-27": [
        "name: Strict build (watchOS 27)",
        "runs-on: xcode-27",
        "run: scripts/generate-project.sh --check\n",
        "run: scripts/strict-build.sh --part watch\n",
    ],
    # The package's half of the strict build, and the coverage gate's only source (docs/adr/0041).
    "package-macos": [
        "name: Package tests and strict build (macOS)",
        "runs-on: xcode-27",
        "run: scripts/test-package.sh\n",
        "run: scripts/strict-build.sh --part package\n",
    ],
    "build-for-testing-watchos-27": [
        "name: Build for testing (watchOS 27)",
        "runs-on: xcode-27",
        "run: scripts/watch-sim.sh build-for-testing\n",
    ],
    "test-watchos-27": [
        "name: Test (watchOS 27)",
        "needs: build-for-testing-watchos-27\n",
        "runs-on: xcode-27\n",
        "run: scripts/test-watch.sh 27 --without-building\n",
        "run: scripts/test-watch.sh 27 --package-tests\n",
    ],
    "build-for-testing-watchos-26": [
        "name: Build for testing (watchOS 26)",
        "runs-on: xcode-27",
        "run: scripts/watch-sim.sh build-for-testing\n",
    ],
    "test-watchos-26": [
        "name: Test (watchOS 26)",
        "needs: build-for-testing-watchos-26\n",
        "runs-on: macos-26\n",
        "run: scripts/test-watch.sh 26 --without-building\n",
        "run: scripts/test-watch.sh 26 --package-tests\n",
        "run: scripts/test-watch.sh 26 --store-tests\n",
    ],
    "archive-guard": ["name: Archive guard", "runs-on: xcode-27", "run: scripts/archive-guard.sh\n"],
}

PINNED_UPLOAD = r"uses: actions/upload-artifact@[0-9a-f]{40} # v\S+\n"
PINNED_DOWNLOAD = r"uses: actions/download-artifact@[0-9a-f]{40} # v\S+\n"


def check_handoff(build: str, test: str, leg: str) -> list[str]:
    """Check that a watchOS leg's build hands its test products, packed in a tar, to its test job (ADR-0013, ADR-0023).

    A tar, because an artifact's zip drops the executable bits the app and the
    test runner need. The upload always runs: it has no `if:`, so a build that
    made no products fails the job instead of passing on an empty hand-off.
    """
    problems: list[str] = []
    products = f"watchos-{leg}-test-products"
    tar = f".build/{products}.tar"
    build_job, test_job = f"build-for-testing-watchos-{leg}", f"test-watchos-{leg}"
    if f"tar -C .build/DerivedData/Build -cf {tar} Products" not in build:
        problems.append(f"ci.yml: {build_job} must pack .build/DerivedData/Build/Products into {tar}")
    upload = re.search(rf"(?m)^      - name: .*\n +{PINNED_UPLOAD}(?: +.*\n)*? +path: {re.escape(tar)}\n", build + "\n")
    if not upload or "if-no-files-found: error" not in build[upload.start() :]:
        problems.append(
            f"ci.yml: {build_job} must always upload {tar} with actions/upload-artifact"
            " pinned to a commit SHA, and fail if it is missing"
        )
    if not re.search(rf"(?m)^ +{PINNED_DOWNLOAD} +with:\n +name: {products}\n", test):
        problems.append(
            f"ci.yml: {test_job} must download {products} with actions/download-artifact pinned to a commit SHA"
        )
    if f"tar -C .build/DerivedData/Build -xf {tar}" not in test:
        problems.append(f"ci.yml: {test_job} must unpack {tar} into .build/DerivedData/Build")
    return problems


def check_jobs(blocks: dict[str, str]) -> list[str]:
    """Check that every required job exists, has its steps and a timeout, and always runs."""
    problems: list[str] = []
    for job, needles in REQUIRED_JOBS.items():
        block = blocks[job]
        if not block:
            problems.append(f"ci.yml: job {job} is missing")
            continue
        problems += [f"ci.yml: job {job} lacks {needle!r}" for needle in needles if needle not in block]
        if "timeout-minutes:" not in block:
            problems.append(f"ci.yml: job {job} has no timeout-minutes")
        # Every job is a verdict: none may be skipped by a condition.
        if re.search(r"(?m)^    if:", block):
            problems.append(f"ci.yml: job {job} has a job-level `if:`; every job must always run")
    return problems


# Every build uses the watchOS 27 SDK (ADR-0001); the watchOS 26 tests run with
# the macos-26 image's Xcode 26 (ADR-0013). Each is pinned, never the image's
# moving default.
XCODE_PINS = {
    "strict-build-watchos-27": "27",
    "package-macos": "27",
    "build-for-testing-watchos-27": "27",
    "test-watchos-27": "27",
    "build-for-testing-watchos-26": "27",
    "test-watchos-26": "26",
    "archive-guard": "27",
}

# The watch test jobs, each with the Xcode major version its package tests must
# be built with (ADR-0017, ADR-0023).
TEST_JOBS = {"test-watchos-27": "27", "test-watchos-26": "26"}


def check_watch_jobs(blocks: dict[str, str]) -> list[str]:
    """Check each watch job's pinned Xcode, and that each test job keeps a failed run's result bundle."""
    problems: list[str] = []
    for job, major in XCODE_PINS.items():
        if not re.search(rf"DEVELOPER_DIR: /Applications/Xcode_{major}\.\d+\.app\n", blocks[job]):
            problems.append(f"ci.yml: {job} must pin DEVELOPER_DIR to /Applications/Xcode_{major}.<n>.app")
    # A failed watch leg keeps its result bundle, so a UI-test failure can be
    # diagnosed from its screenshots and hierarchy instead of guessed at (#87).
    # A job that hits its timeout concludes as cancelled, not failed, and keeps
    # its evidence too (#89).
    keeps_results = (
        rf"(?m)^ +if: failure\(\) \|\| cancelled\(\)\n +{PINNED_UPLOAD}(?: +.*\n)*?"
        r" +(?:path: \|\n +|path: )\.build/DerivedData/Logs/Test/\*\.xcresult$"
    )
    problems += [
        f"ci.yml: {job} must upload .build/DerivedData/Logs/Test/*.xcresult on `failure() || cancelled()`,"
        " with actions/upload-artifact pinned to a commit SHA"
        for job in TEST_JOBS
        if not re.search(keeps_results, blocks[job])
    ]
    for job, major in TEST_JOBS.items():
        # Each leg's package tests build with the job's Xcode of the leg's
        # major version (ADR-0017): one DEVELOPER_DIR, the job's, that no step
        # overrides with another Xcode.
        if blocks[job].count("DEVELOPER_DIR:") != 1:
            problems.append(
                f"ci.yml: {job} must set DEVELOPER_DIR once, for the job, so its package tests use Xcode {major}"
            )
        # The package tests' result bundle is kept as the UI test's is.
        if not re.search(r"(?m)^ +\.build/PackageDerivedData/Logs/Test/\*\.xcresult$", blocks[job]):
            problems.append(f"ci.yml: {job} must also keep .build/PackageDerivedData/Logs/Test/*.xcresult")
    # S1 and S2 must hold on the smallest screen watchOS 26 runs on (owner
    # ruling on #36): every UI test runs again on the 40 mm simulator (#175).
    small = r"(?m)^ +env:\n +WATCH_SIM_SCREEN: 40mm\n +run: scripts/test-watch\.sh 26 --without-building$"
    if not re.search(small, blocks["test-watchos-26"]):
        problems.append(
            "ci.yml: test-watchos-26 must run scripts/test-watch.sh 26 --without-building with WATCH_SIM_SCREEN: 40mm"
        )
    return problems


def strict_build_parts() -> list[str]:
    """The parts scripts/strict-build.sh runs with no argument, from its own list."""
    listed = re.search(r"(?m)^readonly PARTS=\(([^)]*)\)$", STRICT_BUILD.read_text(encoding="utf-8"))
    return listed[1].split() if listed else []


def check_strict_build(text: str) -> list[str]:
    """Check that CI runs every part of the strict build, each in one job, and that the gate runs them all (ADR-0041).

    A part no job runs would leave its checks to the Macs, and CI green without
    them. The step's whole text is matched, so an ``if:`` on it, or anything
    after the command that could swallow its failure, fails here.
    """
    parts = strict_build_parts()
    if not parts:
        return ["strict-build.sh must list its parts as `readonly PARTS=(...)`"]
    problems: list[str] = []
    runs = re.findall(r"(?m)^ +(?:- )?run: scripts/strict-build\.sh.*$", text)
    for part in parts:
        step = rf"(?m)^      - name: .*\n        run: scripts/strict-build\.sh --part {re.escape(part)}$"
        if len(re.findall(step, text)) != 1:
            problems.append(
                f"ci.yml: one job must run `scripts/strict-build.sh --part {part}`, as an unconditional step"
            )
    if len(runs) != len(parts):
        problems.append(f"ci.yml: {len(runs)} steps run scripts/strict-build.sh, expected one for each of {parts}")
    if '"${ROOT}/scripts/strict-build.sh"' not in CHECK_ALL.read_text(encoding="utf-8").splitlines():
        problems.append("check-all.sh must run scripts/strict-build.sh with no argument: every part")
    return problems


def check_gate_small_screen() -> list[str]:
    """Check that check-all.sh runs the UI tests on the 40 mm screen in its watchOS 26 leg, as CI does (#36, #175)."""
    text = CHECK_ALL.read_text(encoding="utf-8")
    build = '"${ROOT}/scripts/watch-sim.sh" --os 26 build-for-testing'
    call = 'WATCH_SIM_SCREEN=40mm "${ROOT}/scripts/test-watch.sh" 26 --without-building'
    lines = [line.strip() for line in text.splitlines() if not line.lstrip().startswith("#")]
    branch = 'if [[ ${leg} == "26" ]]; then'
    if branch not in lines:
        return [f"check-all.sh must have a watchOS 26 branch, {branch!r}, in its loop over the legs"]
    start = lines.index(branch)
    end = next((i for i in range(start + 1, len(lines)) if lines[i] == "fi"), len(lines))
    inside = lines[start + 1 : end]
    if call not in inside:
        return [f"check-all.sh must run {call!r} inside its watchOS 26 branch"]
    # xcodebuild test leaves no .xctestrun file for --without-building to run.
    if build not in inside[: inside.index(call)]:
        return [f"check-all.sh must run {build!r} before {call!r}, inside its watchOS 26 branch"]
    return []


def check_gate_store_tests() -> list[str]:
    """Check that check-all.sh runs the StoreKit tests in its watchOS 26 leg, and only there (docs/adr/0036, #253)."""
    text = CHECK_ALL.read_text(encoding="utf-8")
    lines = [line.strip() for line in text.splitlines() if not line.lstrip().startswith("#")]
    call = '"${ROOT}/scripts/test-watch.sh" 26 --store-tests'
    branch = 'if [[ ${leg} == "26" ]]; then'
    inside = lines[lines.index(branch) + 1 :] if branch in lines else []
    inside = inside[: inside.index("fi")] if "fi" in inside else inside
    if call not in inside or sum("--store-tests" in line for line in lines) != 1:
        return [f"check-all.sh must run {call!r} inside its watchOS 26 branch, and the StoreKit tests nowhere else"]
    return []


def check_gate_ending() -> list[str]:
    """Check that check-all.sh ends, on each platform, with gate-verdict.sh: NOT RUN lines, then the verdict (#74)."""
    text = CHECK_ALL.read_text(encoding="utf-8")
    calls = {
        "linux": '"${ROOT}/scripts/ci/gate-verdict.sh" linux "${WATCH_LEGS[*]}"\n  exit 0\nfi\n',
        "macos": '"${ROOT}/scripts/ci/gate-verdict.sh" macos "${WATCH_LEGS[*]}"\n',
    }
    problems = [
        f"check-all.sh must end on {platform} with {call.splitlines()[0]!r}"
        for platform, call in calls.items()
        if call not in text
    ]
    if not text.endswith(calls["macos"]):
        problems.append("check-all.sh must print nothing after gate-verdict.sh on macOS: the verdict is the last line")
    if re.search(r"(?m)^\s*(?:echo|printf).*(?:NOT RUN|passed)", text):
        problems.append(
            "check-all.sh prints a NOT RUN line or a verdict itself; scripts/ci/gate-verdict.sh prints them"
        )
    return problems


def check_workflow() -> list[str]:
    """Check the CI workflow's shape and its bans (QE-11)."""
    text = WORKFLOW.read_text(encoding="utf-8")
    problems: list[str] = []
    if not re.search(r"(?m)^permissions: \{\}$", text):
        problems.append("ci.yml: the workflow-level default must be `permissions: {}`")
    blocks = {job: job_block(text, job) for job in REQUIRED_JOBS}
    problems += check_jobs(blocks)
    problems += check_watch_jobs(blocks)
    problems += check_strict_build(text)
    # The archive guard exists to catch a pull request that drops the container
    # or the embed phase, so it runs on every pull request and on every push to main.
    if not re.search(r"(?m)^  pull_request:", text) or not re.search(r"(?m)^  push:\n    branches: \[main\]", text):
        problems.append("ci.yml: the workflow must run on pull_request and on push to main")
    # The watchOS 26 leg never downloads a runtime onto xcode-27 again (#88).
    if re.search(r"-downloadPlatform|-importPlatform|install-watch-runtime", text):
        problems.append("ci.yml: no job may download or import a simulator runtime; macos-26 has watchOS 26 (ADR-0013)")
    for leg in TEST_JOBS.values():
        problems += check_handoff(blocks[f"build-for-testing-watchos-{leg}"], blocks[f"test-watchos-{leg}"], leg)
    banned = r"(?i)continue-on-error|retry|retries|\bsleep\b|-test-iterations|nick-fields|wretry"
    problems += [
        f"ci.yml:{number}: {line.strip()!r} retries, sleeps or continues on error (QE-11)"
        for number, line in enumerate(text.splitlines(), start=1)
        if re.search(banned, line) and not line.lstrip().startswith("#")
    ]
    return problems


def main() -> int:
    """Entry point: print the outcome and return the process exit code."""
    problems: list[str] = []
    for case in CASES:
        result = run(case)
        problems += [f"{case.name}: {problem}\n    output: {result.output.strip()!r}" for problem in case.check(result)]
    problems += check_workflow()
    problems += check_gate_ending()
    problems += check_gate_small_screen()
    problems += check_gate_store_tests()
    if problems:
        print(f"CI script self-test failed ({len(problems)}):", file=sys.stderr)
        for problem in problems:
            print(f"  {problem}", file=sys.stderr)
        return 1
    print(f"CI script self-test passed: all {len(CASES)} script cases and the workflow checks hold.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
