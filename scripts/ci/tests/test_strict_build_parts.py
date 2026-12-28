"""Tests for the parts of ``scripts/strict-build.sh`` (docs/adr/0041), run by pytest from scripts/check-all.sh.

The real script runs here against fake ``xcodebuild``, ``swift``, ``xcrun`` and
``swiftlint`` commands. CI runs each part in a job of its own, and a Mac runs
every part with no argument, so these tests check that a part does all of its
work, that no argument does every part's, and that neither passes on nothing.
"""

from __future__ import annotations

import itertools
import json
import os
import re
import shutil
import subprocess
from typing import TYPE_CHECKING

from tests.test_changed_files import (
    REPO,
    STRICT_BUILD,
    USAGE_ERROR,
    analyzer_rules,
    clean_environment,
    expect,
    git,
    write,
)
from tests.test_strict_build import driver_line

if TYPE_CHECKING:
    from pathlib import Path

APP_MODULES = ("ChronoTarot_Watch_App", "ChronoTarotUITests")
STORE_MODULES = ("StoreTestHost", "StoreKitTests")
CLEAN = "Done analyzing! Found 0 violations, 0 serious in 1 file."
# swiftlint's exit status when --strict finds a violation, and when SourceKit crashes.
VIOLATION, CRASH = 2, 139
# strict-build.sh's own exit status when a signal stops it.
STOPPED = 130

FAKES = {
    "uname": "echo Darwin\n",
    "xcrun": 'cat "${FAKE}/$(basename "${@: -1}" .xcresult).json"\n',
    "swift": """echo '{"targets": [{"name": "TarotCore"}]}'\n""",
    # Prints the log of the scheme it is asked for; -version is the toolchain line.
    "xcodebuild": """
[[ $1 != -version ]] || exit 0
previous=""
for argument in "$@"; do
  [[ ${previous} != -scheme ]] || scheme="${argument}"
  previous="${argument}"
done
echo "${scheme}" >>"${FAKE}/schemes"
cat "${FAKE}/${scheme}.log"
""",
}
# Each analysis writes its own arguments, and prints what the case says for its first rule.
FAKE_SWIFTLINT = """
[[ $1 == analyze ]] || exit 0
rules=()
previous=""
for argument in "$@"; do
  [[ ${previous} != --only-rule ]] || rules+=("${argument}")
  previous="${argument}"
done
printf '%s\\n' "$@" >"${FAKE}/analysis.${rules[0]}"
. "${FAKE}/${rules[0]}"
"""
WATCH, STORE, PACKAGE = "ChronoTarot Watch App", "StoreKitTests", "ChronoTarotKit-Package"


class Checkout:
    """A temporary checkout with the real scripts, one Swift file, and fake tools that find nothing wrong."""

    def __init__(self, root: Path) -> None:
        """Copy the scripts in and make every build and analysis succeed."""
        self.root = root / "repo"
        self.fake = root / "fake"
        for script in ("strict-build.sh", "ci/changed_files.py", "ci/strict_build.py"):
            copy = write(self.root / "scripts" / script, (REPO / "scripts" / script).read_text(encoding="utf-8"))
            copy.chmod(0o755)
        self.executable(self.root / "scripts" / "tools" / "swiftlint.sh", FAKE_SWIFTLINT)
        for name, body in FAKES.items():
            self.executable(self.fake / "bin" / name, body)
        write(self.root / "Packages" / "ChronoTarotKit" / "Package.swift", "// the manifest\n")
        write(self.root / "One.swift")
        git(self.root, "init", "--quiet")
        self.compiles(WATCH, "TarotCore", *APP_MODULES)
        self.compiles(STORE, *STORE_MODULES)
        self.compiles(PACKAGE, "TarotCore")
        for build in ("watch", "store", "package"):
            self.reports(build)
        for rule in analyzer_rules((REPO / ".swiftlint.yml").read_text(encoding="utf-8")):
            self.analyzes(rule, CLEAN)

    @staticmethod
    def executable(path: Path, body: str) -> None:
        """Write an executable bash script."""
        write(path, f"#!/usr/bin/env bash\n{body}").chmod(0o755)

    def compiles(self, scheme: str, *modules: str) -> None:
        """Make the build of ``scheme`` log one strict compiler invocation per module."""
        write(self.fake / f"{scheme}.log", "".join(f"{driver_line(module)}\n" for module in modules))

    def reports(self, build: str, warnings: int = 0) -> None:
        """Make the result bundle of ``build`` hold ``warnings`` warnings."""
        issues = [{"message": f"a warning in {build}"}] * warnings
        document = {"status": "succeeded", "warningCount": warnings, "warnings": issues}
        write(self.fake / f"{build}.json", json.dumps(document))

    def analyzes(self, rule: str, output: str, status: int = 0) -> None:
        """Make the analysis whose first rule is ``rule`` print ``output`` and exit with ``status``."""
        write(self.fake / rule, f"cat <<'OUT'\n{output}\nOUT\nexit {status}\n")

    def environment(self) -> dict[str, str]:
        """The environment with the fake tools first on the PATH."""
        clean = clean_environment()
        return clean | {"FAKE": str(self.fake), "PATH": f"{self.fake / 'bin'}{os.pathsep}{clean['PATH']}"}

    def run(self, *arguments: str) -> tuple[int, str]:
        """Run strict-build.sh; its exit status, and everything it printed."""
        command = [str(self.root / "scripts" / "strict-build.sh"), *arguments]
        done = subprocess.run(
            command, check=False, env=self.environment(), stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True
        )
        return done.returncode, done.stdout

    def passes(self, *arguments: str) -> str:
        """Run the script, expect it to pass, and return what it printed."""
        status, output = self.run(*arguments)
        expect(status == 0, f"exited {status}:\n{output}")
        return output

    def fails(self, *arguments: str, wanted: tuple[str, ...]) -> None:
        """Run the script and expect it to fail, printing each text in ``wanted``."""
        status, output = self.run(*arguments)
        expect(status != 0, f"passed:\n{output}")
        for text in wanted:
            expect(text in output, f"no {text!r} in:\n{output}")

    def schemes(self) -> list[str]:
        """The schemes built, in order."""
        path = self.fake / "schemes"
        return path.read_text(encoding="utf-8").splitlines() if path.exists() else []

    def analyses(self) -> list[list[str]]:
        """The arguments of each analysis that ran."""
        return [path.read_text(encoding="utf-8").splitlines() for path in sorted(self.fake.glob("analysis.*"))]


def test_no_argument_runs_every_build_and_every_analyzer_rule(tmp_path: Path) -> None:
    """A Mac's gate runs the script with no argument, so that must stay the whole strict build."""
    checkout = Checkout(tmp_path)
    output = checkout.passes()
    expect(sorted(checkout.schemes()) == sorted([WATCH, STORE, PACKAGE]), f"built {checkout.schemes()}")
    configured = analyzer_rules((REPO / ".swiftlint.yml").read_text(encoding="utf-8"))
    ran = [rule for arguments in checkout.analyses() for rule in rules_of(arguments)]
    expect(sorted(ran) == sorted(configured), f"ran {ran}, configured {configured}")
    expect("NOT RUN" not in output, output)


def rules_of(arguments: list[str]) -> list[str]:
    """The rules an analysis was limited to."""
    return [value for flag, value in itertools.pairwise(arguments) if flag == "--only-rule"]


def test_every_analysis_reads_every_file(tmp_path: Path) -> None:
    """The rules are split, never the files: unused_declaration looks for uses in the files it is given."""
    checkout = Checkout(tmp_path)
    checkout.passes("--part", "watch")
    log = str(checkout.root / ".build" / "strict" / "build.log")
    for arguments in checkout.analyses():
        rest = [value for value in arguments if value not in rules_of(arguments) and value != "--only-rule"]
        expect(rest == ["analyze", "--strict", "--compiler-log-path", log], f"got {arguments}")


def test_each_part_runs_its_own_builds_and_names_what_it_left_out(tmp_path: Path) -> None:
    """A part is not the strict build, and says so."""
    checkout = Checkout(tmp_path / "package")
    output = checkout.passes("--part", "package")
    expect(checkout.schemes() == [PACKAGE] and checkout.analyses() == [], f"built {checkout.schemes()}")
    expect("NOT RUN: the watch part" in output, output)
    checkout = Checkout(tmp_path / "watch")
    output = checkout.passes("--part", "watch")
    expect(checkout.schemes() == [WATCH, STORE] and checkout.analyses() != [], f"built {checkout.schemes()}")
    expect("NOT RUN: the package part" in output, output)


def test_a_warning_in_any_build_fails_its_part_and_the_whole(tmp_path: Path) -> None:
    """No build's warnings go unread."""
    for part, build in (("watch", "watch"), ("watch", "store"), ("package", "package")):
        checkout = Checkout(tmp_path / build)
        checkout.reports(build, warnings=1)
        checkout.fails("--part", part, wanted=(f"a warning in {build}",))
        checkout.fails(wanted=(f"a warning in {build}",))


def test_a_module_a_part_did_not_compile_fails_it(tmp_path: Path) -> None:
    """Each part checks its own log for every module it must compile, so it cannot pass on an empty build."""
    cases = [("package", PACKAGE, "TarotCore"), ("watch", WATCH, "TarotCore")]
    cases += [("watch", WATCH, module) for module in APP_MODULES]
    cases += [("watch", STORE, module) for module in STORE_MODULES]
    for part, scheme, module in cases:
        checkout = Checkout(tmp_path / f"{part}-{module}")
        log = checkout.fake / f"{scheme}.log"
        kept = [line for line in log.read_text(encoding="utf-8").splitlines() if f"-module-name {module} " not in line]
        write(log, "\n".join(["note: noise", *kept]))
        checkout.fails("--part", part, wanted=(f"{module}: not compiled",))
        checkout.fails(wanted=(f"{module}: not compiled",))


def test_a_compile_error_line_in_the_packages_log_fails_its_part(tmp_path: Path) -> None:
    """The package's log is not analyzed, so the flags check reads it for compile errors."""
    checkout = Checkout(tmp_path)
    log = checkout.fake / f"{PACKAGE}.log"
    write(log, log.read_text(encoding="utf-8") + "/x/A.swift:1:1: error: no\n")
    checkout.fails("--part", "package", wanted=("/x/A.swift:1:1: error: no",))


def test_a_violation_in_either_analysis_fails_and_is_shown(tmp_path: Path) -> None:
    """The analyses run side by side; neither one's failure is lost to the other's success, or to its failure."""
    for failing in (("unused_import",), ("unused_declaration",), ("unused_import", "unused_declaration")):
        checkout = Checkout(tmp_path / "-".join(failing))
        for rule in failing:
            violation = f"/x/One.swift:1:1: error: Violation ({rule})"
            checkout.analyzes(rule, f"{violation}\nDone analyzing! Found 1 violation, 1 serious in 1 file.", VIOLATION)
        checkout.fails("--part", "watch", wanted=(f"exit {VIOLATION}", *(f"Violation ({rule})" for rule in failing)))


def test_an_analysis_that_crashed_or_analyzed_nothing_fails(tmp_path: Path) -> None:
    """A crash names its last file; a clean exit over no file, or with no summary, is no pass."""
    for rule in ("unused_import", "unused_declaration"):
        checkout = Checkout(tmp_path / rule)
        checkout.analyzes(rule, "Analyzing 'One.swift' (1/1)", CRASH)
        checkout.fails("--part", "watch", wanted=(f"exit {CRASH}", "Analyzing 'One.swift' (1/1)"))
        checkout.analyzes(rule, "Done analyzing! Found 0 violations, 0 serious in 0 files.")
        checkout.fails("--part", "watch", wanted=("analyzed 0 files",))
        checkout.analyzes(rule, "")
        checkout.fails("--part", "watch", wanted=("no summary line",))


def test_stopping_the_script_stops_both_analyses(tmp_path: Path) -> None:
    """Bash starts background commands with Ctrl-C ignored, so the script has to stop them itself."""
    checkout = Checkout(tmp_path)
    rules = ("unused_import", "unused_declaration")
    for rule in rules:
        # exec keeps the process id the script knows, as swiftlint.sh's own exec does.
        write(checkout.fake / rule, f'echo "$$" >"${{FAKE}}/pid.{rule}"\nexec sleep 50\n')
    # Signals the script, $1, once both analyses have started.
    started = " && ".join(f'-s "${{FAKE}}/pid.{rule}"' for rule in rules)
    waiter = checkout.fake / "bin" / "waiter"
    checkout.executable(waiter, f'until [[ {started} ]]; do :; done\nkill -TERM "$1"\n')
    command = [str(checkout.root / "scripts" / "strict-build.sh"), "--part", "watch"]
    with subprocess.Popen(command, env=checkout.environment(), stdout=subprocess.DEVNULL) as build:
        subprocess.run([str(waiter), str(build.pid)], check=True, env=checkout.environment(), timeout=30)
        status = build.wait(timeout=30)
    expect(status == STOPPED, f"exited {status}")
    for rule in rules:
        pid = (checkout.fake / f"pid.{rule}").read_text(encoding="utf-8").strip()
        look = [shutil.which("ps") or "ps", "-o", "stat=", "-p", pid]
        state = subprocess.run(look, check=False, capture_output=True, text=True).stdout.strip()
        expect(not state or state.startswith("Z"), f"the {rule} analysis still runs: {state}")


def test_an_unknown_part_builds_nothing_and_fails(tmp_path: Path) -> None:
    """A typo in the workflow must not pass, or fall back to another mode."""
    checkout = Checkout(tmp_path)
    for arguments in (("--part",), ("--part", "wach"), ("--part", ""), ("--part", "watch", "x")):
        status, output = checkout.run(*arguments)
        expect(status == USAGE_ERROR and "--part" in output, f"{arguments} exited {status}:\n{output}")
    expect(checkout.schemes() == [], f"built {checkout.schemes()}")


def test_the_parts_are_listed_where_the_self_test_reads_them() -> None:
    """scripts_selftest.py holds ci.yml to this list, and the script runs a function for each name on it."""
    script = STRICT_BUILD.read_text(encoding="utf-8")
    listed = re.search(r"(?m)^readonly PARTS=\(([a-z ]+)\)$", script)
    parts = listed[1].split() if listed else []
    expect(len(parts) > 1, f"got {parts}")
    for part in parts:
        expect(f"\nrun_{part}_part() {{\n" in script, f"no function for {part}")
