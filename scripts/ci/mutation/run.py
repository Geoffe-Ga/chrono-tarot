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
* timed out: the build or the tests passed a limit on time, memory or CPU time;
* does not compile: left out of the score.

Score = killed / (killed + survived + timed out). The run fails below 80%, and
when no mutant is valid. A build or test run it cannot read as one of the four
stops the run instead of being counted.

Each outcome is recorded as it comes, so running again at the same commit goes
on where an interrupted run stopped. scripts/ci/mutation/processes.py sets the
limits, and stops every process of one mutant before the next one starts.

Usage: scripts/mutation-test.sh [--list] [--only TEXT]
"""

from __future__ import annotations

import argparse
import json
import math
import re
import resource
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from collections import Counter
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import TYPE_CHECKING, NoReturn

from mutation import operators, processes

if TYPE_CHECKING:
    from collections.abc import Sequence

    from mutation.operators import Mutant

ROOT = Path(__file__).resolve().parents[3]
PACKAGE = Path("Packages") / "ChronoTarotKit"
MODULE = "TarotCore"
COPIED = ("Package.swift", f"Sources/{MODULE}", f"Tests/{MODULE}Tests")
# Ignored by git. One file of outcomes for each commit.
RECORDS = Path(".build") / "mutation"
SWIFTUI_BRANCH = "#if canImport(SwiftUI)\n"
# One wrong answer that OrientationTests must catch.
FAULT_FILE = "Orientation.swift"
FAULT = ("case .upright: .reversed", "case .upright: .upright")

MINIMUM_SCORE = 80
MINIMUM_FREE_MB = 5000
# No CPU limit: swift-build is one process that may work for long, and it runs no mutant.
BUILD_LIMITS = processes.Limits(seconds=300, memory_mb=4000)
TEST_MEMORY_MB = 1000
# The tests' CPU time, in all, may be this many times the unmutated run's, and never more than the limit below.
CPU_FACTOR = 10
MOST_CPU_SECONDS = 30
SHORTEST_TEST_LIMIT_SECONDS = 15.0
# The tests get this many times as long as the unmutated run took.
TEST_LIMIT_FACTOR = 5

KILLED = "killed"
SURVIVED = "survived"
TIMED_OUT = "timed out"
NOT_COMPILED = "does not compile"
OUTCOMES = (KILLED, SURVIVED, TIMED_OUT, NOT_COMPILED)
CPU_TIME = "CPU time"
# What can stop a mutant.
STOPS = (processes.TIME, processes.MEMORY, CPU_TIME, f"build {processes.TIME}", f"build {processes.MEMORY}")
# A longer time without a reading is worth a warning. The CPU limit and the RAM floor hold all the same.
LONGEST_QUIET_GAP_SECONDS = 1.0

COMPILE_ERROR = re.compile(r"\.swift:\d+:\d+: error: ")
COMPILED = re.compile(rf"(?:Compiling|Emitting module) {MODULE}\b")
TEST_COUNT = re.compile(r"Test run with (\d+) tests?\b.* (passed|failed) after")
CRASH = re.compile(r"unexpected signal code \d+")
# SIGXCPU: a test process used up its CPU time.
OUT_OF_CPU = re.compile(r"unexpected signal code 24\b")


class MutationError(Exception):
    """The run cannot give a result that means anything."""


@dataclass(frozen=True)
class Judgement:
    """The outcome of one mutant, and what its build and its tests used."""

    outcome: str
    # One of STOPS when it timed out, or "".
    stopped_by: str
    seconds: float
    helper_mb: float
    longest_gap: float
    lowest_available_mb: float

    @classmethod
    def read(cls, entry: dict[str, object]) -> Judgement | None:
        """The judgement a record line holds, or None unless it has every field, each of its own kind."""
        match entry:
            case {
                "outcome": str(outcome),
                "stopped_by": str(stopped_by),
                "seconds": float(seconds),
                "helper_mb": float(helper_mb),
                "longest_gap": float(longest_gap),
                "lowest_available_mb": float(lowest_available_mb),
                **others,
            } if not others and outcome in OUTCOMES:
                if stopped_by in (STOPS if outcome == TIMED_OUT else ("",)):
                    return cls(outcome, stopped_by, seconds, helper_mb, longest_gap, lowest_available_mb)
        return None

    def __str__(self) -> str:
        """The outcome, and the limit that stopped it."""
        return f"{self.outcome} ({self.stopped_by})" if self.stopped_by else self.outcome


def git(root: Path, *arguments: str) -> str:
    """What one git command prints.

    Raises:
        MutationError: it fails.
    """
    finished = subprocess.run(
        ["/usr/bin/env", "git", *arguments], cwd=root, capture_output=True, text=True, check=False
    )
    if finished.returncode != 0:
        message = f"git {arguments[0]} failed:\n{finished.stderr}"
        raise MutationError(message)
    return finished.stdout


def tarot_core_only(manifest: str) -> str:
    """Package.swift with the branch that declares every other module switched off.

    Raises:
        MutationError: the manifest does not have that branch exactly once.
    """
    if manifest.count(SWIFTUI_BRANCH) != 1:
        message = f"Package.swift must have the line {SWIFTUI_BRANCH.strip()!r} exactly once"
        raise MutationError(message)
    return manifest.replace(SWIFTUI_BRANCH, "#if false\n")


def compiled(built: processes.Finished) -> bool:
    """Whether a build that ran to its end compiled the module again; False for a compile error.

    Raises:
        MutationError: it failed in another way, or did not compile the module.
    """
    if built.status != 0:
        if COMPILE_ERROR.search(built.output):
            return False
        message = f"the build failed without a compile error:\n{built.output}"
        raise MutationError(message)
    if not COMPILED.search(built.output):
        message = f"the build did not compile {MODULE} again, so its tests prove nothing:\n{built.output}"
        raise MutationError(message)
    return True


class Workspace:
    """The copy of TarotCore that is mutated, built and tested."""

    def __init__(self, package: Path, folder: Path) -> None:
        """Copy TarotCore, its tests and the manifest from ``package`` into ``folder``."""
        self.folder = folder
        self.sources = folder / "Sources" / MODULE
        self.test_limits = processes.Limits(BUILD_LIMITS.seconds, TEST_MEMORY_MB, MOST_CPU_SECONDS)
        self.tests = 0
        for name in COPIED[1:]:
            shutil.copytree(package / name, folder / name)
        manifest = (package / COPIED[0]).read_text(encoding="utf-8")
        (folder / COPIED[0]).write_text(tarot_core_only(manifest), encoding="utf-8")

    def build(self) -> processes.Finished:
        """Build TarotCore and its tests."""
        return processes.run(["swift", "build", "--build-tests"], self.folder, BUILD_LIMITS)

    def test(self) -> processes.Finished:
        """Run the tests that were just built."""
        return processes.run(["swift", "test", "--skip-build"], self.folder, self.test_limits)

    def baseline(self) -> None:
        """Run the unmutated tests, and set the test count and the time limit from them.

        Raises:
            MutationError: they do not build, do not pass, or are zero.
        """
        built = self.build()
        if built.status != 0:
            message = f"the unmutated copy does not build:\n{built.output}"
            raise MutationError(message)
        started, used = time.monotonic(), children_cpu_seconds()
        tested = self.test()
        elapsed, cpu = time.monotonic() - started, children_cpu_seconds() - used
        summary = TEST_COUNT.search(tested.output)
        if tested.status != 0 or summary is None or int(summary[1]) == 0:
            message = f"the unmutated tests must pass, and must not be zero:\n{tested.output}"
            raise MutationError(message)
        self.tests = int(summary[1])
        self.test_limits = processes.Limits(
            max(SHORTEST_TEST_LIMIT_SECONDS, TEST_LIMIT_FACTOR * elapsed),
            TEST_MEMORY_MB,
            min(MOST_CPU_SECONDS, math.ceil(CPU_FACTOR * cpu)),
        )

    def judgement(self, file: str, changed: str) -> Judgement:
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

    def judge(self) -> Judgement:
        """Build and test the change now in the copy."""
        started = time.monotonic()
        built = self.build()
        runs = [built]
        if built.stopped_by:
            outcome, stopped_by = TIMED_OUT, f"build {built.stopped_by}"
        elif not compiled(built):
            outcome, stopped_by = NOT_COMPILED, ""
        else:
            tested = self.test()
            runs.append(tested)
            outcome, stopped_by = self.verdict(tested)
        readings = [finished.readings for finished in runs]
        available = [each.lowest_available_mb for each in readings if each.lowest_available_mb is not None]
        return Judgement(
            outcome,
            stopped_by,
            seconds=time.monotonic() - started,
            helper_mb=float(max(each.helper_mb for each in readings)),
            longest_gap=max(each.longest_gap for each in readings),
            lowest_available_mb=min(available or [processes.available_mb()]),
        )

    def verdict(self, tested: processes.Finished) -> tuple[str, str]:
        """The outcome of a test run, and the limit that stopped it or "".

        Raises:
            MutationError: it ended in a way that fits no outcome.
        """
        if tested.stopped_by:
            return TIMED_OUT, tested.stopped_by
        if OUT_OF_CPU.search(tested.output):
            return TIMED_OUT, CPU_TIME
        summary = TEST_COUNT.search(tested.output)
        if tested.status == 0 and summary and (int(summary[1]), summary[2]) == (self.tests, "passed"):
            return SURVIVED, ""
        if tested.status != 0 and ((summary and summary[2] == "failed") or CRASH.search(tested.output)):
            return KILLED, ""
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
        outcome = self.judgement(FAULT_FILE, source.replace(*FAULT)).outcome
        if outcome != KILLED:
            message = f"the deliberate fault in {FAULT_FILE} must be killed, but it {outcome}"
            raise MutationError(message)


def children_cpu_seconds() -> float:
    """The CPU time of every command this script has run so far, with the processes they waited for."""
    used = resource.getrusage(resource.RUSAGE_CHILDREN)
    return used.ru_utime + used.ru_stime


def refuse_uncommitted(root: Path) -> str:
    """The commit being tested.

    Raises:
        MutationError: TarotCore, its tests, Package.swift or this tool differ from it.
    """
    paths = [*(str(PACKAGE / name) for name in COPIED), "scripts/ci/mutation"]
    changed = git(root, "status", "--porcelain", "--untracked-files=all", "--", *paths)
    if changed:
        message = f"commit these first, so that the score belongs to a commit:\n{changed}"
        raise MutationError(message)
    return git(root, "rev-parse", "HEAD").strip()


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


def report(results: Sequence[tuple[Mutant, Judgement]], left_out: int) -> bool:
    """Print the counts, the score and each mutant that was not killed; True if the score is high enough.

    Raises:
        MutationError: no mutant was valid.
    """
    counts = Counter(judged.outcome for _, judged in results)
    valid = counts[KILLED] + counts[SURVIVED] + counts[TIMED_OUT]
    print()
    for file in sorted({mutant.file for mutant, _ in results}):
        own = Counter(judged.outcome for mutant, judged in results if mutant.file == file)
        print(f"{file}: {own[KILLED]} of {own.total() - own[NOT_COMPILED]} killed, {own[NOT_COMPILED]} do not compile")
    print()
    for outcome in OUTCOMES:
        print(f"{outcome}: {counts[outcome]}")
    for wanted in (SURVIVED, TIMED_OUT):
        for mutant, judged in results:
            if judged.outcome == wanted:
                print(f"  {judged}: {mutant.id}  {mutant.change}")
    print()
    for label, value, mutant in extremes(results):
        print(f"{label}: {value}, {mutant.id}")
    if valid == 0:
        message = "no valid mutant, so there is no score"
        raise MutationError(message)
    print(f"score: {counts[KILLED]} of {valid} valid mutants killed ({100 * counts[KILLED] / valid:.1f}%)")
    if left_out:
        print(f"PARTIAL RUN: --only left out {left_out} mutants, so this is not the module's score")
    return 100 * counts[KILLED] >= MINIMUM_SCORE * valid


def extremes(results: Sequence[tuple[Mutant, Judgement]]) -> list[tuple[str, str, Mutant]]:
    """The worst reading of each kind over all the mutants, and the mutant it was read on."""
    if not results:
        return []
    slowest, slow = max(results, key=lambda result: result[1].seconds)
    largest, large = max(results, key=lambda result: result[1].helper_mb)
    quietest, quiet = max(results, key=lambda result: result[1].longest_gap)
    tightest, tight = min(results, key=lambda result: result[1].lowest_available_mb)
    return [
        ("slowest mutant", f"{slow.seconds:.1f} s", slowest),
        ("largest test helper", f"{large.helper_mb:.0f} MB", largest),
        ("longest sampling gap", f"{quiet.longest_gap:.2f} s", quietest),
        ("lowest available RAM", f"{tight.lowest_available_mb:.0f} MB", tightest),
    ]


def recorded(record: Path) -> dict[str, Judgement]:
    """The judgements an earlier run of this commit recorded, by mutant id.

    A crash can cut the last line off. It is dropped from the file, and its
    mutant is judged again.

    Raises:
        MutationError: any other line is not a judgement.
    """
    if not record.exists():
        return {}
    text = record.read_text(encoding="utf-8")
    whole = text[: text.rfind("\n") + 1]
    if whole != text:
        record.write_text(whole, encoding="utf-8")
    known: dict[str, Judgement] = {}
    for number, line in enumerate(whole.splitlines(), start=1):
        try:
            entry = json.loads(line)
        except json.JSONDecodeError:
            entry = None
        name = entry.pop("id", None) if isinstance(entry, dict) else None
        judged = Judgement.read(entry) if isinstance(entry, dict) else None
        if not isinstance(name, str) or judged is None:
            message = f"{record} line {number} is not a judgement, so delete the file to start again: {line}"
            raise MutationError(message)
        known[name] = judged
    return known


def mutate(workspace: Workspace, chosen: Sequence[Mutant], record: Path) -> list[tuple[Mutant, Judgement]]:
    """Judge each mutant in turn, printing each judgement and adding it to ``record``.

    A mutant already in ``record`` is not judged again, so an interrupted run
    goes on where it stopped.

    Raises:
        MutationError: the disk is too full to go on, or an outcome cannot be read.
    """
    known = recorded(record)
    if known:
        print(f"{len(known)} judgements of this commit come from an earlier run: {record}", flush=True)
    results: list[tuple[Mutant, Judgement]] = []
    record.parent.mkdir(parents=True, exist_ok=True)
    with record.open("a", encoding="utf-8") as lines:
        for number, mutant in enumerate(chosen, start=1):
            if mutant.id in known:
                results.append((mutant, known[mutant.id]))
                continue
            free = shutil.disk_usage(workspace.folder).free // processes.MEGABYTE
            if free < MINIMUM_FREE_MB:
                message = f"stopped after {len(results)} of {len(chosen)} mutants: {free} MB of disk free"
                raise MutationError(message)
            source = (workspace.sources / mutant.file).read_text(encoding="utf-8")
            judged = workspace.judgement(mutant.file, mutant.apply(source))
            results.append((mutant, judged))
            print(json.dumps({"id": mutant.id} | asdict(judged)), file=lines, flush=True)
            used = f"{judged.seconds:.1f} s, helper {judged.helper_mb:.0f} MB"
            print(f"[{number}/{len(chosen)}] {judged}: {mutant.id}  {mutant.change}  ({used})", flush=True)
            if judged.longest_gap > LONGEST_QUIET_GAP_SECONDS:
                print(f"warning: {judged.longest_gap:.2f} s without a reading during {mutant.id}", flush=True)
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
            print(
                f"{MODULE} at {commit[:7]}: {workspace.tests} tests pass unmutated, and a deliberate fault fails them"
            )
            print(f"{len(chosen)} mutants to run; tests limited to {workspace.test_limits}", flush=True)
            results = mutate(workspace, chosen, root / RECORDS / f"{commit}.jsonl")
        passed = report(results, len(found) - len(chosen))
    except (MutationError, processes.ProcessError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    print(f"took {(time.monotonic() - started) / 60:.0f} min")
    if not passed:
        print(f"error: the score is below {MINIMUM_SCORE}%", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
