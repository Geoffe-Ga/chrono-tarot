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
import re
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


PACKAGE_SWIFT = Path(__file__).resolve().parents[3] / "Packages" / "ChronoTarotKit" / "Package.swift"


def renamed(value: object, old: str, new: str) -> object:
    """A copy of a JSON fixture with one module renamed, in its paths and as a target name."""
    return json.loads(json.dumps(value).replace(f"/{old}/", f"/{new}/").replace(f'"{old}"', f'"{new}"'))


def as_package(value: object) -> dict[str, list[dict[str, str]]]:
    """A package fixture, typed for editing."""
    if not isinstance(value, dict):
        raise TypeError(value)
    return value


def on_macos(report: object, package: object) -> coverage_gate.Outcome:
    """Run the gate as test-package.sh does on macOS, where the package declares every module."""
    return coverage_gate.evaluate(report, SOURCES, coverage_gate.declared_modules(package), every_module=True)


def test_on_macos_a_renamed_module_fails() -> None:
    """On macOS, a thresholded module renamed in Package.swift fails, and so does its new name."""
    report = renamed(fixture("pass.json"), "DrawService", "Drawing")
    outcome = on_macos(report, renamed(fixture("package_macos.json"), "DrawService", "Drawing"))
    expect(
        "DrawService has a 95% threshold but Package.swift does not declare it" in outcome.failures,
        f"expected the old name to fail, got {outcome.failures}",
    )
    expect(
        any(failure.startswith("Drawing is declared in Package.swift") for failure in outcome.failures),
        f"expected the new name to fail, got {outcome.failures}",
    )


def test_on_macos_a_removed_module_fails() -> None:
    """On macOS, a thresholded module that Package.swift no longer declares fails."""
    package = as_package(fixture("package_macos.json"))
    package["targets"] = [target for target in package["targets"] if target["name"] != "DrawService"]
    outcome = on_macos(fixture("missing_module.json"), package)
    expect(
        outcome.failures == ["DrawService has a 95% threshold but Package.swift does not declare it"],
        f"got {outcome.failures}",
    )


def test_a_new_module_with_no_threshold_and_no_exemption_fails() -> None:
    """A declared module that is neither thresholded nor listed as unmeasured fails, on any platform."""
    package = as_package(fixture("package_linux.json"))
    package["targets"].append({"name": "Complications", "type": "regular"})
    outcome = coverage_gate.evaluate(fixture("linux_pass.json"), SOURCES, coverage_gate.declared_modules(package))
    expect(
        any(failure.startswith("Complications is declared in Package.swift") for failure in outcome.failures),
        f"got {outcome.failures}",
    )


def test_the_command_line_on_macos_fails_for_a_renamed_module(tmp_path: Path) -> None:
    """``--every-module``, which test-package.sh passes on macOS, makes a renamed module fail the command."""
    report, package = tmp_path / "report.json", tmp_path / "package.json"
    report.write_text(json.dumps(renamed(fixture("pass.json"), "DrawService", "Drawing")), encoding="utf-8")
    package.write_text(json.dumps(renamed(fixture("package_macos.json"), "DrawService", "Drawing")), encoding="utf-8")
    arguments = ["--report", str(report), "--sources", str(SOURCES), "--package", str(package)]
    expect(coverage_gate.main([*arguments, "--every-module"]) == 1, "a renamed module must fail on macOS")


def test_the_gate_knows_every_module_package_swift_declares() -> None:
    """Every module in Package.swift is thresholded or listed as unmeasured, and the gate knows no other."""
    text = PACKAGE_SWIFT.read_text(encoding="utf-8")
    features = re.search(r"let features = \[(?P<names>[^\]]*)\]", text)
    expect(features is not None, "Package.swift no longer has `let features = [...]`; update this test")
    names = set(re.findall(r'\("(\w+)", \[', text))
    names |= set(re.findall(r'"(\w+)"', features["names"] if features else ""))
    known = coverage_gate.THRESHOLDS.keys() | coverage_gate.UNMEASURED
    expect(names == known, f"Package.swift declares {sorted(names)}; the gate knows {sorted(known)}")
