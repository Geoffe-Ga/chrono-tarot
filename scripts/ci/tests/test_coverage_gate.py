"""Tests for scripts/ci/coverage_gate.py, run by pytest from scripts/check-all.sh.

Each test reads a committed fixture in scripts/ci/tests/fixtures/coverage/: a small
llvm-cov JSON export whose files sit under ``/checkout/Packages/ChronoTarotKit``,
and the ``swift package dump-package`` output for macOS (every module) or Linux
(TarotCore only). The fixtures also hold a test file and the generated test
runner at 0%, which would sink TarotCore below 100% if they were counted.

The checks raise AssertionError through ``expect`` rather than using bare
``assert``: the repository's lint forbids ``assert`` statements in Python.
"""

from __future__ import annotations

import json
from pathlib import Path

# pytest puts scripts/ci, the directory above this test package, on sys.path.
import coverage_gate

FIXTURES = Path(__file__).resolve().parent / "fixtures" / "coverage"
SOURCES = Path("/checkout/Packages/ChronoTarotKit/Sources")


def expect(condition: object, message: str) -> None:
    """Fail the test with ``message`` unless ``condition`` holds."""
    if not condition:
        raise AssertionError(message)


def fixture(name: str) -> object:
    """Load one committed fixture."""
    return json.loads((FIXTURES / name).read_text(encoding="utf-8"))


def gate(report: str, package: str = "package_macos.json") -> coverage_gate.Outcome:
    """Run the gate on a report fixture, for the modules a package fixture declares."""
    return coverage_gate.evaluate(fixture(report), SOURCES, coverage_gate.declared_modules(fixture(package)))


def run_main(report: str, package: str = "package_macos.json") -> int:
    """Run the command line the way scripts/test-package.sh does; return the exit code."""
    return coverage_gate.main(
        ["--report", str(FIXTURES / report), "--sources", str(SOURCES), "--package", str(FIXTURES / package)],
    )


def test_passes_when_every_module_meets_its_threshold() -> None:
    """Passes when every module meets its threshold."""
    outcome = gate("pass.json")
    expect(outcome.failures == [], f"expected no failures, got {outcome.failures}")
    expect(run_main("pass.json") == 0, "the command line should exit 0")


def test_fails_when_tarotcore_is_below_100_percent() -> None:
    """Fails when tarotcore is below 100 percent."""
    outcome = gate("tarotcore_99.json")
    expect(
        outcome.failures == ["TarotCore covers 99.00% of its lines, below its 100% threshold"],
        f"expected TarotCore named with 99.00% and 100%, got {outcome.failures}",
    )
    expect(run_main("tarotcore_99.json") == 1, "the command line should exit 1")


def test_fails_when_a_thresholded_module_is_missing_from_the_report() -> None:
    """Fails when a thresholded module is missing from the report."""
    outcome = gate("missing_module.json")
    expect(
        outcome.failures == ["DrawService has a 95% threshold and is missing from the coverage report"],
        f"expected DrawService reported missing, got {outcome.failures}",
    )
    expect(run_main("missing_module.json") == 1, "the command line should exit 1")


def test_fails_when_a_thresholded_module_has_no_executable_lines() -> None:
    """Fails when a thresholded module has no executable lines."""
    outcome = gate("tarotcore_no_lines.json")
    expect(
        outcome.failures == ["TarotCore has no executable lines, so its 100% threshold would pass on nothing"],
        f"expected TarotCore's empty module to fail, got {outcome.failures}",
    )


def test_fails_when_no_file_in_the_report_is_under_sources() -> None:
    """Fails when no file in the report is under sources."""
    outcome = gate("path_mismatch.json")
    expect(len(outcome.failures) == 1, f"expected one failure, got {outcome.failures}")
    expect(
        "paths do not match this checkout" in outcome.failures[0] and "/container/workspace/" in outcome.failures[0],
        f"expected a path mismatch naming the report's path, got {outcome.failures}",
    )
    expect(run_main("path_mismatch.json") == 1, "the command line should exit 1")


def test_ignores_test_files_and_the_generated_runner() -> None:
    """Ignores test files and the generated runner."""
    totals, _ = coverage_gate.module_lines(fixture("pass.json"), SOURCES)
    expect(
        set(totals) == {*coverage_gate.THRESHOLDS, "AppShell"},
        f"expected only modules under Sources, got {sorted(totals)}",
    )
    expect(totals["TarotCore"] == coverage_gate.Lines(count=100, covered=100), "TarotCore must not count its tests")


def test_on_linux_only_the_declared_modules_are_enforced() -> None:
    """On linux only the declared modules are enforced."""
    outcome = gate("linux_pass.json", "package_linux.json")
    expect(outcome.failures == [], f"expected no failures, got {outcome.failures}")
    not_built = [line for line in outcome.report if "not built on this platform" in line]
    expect(len(not_built) == len(coverage_gate.THRESHOLDS) - 1, f"expected the others listed, got {outcome.report}")


def test_a_value_just_below_the_threshold_never_prints_as_meeting_it() -> None:
    """A value just below the threshold never prints as meeting it."""
    lines = coverage_gate.Lines(count=10000, covered=9999)
    expect(lines.percent_text() == "99.99%", f"got {lines.percent_text()}")
    expect(not lines.meets(100), "99.99% must not meet 100%")
    expect(coverage_gate.Lines(count=20, covered=19).meets(95), "exactly 95% meets 95%")


def test_a_report_of_another_format_fails() -> None:
    """A report of another format fails."""
    expect(run_main("package_macos.json") == 1, "a file that is not an llvm-cov export must fail the gate")
