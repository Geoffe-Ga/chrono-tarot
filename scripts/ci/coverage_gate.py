#!/usr/bin/env python3
"""Enforce the per-module line coverage thresholds of docs/SPEC.md 12.3.

scripts/test-package.sh runs this after ``swift test --enable-code-coverage``.
It reads an llvm-cov export, adds up executable and covered lines per module
by source path (``Sources/<Module>/``), and fails when a module is below its
threshold. On macOS test-package.sh makes that export itself, over every test
binary the run built (#223); on Linux it is the one SwiftPM writes. Test files, the generated test runner, and
anything outside the package's ``Sources`` directory are not counted.

It never passes for want of data. It fails when:

* no file in the report is under ``Sources`` at all, which is what a path
  mismatch looks like (``/var`` against ``/private/var``, or a container path
  against a host path), or
* a module the package declares here and that has a threshold is missing from
  the report, or has no executable lines: a 100% of nothing proves nothing.

Every module the package declares must have a threshold or be in
``UNMEASURED`` (the shell and the design system: docs/SPEC.md 12.3 "not
measured"), which are reported and never enforced. So a new or renamed module
cannot go unmeasured.

On macOS the package declares every module, and test-package.sh passes
``--every-module``: then a thresholded module the package does not declare
fails, because it was renamed or removed. On Linux, where only TarotCore is
declared, the others are listed as not built here, and CI's macOS job
measures them.

The thresholds are QE-9's: they are never lowered to merge.

Usage: scripts/ci/coverage_gate.py --report CODECOV.json --sources DIR --package PACKAGE.json [--every-module]
"""

from __future__ import annotations

import argparse
import json
import sys
from dataclasses import dataclass, field
from pathlib import Path
from typing import TYPE_CHECKING, Any

if TYPE_CHECKING:
    from collections.abc import Iterable

# docs/SPEC.md 12.3. Domain 100%; services and feature models at least 95%.
THRESHOLDS: dict[str, int] = {
    "TarotCore": 100,
    "DeckLibrary": 95,
    "Journal": 95,
    "DeckStore": 95,
    "Settings": 95,
    "DrawService": 95,
    "DrawFeature": 95,
    "ReferenceFeature": 95,
    "JournalFeature": 95,
    "DecksFeature": 95,
    # The widget's timeline and views (docs/adr/0028), held to the feature
    # models' bar.
    "Widgets": 95,
    # The test doubles the test targets share. A double no test exercises is
    # dead, and a double that is wrong makes every test that uses it wrong.
    "TestSupport": 100,
}

# Modules docs/SPEC.md 12.3 does not measure: the shell that composes the
# features, and the design system's views and tokens. Reported, never enforced.
UNMEASURED: frozenset[str] = frozenset({"AppShell", "DesignSystem"})

REPORT_TYPE = "llvm.coverage.json.export"


class ReportError(Exception):
    """The report or the package description is not in the expected shape."""


@dataclass
class Lines:
    """Executable and covered lines of one module."""

    count: int = 0
    covered: int = 0

    def percent_text(self) -> str:
        """The percentage, rounded down to two places, so a value below 100 never prints as 100."""
        hundredths = self.covered * 10000 // self.count if self.count else 0
        return f"{hundredths // 100}.{hundredths % 100:02d}%"

    def meets(self, threshold: int) -> bool:
        """Whether the covered share is at least ``threshold`` percent, in exact integer arithmetic."""
        return self.count > 0 and self.covered * 100 >= threshold * self.count


@dataclass
class Outcome:
    """What the gate found: lines to print, and failures (empty when it passes)."""

    report: list[str] = field(default_factory=list)
    failures: list[str] = field(default_factory=list)


def _object(value: object, what: str) -> dict[str, Any]:
    if not isinstance(value, dict):
        message = f"{what} is not a JSON object"
        raise ReportError(message)
    return value


def _array(value: object, what: str) -> list[Any]:
    if not isinstance(value, list):
        message = f"{what} is not a JSON array"
        raise ReportError(message)
    return value


def module_lines(report: object, sources: Path) -> tuple[dict[str, Lines], list[str]]:
    """Add up lines per module under ``sources``; also return every filename seen.

    Raises:
        ReportError: the report is not an llvm-cov JSON export.
    """
    root = _object(report, "the report")
    if root.get("type") != REPORT_TYPE:
        message = f"the report's type is {root.get('type')!r}, expected {REPORT_TYPE!r}"
        raise ReportError(message)
    data = _array(root.get("data"), "the report's data")
    if not data:
        message = "the report's data is empty"
        raise ReportError(message)
    sources = sources.resolve()
    totals: dict[str, Lines] = {}
    seen: list[str] = []
    for item in _array(_object(data[0], "data[0]").get("files"), "data[0].files"):
        entry = _object(item, "a file entry")
        filename = str(entry.get("filename"))
        seen.append(filename)
        path = Path(filename).resolve()
        if sources not in path.parents:
            continue
        lines = _object(_object(entry.get("summary"), f"{filename} summary").get("lines"), f"{filename} lines")
        count, covered = lines.get("count"), lines.get("covered")
        if not isinstance(count, int) or not isinstance(covered, int):
            message = f"{filename}: summary.lines.count and .covered must be integers"
            raise ReportError(message)
        total = totals.setdefault(path.relative_to(sources).parts[0], Lines())
        total.count += count
        total.covered += covered
    return totals, seen


def declared_modules(package: object) -> set[str]:
    """The regular (non-test) targets in ``swift package dump-package`` output.

    Raises:
        ReportError: the description has no targets.
    """
    targets = _array(_object(package, "the package description").get("targets"), "the package's targets")
    names = {
        str(target.get("name"))
        for target in (_object(item, "a target") for item in targets)
        if target.get("type") == "regular"
    }
    if not names:
        message = "the package description declares no regular targets"
        raise ReportError(message)
    return names


def declaration_failures(built: set[str], *, every_module: bool) -> list[str]:
    """Modules the gate does not know, and, with ``every_module``, thresholded modules the package lacks."""
    failures = [
        f"{module} is declared in Package.swift but has no threshold and is not in UNMEASURED; add it to one "
        "of them in scripts/ci/coverage_gate.py (docs/SPEC.md 12.3)"
        for module in sorted(built - THRESHOLDS.keys() - UNMEASURED)
    ]
    if every_module:
        failures += [
            f"{module} has a {THRESHOLDS[module]}% threshold but Package.swift does not declare it"
            for module in sorted(THRESHOLDS.keys() - built)
        ]
    return failures


def evaluate(report: object, sources: Path, declared: Iterable[str], *, every_module: bool = False) -> Outcome:
    """Apply the thresholds to a report, for the modules the package declares here.

    Every declared module must have a threshold or be in ``UNMEASURED``, so a
    new or renamed module cannot go unmeasured. With ``every_module`` (macOS,
    where the package declares all of its modules), every thresholded module
    must also be declared, so a removed or renamed one fails instead of being
    listed as not built.

    Raises:
        ReportError: the report is not an llvm-cov JSON export.
    """
    totals, seen = module_lines(report, sources)
    built = set(declared)
    outcome = Outcome()
    if not totals:
        first = seen[0] if seen else "none"
        outcome.failures.append(
            f"no file in the coverage report is under {sources.resolve()}; the report's paths do not match "
            f"this checkout (first file in the report: {first})",
        )
        return outcome
    outcome.failures += declaration_failures(built, every_module=every_module)
    for module in sorted(built | THRESHOLDS.keys()):
        lines = totals.get(module)
        threshold = THRESHOLDS.get(module)
        if module not in built and every_module:
            continue
        if module not in built:
            outcome.report.append(f"  {module:<18} not built on this platform; CI's macOS job measures it")
            continue
        if threshold is None and module in UNMEASURED:
            measured = f"{lines.percent_text():>8}  ({lines.covered}/{lines.count} lines)" if lines else "no lines"
            outcome.report.append(f"  {module:<18} {measured}  reported only: no threshold (docs/SPEC.md 12.3)")
            continue
        if threshold is None:
            # Neither thresholded nor unmeasured: already a failure above.
            continue
        if lines is None:
            outcome.failures.append(f"{module} has a {threshold}% threshold and is missing from the coverage report")
            continue
        verdict = "meets" if lines.meets(threshold) else "BELOW"
        outcome.report.append(
            f"  {module:<18} {lines.percent_text():>8}  ({lines.covered}/{lines.count} lines)  "
            f"{verdict} its {threshold}% threshold",
        )
        if lines.count == 0:
            outcome.failures.append(
                f"{module} has no executable lines, so its {threshold}% threshold would pass on nothing",
            )
        elif not lines.meets(threshold):
            outcome.failures.append(
                f"{module} covers {lines.percent_text()} of its lines, below its {threshold}% threshold",
            )
    return outcome


def _load(path: Path) -> object:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        message = f"cannot read {path}: {error}"
        raise ReportError(message) from error


def main(argv: list[str] | None = None) -> int:
    """Entry point: print the per-module coverage and return the process exit code."""
    arguments = argparse.ArgumentParser(description=__doc__.splitlines()[0] if __doc__ else None)
    arguments.add_argument("--report", type=Path, required=True, help="llvm-cov JSON export from swift test")
    arguments.add_argument("--sources", type=Path, required=True, help="the package's Sources directory")
    arguments.add_argument("--package", type=Path, required=True, help="swift package dump-package output")
    arguments.add_argument(
        "--every-module",
        action="store_true",
        help="the package declares every module here (macOS): a thresholded module it does not declare fails",
    )
    options = arguments.parse_args(argv)
    try:
        declared = declared_modules(_load(options.package))
        outcome = evaluate(_load(options.report), options.sources, declared, every_module=options.every_module)
    except ReportError as error:
        print(f"Coverage gate failed: {error}", file=sys.stderr)
        return 1
    print("Line coverage by module (thresholds from docs/SPEC.md 12.3, enforced):")
    for line in outcome.report:
        print(line)
    if outcome.failures:
        print(f"Coverage gate failed ({len(outcome.failures)}):", file=sys.stderr)
        for failure in outcome.failures:
            print(f"  {failure}", file=sys.stderr)
        return 1
    print("Coverage gate passed: every module built here meets its threshold.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
