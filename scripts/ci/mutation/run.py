"""Mutation-test TarotCore: change its code one small way at a time and count the changes its tests catch.

scripts/mutation-test.sh runs this before each release (docs/SPEC.md QE-10,
docs/mutation-testing.md). It never edits the source tree. It copies TarotCore,
its tests and Package.swift to a temporary folder, mutates the copy, and deletes
the folder when it ends, also after an interrupt. The copy's Package.swift is
the real one with its ``canImport(SwiftUI)`` branch switched off, which is the
TarotCore-only package CI builds on Linux, so the compiler settings are the
package's own.

It first runs the unmutated tests, which must pass and must not be zero, then a
deliberate fault, which must fail them. Each mutant is then one of:

* killed: it compiles, and a test fails or the test process crashes;
* survived: it compiles, and every test passes;
* timed out: the build or the tests ran past the time limit;
* does not compile: left out of the score.

Score = killed / (killed + survived + timed out). The run fails below 80%, and
when no mutant is valid. A build or test run it cannot read as one of the four
stops the run instead of being counted.

Usage: scripts/mutation-test.sh [--list] [--only TEXT]
"""

from __future__ import annotations

import argparse
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from collections import Counter
from dataclasses import dataclass
from pathlib import Path
from typing import TYPE_CHECKING, NoReturn

from mutation import operators

if TYPE_CHECKING:
    from collections.abc import Sequence

    from mutation.operators import Mutant

ROOT = Path(__file__).resolve().parents[3]
PACKAGE = Path("Packages") / "ChronoTarotKit"
MODULE = "TarotCore"
COPIED = ("Package.swift", f"Sources/{MODULE}", f"Tests/{MODULE}Tests")
SWIFTUI_BRANCH = "#if canImport(SwiftUI)\n"
# One wrong answer that OrientationTests must catch.
FAULT_FILE = "Orientation.swift"
FAULT = ("case .upright: .reversed", "case .upright: .upright")

MINIMUM_SCORE = 80
MINIMUM_FREE_MB = 5000
BUILD_LIMIT_SECONDS = 300.0
SHORTEST_TEST_LIMIT_SECONDS = 15.0
# The tests get this many times as long as the unmutated run took.
TEST_LIMIT_FACTOR = 5

KILLED = "killed"
SURVIVED = "survived"
TIMED_OUT = "timed out"
NOT_COMPILED = "does not compile"

COMPILE_ERROR = re.compile(r"\.swift:\d+:\d+: error: ")
COMPILED = re.compile(rf"(?:Compiling|Emitting module) {MODULE}\b")
TEST_COUNT = re.compile(r"Test run with (\d+) tests?\b.* (passed|failed) after")
CRASH = re.compile(r"unexpected signal code \d+")


class MutationError(Exception):
    """The run cannot give a result that means anything."""


@dataclass(frozen=True)
class Finished:
    """What one command printed, and its exit status: None when it ran past its time limit."""

    status: int | None
    output: str


def run(arguments: Sequence[str], folder: Path, limit: float) -> Finished:
    """Run a command in ``folder``. Past ``limit`` seconds, or on an interrupt, stop it and all it started."""
    with subprocess.Popen(
        arguments,
        cwd=folder,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        errors="replace",
        start_new_session=True,
    ) as process:
        try:
            output, _ = process.communicate(timeout=limit)
        except subprocess.TimeoutExpired:
            os.killpg(process.pid, signal.SIGKILL)
            output, _ = process.communicate()
            return Finished(None, output)
        except BaseException:
            os.killpg(process.pid, signal.SIGKILL)
            raise
        return Finished(process.returncode, output)


def tarot_core_only(manifest: str) -> str:
    """Package.swift with the branch that declares every other module switched off.

    Raises:
        MutationError: the manifest does not have that branch exactly once.
    """
    if manifest.count(SWIFTUI_BRANCH) != 1:
        message = f"Package.swift must have the line {SWIFTUI_BRANCH.strip()!r} exactly once"
        raise MutationError(message)
    return manifest.replace(SWIFTUI_BRANCH, "#if false\n")


class Workspace:
    """The copy of TarotCore that is mutated, built and tested."""

    def __init__(self, package: Path, folder: Path) -> None:
        """Copy TarotCore, its tests and the manifest from ``package`` into ``folder``."""
        self.folder = folder
        self.sources = folder / "Sources" / MODULE
        self.test_limit = BUILD_LIMIT_SECONDS
        self.tests = 0
        for name in COPIED[1:]:
            shutil.copytree(package / name, folder / name)
        manifest = (package / COPIED[0]).read_text(encoding="utf-8")
        (folder / COPIED[0]).write_text(tarot_core_only(manifest), encoding="utf-8")

    def build(self) -> Finished:
        """Build TarotCore and its tests."""
        return run(["swift", "build", "--build-tests"], self.folder, BUILD_LIMIT_SECONDS)

    def test(self) -> Finished:
        """Run the tests that were just built."""
        return run(["swift", "test", "--skip-build"], self.folder, self.test_limit)

    def baseline(self) -> None:
        """Run the unmutated tests, and set the test count and the time limit from them.

        Raises:
            MutationError: they do not build, do not pass, or are zero.
        """
        built = self.build()
        if built.status != 0:
            message = f"the unmutated copy does not build:\n{built.output}"
            raise MutationError(message)
        started = time.monotonic()
        tested = self.test()
        elapsed = time.monotonic() - started
        summary = TEST_COUNT.search(tested.output)
        if tested.status != 0 or summary is None or int(summary[1]) == 0:
            message = f"the unmutated tests must pass, and must not be zero:\n{tested.output}"
            raise MutationError(message)
        self.tests = int(summary[1])
        self.test_limit = max(SHORTEST_TEST_LIMIT_SECONDS, TEST_LIMIT_FACTOR * elapsed)

    def outcome(self, file: str, changed: str) -> str:
        """Put ``changed`` in place of one source file, build and test, and put the file back.

        Raises:
            MutationError: the build or the tests ended in a way that fits no outcome.
        """
        path = self.sources / file
        original = path.read_text(encoding="utf-8")
        path.write_text(changed, encoding="utf-8")
        try:
            return self.judge()
        finally:
            path.write_text(original, encoding="utf-8")

    def judge(self) -> str:
        """The outcome of the change now in the copy."""
        built = self.build()
        if built.status is None:
            return TIMED_OUT
        if built.status != 0:
            if COMPILE_ERROR.search(built.output):
                return NOT_COMPILED
            message = f"the build failed without a compile error:\n{built.output}"
            raise MutationError(message)
        if not COMPILED.search(built.output):
            message = f"the build did not compile {MODULE} again, so its tests prove nothing:\n{built.output}"
            raise MutationError(message)
        tested = self.test()
        if tested.status is None:
            return TIMED_OUT
        summary = TEST_COUNT.search(tested.output)
        if tested.status == 0 and summary and (int(summary[1]), summary[2]) == (self.tests, "passed"):
            return SURVIVED
        if tested.status != 0 and ((summary and summary[2] == "failed") or CRASH.search(tested.output)):
            return KILLED
        message = f"the test run neither passed all {self.tests} tests nor failed one:\n{tested.output}"
        raise MutationError(message)

    def prove_faults_are_seen(self) -> None:
        """Make one deliberate fault, which the tests must catch.

        Raises:
            MutationError: the fault is not there to make, or the tests do not catch it.
        """
        source = (self.sources / FAULT_FILE).read_text(encoding="utf-8")
        if source.count(FAULT[0]) != 1:
            message = f"{FAULT_FILE} must have {FAULT[0]!r} exactly once, for the deliberate fault"
            raise MutationError(message)
        outcome = self.outcome(FAULT_FILE, source.replace(*FAULT))
        if outcome != KILLED:
            message = f"the deliberate fault in {FAULT_FILE} must be killed, but it {outcome}"
            raise MutationError(message)


def refuse_uncommitted(root: Path) -> str:
    """The commit being tested, short.

    Raises:
        MutationError: TarotCore, its tests or Package.swift differ from it.
    """
    paths = [str(PACKAGE / name) for name in COPIED]
    status = run(["git", "status", "--porcelain", "--untracked-files=all", "--", *paths], root, BUILD_LIMIT_SECONDS)
    commit = run(["git", "rev-parse", "--short", "HEAD"], root, BUILD_LIMIT_SECONDS)
    if status.status != 0 or commit.status != 0:
        message = f"git failed:\n{status.output}{commit.output}"
        raise MutationError(message)
    if status.output:
        message = f"commit these first, so that the score belongs to a commit:\n{status.output}"
        raise MutationError(message)
    return commit.output.strip()


def find(sources: Path) -> list[Mutant]:
    """Every mutant of every source file.

    Raises:
        MutationError: there are none.
    """
    found = [
        mutant
        for path in sorted(sources.glob("**/*.swift"))
        for mutant in operators.mutants(path.relative_to(sources).as_posix(), path.read_text(encoding="utf-8"))
    ]
    if not found:
        message = f"no mutants found under {sources}"
        raise MutationError(message)
    return found


def report(results: Sequence[tuple[Mutant, str]], left_out: int) -> bool:
    """Print the counts, the score and each mutant that was not killed; True if the score is high enough.

    Raises:
        MutationError: no mutant was valid.
    """
    counts = Counter(outcome for _, outcome in results)
    valid = counts[KILLED] + counts[SURVIVED] + counts[TIMED_OUT]
    print()
    for outcome in (KILLED, SURVIVED, TIMED_OUT, NOT_COMPILED):
        print(f"{outcome}: {counts[outcome]}")
    for wanted in (SURVIVED, TIMED_OUT):
        for mutant, outcome in results:
            if outcome == wanted:
                print(f"  {wanted}: {mutant.id}  {mutant.change}")
    if valid == 0:
        message = "no valid mutant, so there is no score"
        raise MutationError(message)
    print(f"score: {counts[KILLED]} of {valid} valid mutants killed ({100 * counts[KILLED] / valid:.1f}%)")
    if left_out:
        print(f"PARTIAL RUN: --only left out {left_out} mutants, so this is not the module's score")
    return 100 * counts[KILLED] >= MINIMUM_SCORE * valid


def mutate(workspace: Workspace, chosen: Sequence[Mutant]) -> list[tuple[Mutant, str]]:
    """Judge each mutant in turn, printing each outcome.

    Raises:
        MutationError: the disk is too full to go on, or an outcome cannot be read.
    """
    results: list[tuple[Mutant, str]] = []
    for number, mutant in enumerate(chosen, start=1):
        free = shutil.disk_usage(workspace.folder).free // 1_000_000
        if free < MINIMUM_FREE_MB:
            message = f"stopped after {len(results)} of {len(chosen)} mutants: {free} MB of disk free"
            raise MutationError(message)
        source = (workspace.sources / mutant.file).read_text(encoding="utf-8")
        outcome = workspace.outcome(mutant.file, mutant.apply(source))
        results.append((mutant, outcome))
        print(f"[{number}/{len(chosen)}] {outcome}: {mutant.id}  {mutant.change}", flush=True)
    return results


def interrupted(number: int, _frame: object) -> NoReturn:
    """Turn a signal into an exit, so that the temporary folder is deleted."""
    raise SystemExit(128 + number)


def main(argv: list[str] | None = None, root: Path = ROOT) -> int:
    """Entry point: run the mutants and return the process exit code."""
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0] if __doc__ else None)
    parser.add_argument("--list", action="store_true", help="print the mutants and stop")
    parser.add_argument("--only", default="", metavar="TEXT", help="run only the mutants whose id contains TEXT")
    options = parser.parse_args(argv)
    signal.signal(signal.SIGTERM, interrupted)
    signal.signal(signal.SIGHUP, interrupted)
    started = time.monotonic()
    try:
        found = find(root / PACKAGE / "Sources" / MODULE)
        chosen = [mutant for mutant in found if options.only in mutant.id]
        if options.list:
            for mutant in chosen:
                print(f"{mutant.id}  {mutant.change}")
            return 0
        commit = refuse_uncommitted(root)
        with tempfile.TemporaryDirectory(prefix="tarotcore-mutation-") as folder:
            workspace = Workspace(root / PACKAGE, Path(folder))
            workspace.baseline()
            workspace.prove_faults_are_seen()
            print(f"{MODULE} at {commit}: {workspace.tests} tests pass unmutated, and a deliberate fault fails them")
            print(f"{len(chosen)} mutants to run; tests limited to {workspace.test_limit:.0f} s each", flush=True)
            results = mutate(workspace, chosen)
        passed = report(results, len(found) - len(chosen))
    except MutationError as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    print(f"took {(time.monotonic() - started) / 60:.0f} min")
    if not passed:
        print(f"error: the score is below {MINIMUM_SCORE}%", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
