#!/usr/bin/env python3
"""Name the test binaries a `swift test` run built, for one llvm-cov export over all of them.

scripts/test-package.sh runs this on macOS after ``swift test
--enable-code-coverage`` and passes every binary it prints to ``llvm-cov
export`` (#223). SwiftPM's build systems lay the binaries out differently:

* the native build system links every test target into one bundle,
  ``<Package>PackageTests.xctest``;
* Swift Build, the default from Swift 6.4, makes a bundle per test target,
  ``<Target>.xctest``.

SwiftPM 6.4.0 to 6.4.3 exports coverage from one of those bundles at a time
into the same file, so its report holds only the last bundle's modules
(swift-package-manager #10725, fixed in 6.4.4). The export has to name them all.

Only the test targets the package declares count, so a bundle an earlier build
left behind, for a test target since renamed or removed, is never measured.
It prints one bundle per declared test target when every one of them exists,
or else the combined bundle. It fails, rather than measure part of the tests,
when neither is complete.

Usage: scripts/ci/coverage_binaries.py --products DIR --package PACKAGE.json
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path


class BinaryError(Exception):
    """The run's test binaries cannot be named."""


def binary(products: Path, name: str) -> Path:
    """The executable inside the test bundle ``name`` in ``products``."""
    return products / f"{name}.xctest" / "Contents" / "MacOS" / name


def test_targets(package: object) -> tuple[str, list[str]]:
    """The package's name and its test targets, from ``swift package dump-package`` output.

    Raises:
        BinaryError: the description has no name or no test targets.
    """
    if not isinstance(package, dict):
        message = "the package description is not an object"
        raise BinaryError(message)
    name, targets = package.get("name"), package.get("targets")
    if not isinstance(name, str) or not isinstance(targets, list):
        message = "the package description has no name or no targets"
        raise BinaryError(message)
    names = [str(t.get("name")) for t in targets if isinstance(t, dict) and t.get("type") == "test"]
    if not names:
        message = "the package description declares no test targets"
        raise BinaryError(message)
    return name, names


def test_binaries(products: Path, package: object) -> list[Path]:
    """Every test binary of the run: one per declared test target, or else the one combined binary.

    Raises:
        BinaryError: neither layout is complete in ``products``.
    """
    name, targets = test_targets(package)
    per_target = [binary(products, target) for target in targets]
    if all(path.is_file() for path in per_target):
        return per_target
    combined = binary(products, f"{name}PackageTests")
    if combined.is_file():
        return [combined]
    missing = ", ".join(target for target, path in zip(targets, per_target, strict=True) if not path.is_file())
    message = (
        f"no test binary to measure in {products}: neither {combined.parent.parent.parent.name} "
        f"nor a bundle for every test target (missing: {missing})"
    )
    raise BinaryError(message)


def main(argv: list[str] | None = None) -> int:
    """Entry point: print the run's test binaries, one per line, and return the process exit code."""
    arguments = argparse.ArgumentParser(description=__doc__.splitlines()[0] if __doc__ else None)
    arguments.add_argument("--products", type=Path, required=True, help="the build directory swift test used")
    arguments.add_argument("--package", type=Path, required=True, help="swift package dump-package output")
    options = arguments.parse_args(argv)
    try:
        package = json.loads(options.package.read_text(encoding="utf-8"))
        for path in test_binaries(options.products, package):
            print(path)
    except (BinaryError, OSError, json.JSONDecodeError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
