#!/usr/bin/env python3
"""Prove that the test scripts fail loudly and that CI runs them the way the spec asks.

The simulator scripts (scripts/test-watch.sh, scripts/watch-sim.sh and
scripts/install-watch-runtime.sh) run here against fake ``xcrun``,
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

import json
import os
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
# Every case finishes in about a second; one that runs this long did not stop.
CASE_TIMEOUT_SECONDS = 60

WATCH_26 = {
    "identifier": "com.apple.CoreSimulator.SimRuntime.watchOS-26-2",
    "version": "26.2",
    "buildversion": "23S303",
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

# The fake xcrun: answers `simctl` from the state file, records created devices,
# and logs each call in "calls" (shared with the fake xcodebuild), so a case can
# check what ran in which order. `bootstatus <name> -b` boots a known device, or
# fails with the case's "bootstatus_status".
FAKE_XCRUN = r"""#!/usr/bin/env python3
import json, os, sys
path = os.environ["FAKE_STATE"]
with open(path, encoding="utf-8") as handle:
    state = json.load(handle)
args = sys.argv[1:]
if args[:1] != ["simctl"]:
    sys.exit(f"fake xcrun: unexpected {args}")
args = args[1:]
state["calls"].append(["simctl", *args])
def save():
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(state, handle)
def device(name):
    return next((d for devices in state["devices"].values() for d in devices if d["name"] == name), None)
save()
if args == ["list", "-j", "runtimes"]:
    print(json.dumps({"runtimes": state["runtimes"]}))
elif args == ["list", "-j", "devicetypes"]:
    print(json.dumps({"devicetypes": state["devicetypes"]}))
elif args == ["list", "-j", "devices", "available"]:
    print(json.dumps({"devices": state["devices"]}))
elif args == ["list", "runtimes"]:
    print("== Runtimes ==")
    for runtime in state["runtimes"]:
        print(f'{runtime["platform"]} {runtime["version"]} ({runtime["buildversion"]})')
elif args[:1] == ["create"]:
    name, device_type, runtime = args[1:4]
    state["devices"].setdefault(runtime, []).append({"name": name, "state": "Shutdown"})
    state["created"].append({"name": name, "type": device_type, "runtime": runtime})
    save()
    print(f"FAKE-DEVICE-{len(state['created'])}")
elif args[:1] == ["bootstatus"] and args[2:] == ["-b"]:
    found = device(args[1])
    if found is None:
        sys.exit(f"Invalid device: {args[1]}")
    if state.get("bootstatus_status"):
        print("Failed to boot", file=sys.stderr)
        sys.exit(state["bootstatus_status"])
    found["state"] = "Booted"
    save()
    print("Device booted.")
else:
    sys.exit(f"fake xcrun: unexpected simctl {args}")
"""

# The fake xcodebuild: logs its arguments; a download adds the runtime the case names.
FAKE_XCODEBUILD = r"""#!/usr/bin/env python3
import json, os, sys
path = os.environ["FAKE_STATE"]
with open(path, encoding="utf-8") as handle:
    state = json.load(handle)
args = sys.argv[1:]
state["xcodebuild"].append(args)
state["calls"].append(["xcodebuild", *args])
if "-downloadPlatform" in args and state.get("download_adds"):
    state["runtimes"].append(state["download_adds"])
with open(path, "w", encoding="utf-8") as handle:
    json.dump(state, handle)
if args == ["-version"]:
    print("Xcode 27.2")
    sys.exit(0)
sys.exit(state.get("xcodebuild_status", 0))
"""

# The fake swift: `swift test` passes (or fails with the case's status), the
# coverage report is the one the case wrote, and dump-package describes the
# modules the case declares.
FAKE_SWIFT = r"""#!/usr/bin/env python3
import json, os, sys
from pathlib import Path
path = Path(os.environ["FAKE_STATE"])
state = json.loads(path.read_text(encoding="utf-8"))
args = sys.argv[1:]
if args == ["--version"]:
    print("Swift version 6.2 (fake)")
elif args[:1] == ["test"] and "--show-codecov-path" in args:
    report = path.parent / "codecov.json"
    report.write_text(json.dumps(state["codecov"]), encoding="utf-8")
    print(report)
elif args[:1] == ["test"]:
    sys.exit(state.get("swift_test_status", 0))
elif args[:1] == ["package"] and args[-1:] == ["dump-package"]:
    targets = [{"name": name, "type": "regular"} for name in state["declared"]]
    print(json.dumps({"name": "ChronoTarotKit", "targets": targets}))
else:
    sys.exit(f"fake swift: unexpected {args}")
"""

FAKE_UNAME = "#!/bin/sh\necho Darwin\n"

FAKE_VM_STAT = """#!/bin/sh
echo 'Mach Virtual Memory Statistics: (page size of 16384 bytes)'
echo 'Pages free:                              1000000.'
echo 'Pages inactive:                          1000000.'
echo 'Pages speculative:                             0.'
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
    devicetypes: list[dict[str, str]] = field(default_factory=lambda: [SERIES_11, SERIES_12])
    extra_state: dict[str, Any] = field(default_factory=dict)
    env: dict[str, str] = field(default_factory=dict)


def write_executable(path: Path, text: str) -> None:
    """Write a script and make it executable."""
    path.write_text(text, encoding="utf-8")
    path.chmod(path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


def run(case: Case) -> Result:
    """Run one case's command inside its fake world."""
    script = ROOT / case.command[0]
    if not script.is_file():
        return Result(127, f"{case.command[0]} does not exist", {"created": [], "xcodebuild": [], "calls": []})
    with tempfile.TemporaryDirectory() as scratch:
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
            "xcodebuild": [],
            "calls": [],
            **case.extra_state,
        }
        state_path.write_text(json.dumps(state), encoding="utf-8")
        env = {
            **os.environ,
            "PATH": f"{bin_dir}{os.pathsep}{os.environ['PATH']}",
            "FAKE_STATE": str(state_path),
            "WATCH_SIM_MIN_FREE_MB": "0",
            **case.env,
        }
        env.pop("DEVELOPER_DIR", None)
        # Its own process group, so a script that runs on when it should have
        # stopped (check-all running the whole gate, which runs this self-test
        # again) is ended with everything it started.
        with subprocess.Popen(
            [str(script), *case.command[1:]],
            cwd=ROOT,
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
        final = json.loads(state_path.read_text(encoding="utf-8"))
    return Result(process.returncode, output, final)


def tests_run(result: Result) -> list[list[str]]:
    """The xcodebuild calls that ran tests."""
    return [args for args in result.state["xcodebuild"] if args[:1] == ["test"]]


def downloads(result: Result) -> list[list[str]]:
    """The xcodebuild calls that downloaded a platform."""
    return [args for args in result.state["xcodebuild"] if "-downloadPlatform" in args]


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


def all_of(*checks: Callable[[Result], list[str]]) -> Callable[[Result], list[str]]:
    """Combine checks."""
    return lambda result: [problem for check in checks for problem in check(result)]


def destinations(result: Result) -> list[str]:
    """The destinations xcodebuild ran tests on."""
    return [args[args.index("-destination") + 1] for args in tests_run(result) if "-destination" in args]


def created_on(name: str, device_type: str, runtime: dict[str, Any]) -> Callable[[Result], list[str]]:
    """Check that the script created exactly this simulator and tested on it."""

    def check(result: Result) -> list[str]:
        wanted = {"name": name, "type": device_type, "runtime": runtime["identifier"]}
        if result.state["created"] != [wanted]:
            return [f"created {result.state['created']}, expected [{wanted}]"]
        return tested_on(f"platform=watchOS Simulator,OS={runtime['version']},name={name}")(result)

    return check


def booted_before_test(name: str) -> Callable[[Result], list[str]]:
    """Check that `simctl bootstatus <name> -b` finished before xcodebuild test started (#85).

    Left to itself, xcodebuild boots a shut-down destination and installs and
    launches the test runner while that boot is still finishing. On a new
    simulator's first boot on a freshly downloaded runtime, the launch then
    failed with "Unknown application display identifier" (run 47009720309).
    """

    def check(result: Result) -> list[str]:
        calls = result.state["calls"]
        boot = ["simctl", "bootstatus", name, "-b"]
        test = next((index for index, call in enumerate(calls) if call[:2] == ["xcodebuild", "test"]), None)
        if boot not in calls:
            return [f"never waited for {name!r} to finish booting (`simctl bootstatus {name!r} -b`); calls: {calls}"]
        if test is None or calls.index(boot) > test:
            return [f"xcodebuild test did not come after `simctl bootstatus {name!r} -b`; calls: {calls}"]
        return []

    return check


def created_nothing(result: Result) -> list[str]:
    """Check that the script reused the simulator it found."""
    return [f"created {result.state['created']} although the simulator existed"] if result.state["created"] else []


def tested_on(destination: str) -> Callable[[Result], list[str]]:
    """Check that xcodebuild tested on exactly this destination."""

    def check(result: Result) -> list[str]:
        found = [args[args.index("-destination") + 1] for args in tests_run(result) if "-destination" in args]
        return [] if found == [destination] else [f"tested on {found}, expected [{destination!r}]"]

    return check


def download_args(result: Result) -> list[str]:
    """Check that the download pins the platform, version and architecture."""
    wanted = [["-downloadPlatform", "watchOS", "-buildVersion", "26.2", "-architectureVariant", "arm64"]]
    if downloads(result) != wanted:
        return [f"downloaded with {downloads(result)}, expected {wanted}"]
    return []


def no_download(result: Result) -> list[str]:
    """Check that nothing was downloaded."""
    return [f"downloaded {downloads(result)} when the runtime was installed"] if downloads(result) else []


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


CASES = [
    # scripts/test-package.sh enforces coverage and never passes for want of data (#15).
    Case(
        "the package tests pass when every module meets its threshold",
        ["scripts/test-package.sh"],
        expect(status="zero", contains=("Coverage gate passed",)),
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
    Case(
        "watchOS 26 requested, only watchOS 27 installed",
        ["scripts/test-watch.sh", "26"],
        expect(
            status="nonzero",
            contains=("no watchOS 26 simulator runtime", "scripts/install-watch-runtime.sh 26"),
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
            created_on("ChronoTarot Watch 27", SERIES_12["identifier"], WATCH_27_2),
        ),
        runtimes=[WATCH_26, WATCH_27_2, WATCH_27_0],
    ),
    Case(
        "watchOS 26 tests run on a Series 11 on watchOS 26",
        ["scripts/test-watch.sh", "26"],
        all_of(
            expect(status="zero", tests=1),
            created_on("ChronoTarot Watch 26", SERIES_11["identifier"], WATCH_26),
        ),
        runtimes=[WATCH_26, WATCH_27_2],
    ),
    Case(
        "the watchOS 26 simulator has finished booting before xcodebuild test starts",
        ["scripts/test-watch.sh", "26"],
        all_of(expect(status="zero", tests=1), booted_before_test("ChronoTarot Watch 26")),
        runtimes=[WATCH_26, WATCH_27_2],
    ),
    Case(
        "the watchOS 27 simulator has finished booting before xcodebuild test starts",
        ["scripts/test-watch.sh", "27"],
        all_of(expect(status="zero", tests=1), booted_before_test("ChronoTarot Watch 27")),
        runtimes=[WATCH_27_2],
    ),
    Case(
        "an existing simulator is reused, and booted before the tests run on it",
        ["scripts/test-watch.sh", "26"],
        all_of(
            expect(status="zero", tests=1),
            created_nothing,
            booted_before_test("ChronoTarot Watch 26"),
            tested_on("platform=watchOS Simulator,OS=26.2,name=ChronoTarot Watch 26"),
        ),
        runtimes=[WATCH_26],
        extra_state={"devices": {WATCH_26["identifier"]: [{"name": "ChronoTarot Watch 26", "state": "Shutdown"}]}},
    ),
    Case(
        "a simulator that fails to boot fails the script before any test runs",
        ["scripts/test-watch.sh", "26"],
        expect(status="nonzero", contains=("did not finish booting",), tests=0),
        runtimes=[WATCH_26],
        extra_state={"bootstatus_status": 149},
    ),
    Case(
        "a failing watchOS 26 test run fails the script with xcodebuild's status",
        ["scripts/test-watch.sh", "26"],
        all_of(expect(status="65", tests=1), booted_before_test("ChronoTarot Watch 26")),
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
        "the pinned watchOS 26 runtime is already installed",
        ["scripts/install-watch-runtime.sh", "26"],
        all_of(expect(status="zero", contains=("already installed",)), no_download),
        runtimes=[WATCH_26],
    ),
    Case(
        "the pinned watchOS 26 runtime is downloaded when missing",
        ["scripts/install-watch-runtime.sh", "26"],
        all_of(expect(status="zero", contains=("23S303",)), download_args),
        runtimes=[WATCH_27_2],
        extra_state={"download_adds": WATCH_26},
    ),
    Case(
        "a download that brings a different build fails",
        ["scripts/install-watch-runtime.sh", "26"],
        expect(status="nonzero", contains=("23S303",)),
        runtimes=[WATCH_27_2],
        extra_state={"download_adds": {**WATCH_26, "buildversion": "23S999"}},
    ),
    Case(
        "a failed download fails",
        ["scripts/install-watch-runtime.sh", "26"],
        expect(status="nonzero"),
        runtimes=[WATCH_27_2],
        extra_state={"xcodebuild_status": 70},
    ),
    Case(
        "the installer takes only 26",
        ["scripts/install-watch-runtime.sh", "27"],
        all_of(expect(status="2", contains=("Usage",)), no_download),
        runtimes=[WATCH_27_2],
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
]


def job_block(text: str, job: str) -> str:
    """The lines of one job in the workflow, from its key to the next job's key."""
    match = re.search(rf"(?ms)^  {re.escape(job)}:\n(.*?)(?=^  \S|\Z)", text)
    return match.group(1) if match else ""


def check_workflow() -> list[str]:
    """Check the CI workflow's shape and its bans (QE-11)."""
    text = WORKFLOW.read_text(encoding="utf-8")
    problems: list[str] = []
    if not re.search(r"(?m)^permissions: \{\}$", text):
        problems.append("ci.yml: the workflow-level default must be `permissions: {}`")
    domain = job_block(text, "domain-tests")
    build = job_block(text, "build-and-test")
    archive = job_block(text, "archive-guard")
    required = {
        "domain-tests": (domain, ["name: Domain tests", "runs-on: ubuntu-latest", "scripts/test-package.sh"]),
        "build-and-test": (
            build,
            [
                "name: Build and test (watchOS ${{ matrix.watchos }})",
                "runs-on: xcode-27",
                "fail-fast: false",
                'watchos: ["26", "27"]',
                "scripts/install-watch-runtime.sh 26",
                "scripts/generate-project.sh --check",
                "scripts/test-package.sh",
                "scripts/strict-build.sh",
                "scripts/test-watch.sh",
            ],
        ),
        "archive-guard": (
            archive,
            ["name: Archive guard", "runs-on: xcode-27", "run: scripts/archive-guard.sh\n"],
        ),
    }
    for job, (block, needles) in required.items():
        if not block:
            problems.append(f"ci.yml: job {job} is missing")
            continue
        problems += [f"ci.yml: job {job} lacks {needle!r}" for needle in needles if needle not in block]
        if "timeout-minutes:" not in block:
            problems.append(f"ci.yml: job {job} has no timeout-minutes")
    for job, block in (("build-and-test", build), ("archive-guard", archive)):
        if not re.search(r"DEVELOPER_DIR: /Applications/Xcode_27\.\d+\.app\n", block):
            problems.append(f"ci.yml: {job} must pin DEVELOPER_DIR to /Applications/Xcode_27.<n>.app")
    # The guard exists to catch a pull request that drops the container or the
    # embed phase, so it runs on every pull request and on every push to main.
    if not re.search(r"(?m)^  pull_request:", text) or not re.search(r"(?m)^  push:\n    branches: \[main\]", text):
        problems.append("ci.yml: the workflow must run on pull_request and on push to main")
    # A failed watch leg keeps its result bundle, so a UI-test failure can be
    # diagnosed from its screenshots and hierarchy instead of guessed at (#87).
    if not re.search(
        r"(?m)^ +if: failure\(\)\n +uses: actions/upload-artifact@[0-9a-f]{40} # v\S+\n"
        r"(?: +.*\n)*? +path: \.build/DerivedData/Logs/Test/\*\.xcresult$",
        build,
    ):
        problems.append(
            "ci.yml: build-and-test must upload .build/DerivedData/Logs/Test/*.xcresult on failure,"
            " with actions/upload-artifact pinned to a commit SHA"
        )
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
    if problems:
        print(f"CI script self-test failed ({len(problems)}):", file=sys.stderr)
        for problem in problems:
            print(f"  {problem}", file=sys.stderr)
        return 1
    print(f"CI script self-test passed: all {len(CASES)} script cases and the workflow checks hold.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
