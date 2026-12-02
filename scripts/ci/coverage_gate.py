#!/usr/bin/env python3
"""Enforce the per-module line coverage thresholds of docs/SPEC.md 12.3.

scripts/test-package.sh runs this after ``swift test --enable-code-coverage``.
It reads the llvm-cov export that SwiftPM writes, adds up executable and
covered lines per module by source path (``Sources/<Module>/``), and fails when
a module is below its threshold. Test files, the generated test runner, and
anything outside the package's ``Sources`` directory are not counted.

It never passes for want of data. It fails when:

* no file in the report is under ``Sources`` at all, which is what a path
  mismatch looks like (``/var`` against ``/private/var``, or a container path
  against a host path), or
* a module the package declares here and that has a threshold is missing from
  the report, or has no executable lines: a 100% of nothing proves nothing.

A module with a threshold that the package does not declare on this platform
(on Linux, everything but TarotCore) is listed as not built here. CI's macOS
job measures it. Modules without a threshold (views, the shell, the design
system: docs/SPEC.md 12.3 "not measured") are reported, never enforced.

The thresholds are QE-9's: they are never lowered to merge.

Usage: scripts/ci/coverage_gate.py --report CODECOV.json --sources DIR --package PACKAGE.json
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
    "DrawService": 95,
    "DrawFeature": 95,
    "ReferenceFeature": 95,
    "JournalFeature": 95,
    "DecksFeature": 95,
}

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


def evaluate(report: object, sources: Path, declared: Iterable[str]) -> Outcome:
    """Apply the thresholds to a report, for the modules the package declares here.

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
    for module in sorted(built | THRESHOLDS.keys()):
        lines = totals.get(module)
        threshold = THRESHOLDS.get(module)
        if module not in built:
            outcome.report.append(f"  {module:<18} not built on this platform; CI's macOS job measures it")
            continue
        if threshold is None:
            measured = f"{lines.percent_text():>8}  ({lines.covered}/{lines.count} lines)" if lines else "no lines"
            outcome.report.append(f"  {module:<18} {measured}  reported only: no threshold (docs/SPEC.md 12.3)")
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
    options = arguments.parse_args(argv)
    try:
        declared = declared_modules(_load(options.package))
        outcome = evaluate(_load(options.report), options.sources, declared)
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
