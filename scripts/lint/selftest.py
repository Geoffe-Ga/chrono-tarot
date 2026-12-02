#!/usr/bin/env python3
"""Prove that the Swift lint configuration does what docs/linting.md says.

The fixtures under scripts/lint/fixtures are Swift files stored with a
``.fixture`` suffix, so the ordinary lint pass never sees them. This script
copies them into a scratch tree laid out like the real project, runs the
pinned SwiftLint and SwiftFormat over that tree, and checks three things:

1. Every line tagged ``// expect: rule_a, rule_b`` raises exactly those rules.
2. No project rule (a ``custom_rules`` entry) fires on an untagged line.
3. A fixture with no ``expect`` tags is clean under both tools, which shows
   that SwiftFormat's output never trips SwiftLint.

SwiftLint runs with a decoy ``swift`` first on ``PATH``. The runner must not
care what Swift the host has: the first CI run failed because the runner image
had a toolchain the pinned binary could not link against.

Usage: scripts/lint/selftest.py
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FIXTURES = ROOT / "scripts" / "lint" / "fixtures"
SCRATCH = ROOT / ".lint-selftest"
FIXTURE_SUFFIX = ".fixture"
EXPECT_TAG = re.compile(r"//\s*expect:\s*(?P<rules>[a-z_,\s]+?)\s*$")
CUSTOM_RULE_KEY = re.compile(r"^  (?P<name>[a-z_]+):\s*$")


@dataclass(frozen=True, order=True)
class Finding:
    """One rule raised on one line of one file."""

    path: str
    line: int
    rule: str

    def __str__(self) -> str:
        """Render as ``path:line: rule``, the form editors turn into a link."""
        return f"{self.path}:{self.line}: {self.rule}"


def custom_rule_names() -> frozenset[str]:
    """Return the names of the project rules defined in .swiftlint.yml."""
    names: set[str] = set()
    in_custom_rules = False
    for line in (ROOT / ".swiftlint.yml").read_text(encoding="utf-8").splitlines():
        if line.startswith("custom_rules:"):
            in_custom_rules = True
        elif in_custom_rules and (match := CUSTOM_RULE_KEY.match(line)):
            names.add(match["name"])
        elif in_custom_rules and line and not line.startswith((" ", "#")):
            in_custom_rules = False
    return frozenset(names)


def build_scratch_tree() -> list[Path]:
    """Copy each fixture into SCRATCH without its suffix; return the Swift files."""
    if SCRATCH.exists():
        shutil.rmtree(SCRATCH)
    swift_files: list[Path] = []
    for fixture in sorted(FIXTURES.rglob(f"*{FIXTURE_SUFFIX}")):
        target = SCRATCH / fixture.relative_to(FIXTURES).with_suffix("")
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(fixture, target)
        if target.suffix == ".swift":
            swift_files.append(target)
    return swift_files


def expected_findings(swift_files: list[Path]) -> set[Finding]:
    """Read the ``expect:`` tags out of the scratch tree."""
    expected: set[Finding] = set()
    for path in swift_files:
        relative = path.relative_to(SCRATCH).as_posix()
        for number, text in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
            if match := EXPECT_TAG.search(text):
                for rule in match["rules"].split(","):
                    expected.add(Finding(relative, number, rule.strip()))
    return expected


def path_with_decoy_swift(directory: Path) -> str:
    """Return a ``PATH`` whose first entry holds a ``swift`` that always fails."""
    decoy = directory / "swift"
    decoy.write_text("#!/bin/sh\nexit 1\n", encoding="utf-8")
    decoy.chmod(0o755)
    return f"{directory}{os.pathsep}{os.environ['PATH']}"


def run_swiftlint() -> set[Finding]:
    """Lint the scratch tree and return every finding SwiftLint reports."""
    with tempfile.TemporaryDirectory() as decoy_directory:
        result = subprocess.run(
            [
                str(ROOT / "scripts" / "tools" / "swiftlint.sh"),
                "lint",
                "--quiet",
                "--reporter",
                "json",
                str(SCRATCH),
            ],
            capture_output=True,
            text=True,
            check=False,
            env={**os.environ, "PATH": path_with_decoy_swift(Path(decoy_directory))},
        )
    try:
        violations = json.loads(result.stdout)
    except json.JSONDecodeError:
        sys.exit(f"SwiftLint did not return JSON.\nstdout: {result.stdout}\nstderr: {result.stderr}")
    return {
        Finding(
            Path(violation["file"]).relative_to(SCRATCH).as_posix(),
            int(violation["line"]),
            str(violation["rule_id"]),
        )
        for violation in violations
    }


def unformatted_files(clean_files: list[Path]) -> list[str]:
    """Return SwiftFormat's complaints about files that must already be formatted."""
    if not clean_files:
        return []
    result = subprocess.run(
        [
            str(ROOT / ".tools" / "bin" / "swiftformat"),
            *[str(path) for path in clean_files],
            "--config",
            str(ROOT / ".swiftformat"),
            "--lint",
            "--quiet",
        ],
        capture_output=True,
        text=True,
        check=False,
    )
    if result.returncode == 0:
        return []
    return [line.replace(f"{SCRATCH}/", "") for line in result.stderr.splitlines() if line.strip()]


def check() -> list[str]:
    """Run every check and return the list of failures, empty when all pass."""
    project_rules = custom_rule_names()
    swift_files = build_scratch_tree()
    expected = expected_findings(swift_files)
    actual = run_swiftlint()

    tagged_paths = {finding.path for finding in expected}
    clean_files = [path for path in swift_files if path.relative_to(SCRATCH).as_posix() not in tagged_paths]

    failures: list[str] = []
    failures += [f"expected but not raised: {finding}" for finding in sorted(expected - actual)]
    failures += [
        f"project rule fired where nothing was expected: {finding}"
        for finding in sorted(actual - expected)
        if finding.rule in project_rules
    ]
    failures += [
        f"clean fixture is not clean: {finding}" for finding in sorted(actual) if finding.path not in tagged_paths
    ]
    failures += [f"clean fixture is not formatted: {line}" for line in unformatted_files(clean_files)]
    failures += [
        f"project rule has no fixture line: {rule}"
        for rule in sorted(project_rules - {finding.rule for finding in expected})
    ]
    return failures


def main() -> int:
    """Entry point: print the outcome and return the process exit code."""
    try:
        failures = check()
    finally:
        shutil.rmtree(SCRATCH, ignore_errors=True)
    if failures:
        print(f"Lint self-test failed ({len(failures)}):", file=sys.stderr)
        for failure in failures:
            print(f"  {failure}", file=sys.stderr)
        return 1
    print("Lint self-test passed: every project rule fires, and the clean fixtures pass both tools.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
