"""Tests for scripts/ci/mutation/run.py, run by pytest from scripts/check-all.sh.

A fake ``swift`` placed first on the PATH answers from the text of the copied
sources, so these tests build nothing and run on Linux too.

The checks raise AssertionError through ``expect`` rather than using bare
``assert``: the repository's lint forbids ``assert`` statements in Python.
"""

from __future__ import annotations

import contextlib
import io
import json
import os
import shutil
import signal
import sys
import tempfile
from dataclasses import dataclass
from typing import TYPE_CHECKING
from unittest import mock

# pytest puts scripts/ci, the directory above this test package, on sys.path.
from mutation import processes
from mutation import run as mutation_run

if TYPE_CHECKING:
    from collections.abc import Callable
    from pathlib import Path

MANIFEST = "// tools\n#if canImport(SwiftUI)\nlet all = 1\n#else\nlet all = 0\n#endif\nlet strict = [1]\n"
SAMPLE = "Sample.swift"
# One line of a record, before it is written as JSON.
ENTRY: dict[str, object] = {
    "id": "Sample.swift:1:14:increment-number",
    "outcome": "killed",
    "stopped_by": "",
    "seconds": 1.5,
    "helper_mb": 20.0,
    "longest_gap": 0.1,
    "lowest_available_mb": 5000.0,
}
# `sleep` in the fake outlasts every limit here; the run has to stop it.
FAKE_SWIFT = """#!{python}
import os, pathlib, signal, sys, time
code = "".join(path.read_text() for path in sorted(pathlib.Path("Sources/TarotCore").glob("*.swift")))
if sys.argv[1] == "build":
    if "broken = 11" in code:
        sys.exit("Sample.swift:1:1: error: no")
    if "full = 31" in code:
        sys.exit("error: no space left on device")
    print("Compiling TarotCore Sample.swift")
    sys.exit(0)
if "stop = 41" in code:
    os.kill(os.getppid(), signal.SIGTERM)
    time.sleep(600)
if "slow = 21" in code:
    time.sleep(600)
if "cpu = 71" in code:
    sys.exit("error: Exited with unexpected signal code 24")
if "crash = 51" in code:
    sys.exit("error: Exited with unexpected signal code 5")
if "none = 61" in code:
    print("Test run with 0 tests in 0 suites passed after 0.001 seconds.")
    sys.exit(0)
if "killed = 2" in code or "upright: .upright" in code or "red = 1" in code:
    print("Test run with 3 tests in 1 suite failed after 0.001 seconds with 1 issue.")
    sys.exit(1)
print("Test run with 3 tests in 1 suite passed after 0.001 seconds.")
"""


def expect(condition: object, message: str) -> None:
    """Fail the test with ``message`` unless ``condition`` holds."""
    if not condition:
        raise AssertionError(message)


@dataclass(frozen=True)
class Result:
    """How a run ended, and what it printed."""

    status: object
    out: str
    err: str


class Repository:
    """A repository with a small TarotCore, the fake swift, and its own temporary folder."""

    def __init__(self, folder: Path, text: str) -> None:
        """Write it in ``folder``, with ``text`` as the sample source file."""
        self.folder = folder
        self.commands = folder / "bin"
        self.commands.mkdir()
        fake = self.commands / "swift"
        fake.write_text(FAKE_SWIFT.format(python=sys.executable), encoding="utf-8")
        fake.chmod(0o755)
        self.temporary = folder / "tmp"
        self.temporary.mkdir()
        package = folder / mutation_run.PACKAGE
        sources = package / "Sources" / "TarotCore"
        sources.mkdir(parents=True)
        (package / "Tests" / "TarotCoreTests").mkdir(parents=True)
        (package / "Package.swift").write_text(MANIFEST, encoding="utf-8")
        (sources / "Orientation.swift").write_text("case .upright: .reversed\n", encoding="utf-8")
        self.text = text
        self.sample = sources / SAMPLE
        self.sample.write_text(text, encoding="utf-8")

    def run(self, *arguments: str, **settings: object) -> Result:
        """Run the mutants with limits a busy machine keeps, then check that the run left nothing behind."""
        changed = {
            "refuse_uncommitted": lambda _root: "abc1234",
            "SHORTEST_TEST_LIMIT_SECONDS": 300.0,
            "CPU_FACTOR": 1000,
            "MINIMUM_FREE_MB": 0,
        } | settings
        handlers = {number: signal.getsignal(number) for number in (signal.SIGTERM, signal.SIGHUP)}
        out, err = io.StringIO(), io.StringIO()
        status: object
        try:
            with (
                mock.patch.dict(os.environ, {"PATH": f"{self.commands}{os.pathsep}{os.environ['PATH']}"}),
                mock.patch.object(tempfile, "tempdir", str(self.temporary)),
                mock.patch.dict(vars(mutation_run), changed),
                mock.patch.multiple(
                    processes, MINIMUM_AVAILABLE_MB=0, SAMPLE_LIMIT_SECONDS=60.0, STOP_LIMIT_SECONDS=60.0
                ),
                contextlib.redirect_stdout(out),
                contextlib.redirect_stderr(err),
            ):
                status = mutation_run.main(list(arguments), self.folder)
        except SystemExit as stopped:
            status = stopped.code
        finally:
            for number, handler in handlers.items():
                signal.signal(number, handler)
        expect(self.sample.read_text(encoding="utf-8") == self.text, "the source changed")
        expect(list(self.temporary.iterdir()) == [], "the temporary folder was left behind")
        return Result(status, out.getvalue(), err.getvalue())


def refusal(action: Callable[[], object]) -> str:
    """The message of the MutationError ``action`` raises; fail the test if it raises none."""
    try:
        action()
    except mutation_run.MutationError as error:
        return str(error)
    message = "nothing was refused"
    raise AssertionError(message)


def test_each_outcome_is_told_apart_and_scored(tmp_path: Path) -> None:
    """A mutant stopped by a limit counts against the score, and one that does not compile does not count."""
    text = "let killed = 1\nlet kept = 5\nlet broken = 10\nlet crash = 50\nlet cpu = 70\n"
    result = Repository(tmp_path, text).run()
    for line in (
        "3 tests pass unmutated",
        "killed: Sample.swift:1:14:increment-number  1 -> 2",
        "killed: Sample.swift:4:13:increment-number",
        "does not compile: Sample.swift:3:14:increment-number",
        "  survived: Sample.swift:2:12:increment-number  5 -> 6",
        "  timed out (CPU time): Sample.swift:5:11:increment-number",
        "slowest mutant: ",
        "largest test helper: 0 MB, ",
        "longest sampling gap: ",
        "lowest available RAM: ",
        "Sample.swift: 2 of 4 killed, 1 do not compile",
        "score: 2 of 4 valid mutants killed (50.0%)",
    ):
        expect(line in result.out, f"{line!r} is missing from:\n{result.out}")
    expect(result.status == 1, "a score below 80% must fail")
    expect("below 80%" in result.err, result.err)


def test_a_mutant_that_hangs_times_out(tmp_path: Path) -> None:
    """The deliberate fault is left out: the hanging mutant is the only run that has the short limit."""
    repository = Repository(tmp_path, "let slow = 20\n")
    with mock.patch.object(mutation_run.Workspace, "prove_faults_are_seen"):
        result = repository.run(SHORTEST_TEST_LIMIT_SECONDS=1.0, TEST_LIMIT_FACTOR=0)
    expect("  timed out (time): Sample.swift:1:12:increment-number" in result.out, f"got {result}")
    expect("score: 0 of 1 valid" in result.out, result.out)


def test_a_high_score_passes_and_a_partial_run_says_so(tmp_path: Path) -> None:
    """``--only`` is never mistaken for the module's score."""
    result = Repository(tmp_path, "let killed = 1\nlet kept = 5\n").run("--only", "Sample.swift:1:")
    expect(result.status == 0, f"expected success, got {result}")
    expect("PARTIAL RUN: --only left out 1 mutants" in result.out, result.out)


def test_a_run_that_proves_nothing_fails(tmp_path: Path) -> None:
    """No valid mutant, no tests, or a result that cannot be read is an error and never a score."""
    cases = {
        "let broken = 10\n": "no valid mutant",
        "let full = 30\n": "without a compile error",
        "let none = 60\n": "neither passed all 3 tests",
        "let red = 1\n": "unmutated tests must pass",
        "let none = 61\n": "must not be zero",
        "let broken = 11\n": "does not build",
        "let a = b\n": "no mutants found",
    }
    for number, (text, message) in enumerate(cases.items()):
        folder = tmp_path / str(number)
        folder.mkdir()
        result = Repository(folder, text).run()
        expect(result.status == 1, f"expected failure for {text!r}, got {result}")
        expect(message in result.err, f"{message!r} is missing from: {result.err}")
        expect("score:" not in result.out, result.out)


def test_a_fault_the_tests_miss_stops_the_run(tmp_path: Path) -> None:
    """If a wrong answer passes, no later survivor or kill means anything."""
    harmless = ("case .upright: .reversed", "case .upright: .sideways")
    result = Repository(tmp_path, "let killed = 1\n").run(FAULT=harmless)
    expect(result.status == 1, "expected failure")
    expect("must be killed, but it survived" in result.err, result.err)


def test_an_interrupt_leaves_nothing_behind(tmp_path: Path) -> None:
    """The fake sends SIGTERM in the middle of a test run and then hangs; Repository.run checks what is left."""
    result = Repository(tmp_path, "let stop = 40\n").run()
    expect(result.status == 128 + signal.SIGTERM, f"exit status {result.status}")


def test_an_interrupted_run_goes_on_where_it_stopped(tmp_path: Path) -> None:
    """The second run at the same commit judges only what the first did not."""
    repository = Repository(tmp_path, "let killed = 1\nlet stop = 40\n")
    first = repository.run()
    expect("[1/2] killed" in first.out, first.out)
    second = repository.run("--only", "Sample.swift:1:")
    expect("1 judgements of this commit come from an earlier run" in second.out, second.out)
    expect("[1/1]" not in second.out, f"judged again:\n{second.out}")
    expect("score: 1 of 1 valid" in second.out, second.out)


def test_a_record_cut_off_in_its_last_line_is_used_up_to_there(tmp_path: Path) -> None:
    """The mutant of the incomplete line is judged again, and the record is whole afterwards."""
    repository = Repository(tmp_path, "let killed = 1\nlet kept = 5\n")
    repository.run()
    record = tmp_path / mutation_run.RECORDS / "abc1234.jsonl"
    whole = record.read_text(encoding="utf-8")
    for cut in (whole[:-1], whole[:-9]):
        record.write_text(cut, encoding="utf-8")
        result = repository.run()
        expect("1 judgements of this commit" in result.out, result.out)
        expect("[1/2]" not in result.out, f"judged again:\n{result.out}")
        expect("[2/2] survived" in result.out, result.out)
        mended = record.read_text(encoding="utf-8")
        expect(mended.endswith("\n"), f"the last line is not whole: {mended}")
        first, second = mended.splitlines()
        expect(first == whole.splitlines()[0], f"the whole line changed: {first}")
        expect(json.loads(second)["id"] == "Sample.swift:2:12:increment-number", f"got {second}")


def test_the_record_has_every_field(tmp_path: Path) -> None:
    """A mutant that was stopped names its limit, and one that was not has none."""
    repository = Repository(tmp_path, "let killed = 1\nlet cpu = 70\n")
    repository.run()
    lines = (tmp_path / mutation_run.RECORDS / "abc1234.jsonl").read_text(encoding="utf-8").splitlines()
    entries = [json.loads(line) for line in lines]
    expect(
        [(entry["outcome"], entry["stopped_by"]) for entry in entries]
        == [
            (mutation_run.KILLED, ""),
            (mutation_run.TIMED_OUT, mutation_run.CPU_TIME),
        ],
        f"got {entries}",
    )
    for entry in entries:
        expect(set(entry) == set(ENTRY), f"got {entry}")
        expect(entry["seconds"] > 0 and entry["longest_gap"] > 0 and entry["lowest_available_mb"] > 0, f"got {entry}")


def test_any_other_bad_line_in_the_record_is_an_error(tmp_path: Path) -> None:
    """A line of the old format, or with a field missing, added or of the wrong kind, is never guessed at."""
    repository = Repository(tmp_path, "let killed = 1\n")
    record = tmp_path / mutation_run.RECORDS / "abc1234.jsonl"
    record.parent.mkdir(parents=True)
    bad_entries: list[object] = [
        3,
        ["a", "killed"],
        {name: value for name, value in ENTRY.items() if name != "seconds"},
        {name: value for name, value in ENTRY.items() if name != "id"},
        ENTRY | {"more": 1.0},
        ENTRY | {"seconds": "1"},
        ENTRY | {"outcome": "eaten"},
        ENTRY | {"stopped_by": "time"},
        ENTRY | {"outcome": "timed out"},
        ENTRY | {"outcome": "timed out", "stopped_by": "boredom"},
    ]
    good = json.dumps(ENTRY)
    for bad in ("not JSON", *map(json.dumps, bad_entries)):
        record.write_text(f"{good}\n{bad}\n{good}\n", encoding="utf-8")
        result = repository.run()
        expect(result.status == 1, f"expected failure for {bad!r}, got {result}")
        expect("line 2 is not a judgement" in result.err, result.err)


def test_a_long_time_without_a_reading_is_a_warning(tmp_path: Path) -> None:
    """The run goes on, and the warning names the mutant."""
    warning = "without a reading during Sample.swift:1:14:increment-number"
    for name, longest, wanted in (("quiet", 0.0, True), ("busy", 1e9, False)):
        folder = tmp_path / name
        folder.mkdir()
        result = Repository(folder, "let killed = 1\n").run(LONGEST_QUIET_GAP_SECONDS=longest)
        expect(result.status == 0, f"expected success, got {result}")
        expect((warning in result.out) is wanted, result.out)


def test_a_full_disk_stops_the_run(tmp_path: Path) -> None:
    """The run stops before the next mutant, and says how far it got."""
    everything = shutil.disk_usage(tmp_path).total
    result = Repository(tmp_path, "let killed = 1\n").run(MINIMUM_FREE_MB=everything)
    expect(result.status == 1, "expected failure")
    expect("stopped after 0 of 1 mutants" in result.err, result.err)


def test_list_runs_nothing(tmp_path: Path) -> None:
    """``--list`` prints the ids and the changes."""
    result = Repository(tmp_path, "let killed = 1\n").run("--list")
    expect(result.status == 0, "expected success")
    expect(result.out == "Sample.swift:1:14:increment-number  1 -> 2\n", result.out)


def test_the_copy_keeps_the_real_manifest_but_for_one_line() -> None:
    """The compiler settings are Package.swift's own, and a manifest without the branch is refused."""
    copied = mutation_run.tarot_core_only(MANIFEST)
    expect(copied == MANIFEST.replace("canImport(SwiftUI)", "false"), copied)
    real = (mutation_run.ROOT / mutation_run.PACKAGE / "Package.swift").read_text(encoding="utf-8")
    expect("#if false\n" in mutation_run.tarot_core_only(real), "the real Package.swift has no branch to switch off")
    message = refusal(lambda: mutation_run.tarot_core_only("let package = 1\n"))
    expect("exactly once" in message, message)


def test_uncommitted_tarotcore_is_refused(tmp_path: Path) -> None:
    """A changed or new file under TarotCore stops the run; one elsewhere does not."""
    source = tmp_path / mutation_run.PACKAGE / "Sources" / "TarotCore" / SAMPLE
    source.parent.mkdir(parents=True)
    source.write_text("let a = 1\n", encoding="utf-8")
    (tmp_path / "other.txt").write_text("b\n", encoding="utf-8")
    identity = ["-c", "user.name=test", "-c", "user.email=test@example.invalid", "-c", "commit.gpgsign=false"]
    # A hook exports GIT_DIR, which would point these commands at the real repository.
    clean = {name: value for name, value in os.environ.items() if not name.startswith("GIT_")}
    with mock.patch.dict(os.environ, clean, clear=True):
        mutation_run.git(tmp_path, "init", "--quiet")
        mutation_run.git(tmp_path, "add", "Packages")
        mutation_run.git(tmp_path, *identity, "commit", "--quiet", "--message", "test: a")
        expect(mutation_run.refuse_uncommitted(tmp_path), "no commit named")
        source.with_name("New.swift").write_text("let b = 1\n", encoding="utf-8")
        message = refusal(lambda: mutation_run.refuse_uncommitted(tmp_path))
        expect("New.swift" in message, message)
