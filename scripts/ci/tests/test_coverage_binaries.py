"""Tests for scripts/ci/coverage_binaries.py, run by pytest from scripts/check-all.sh.

Each test builds the test bundles of one SwiftPM layout in a temporary build
directory: the native build system's one combined bundle, or Swift Build's
bundle per test target (#223).

The checks raise AssertionError through ``expect`` rather than using bare
``assert``: the repository's lint forbids ``assert`` statements in Python.
"""

from __future__ import annotations

import contextlib
import io
from typing import TYPE_CHECKING

# pytest puts scripts/ci, the directory above this test package, on sys.path.
import coverage_binaries

if TYPE_CHECKING:
    from pathlib import Path

PACKAGE = {
    "name": "Kit",
    "targets": [
        {"name": "Core", "type": "regular"},
        {"name": "Widgets", "type": "regular"},
        {"name": "CoreTests", "type": "test"},
        {"name": "WidgetsTests", "type": "test"},
    ],
}


def expect(condition: object, message: str) -> None:
    """Fail the test with ``message`` unless ``condition`` holds."""
    if not condition:
        raise AssertionError(message)


def build(products: Path, *names: str) -> None:
    """Make the test bundles ``names`` in ``products``, each with its executable."""
    for name in names:
        executable = coverage_binaries.binary(products, name)
        executable.parent.mkdir(parents=True)
        executable.write_text("", encoding="utf-8")


def failure(products: Path, package: object) -> str:
    """The message test_binaries fails with, or an AssertionError when it does not fail."""
    try:
        coverage_binaries.test_binaries(products, package)
    except coverage_binaries.BinaryError as error:
        return str(error)
    message = "test_binaries named binaries where it should have failed"
    raise AssertionError(message)


def test_every_test_targets_bundle_is_named_when_each_target_has_one(tmp_path: Path) -> None:
    """Swift Build's layout: every declared test target's bundle, in the package's order."""
    build(tmp_path, "CoreTests", "WidgetsTests")
    found = coverage_binaries.test_binaries(tmp_path, PACKAGE)
    expect(
        found == [coverage_binaries.binary(tmp_path, "CoreTests"), coverage_binaries.binary(tmp_path, "WidgetsTests")],
        f"named {found}",
    )


def test_the_combined_bundle_is_named_in_the_native_layout(tmp_path: Path) -> None:
    """The native layout: the one combined bundle."""
    build(tmp_path, "KitPackageTests")
    found = coverage_binaries.test_binaries(tmp_path, PACKAGE)
    expect(found == [coverage_binaries.binary(tmp_path, "KitPackageTests")], f"named {found}")


def test_a_bundle_for_a_test_target_the_package_no_longer_declares_is_left_out(tmp_path: Path) -> None:
    """A bundle an earlier build left for a removed test target is never measured."""
    build(tmp_path, "CoreTests", "WidgetsTests", "RetiredTests")
    found = coverage_binaries.test_binaries(tmp_path, PACKAGE)
    expect(coverage_binaries.binary(tmp_path, "RetiredTests") not in found, f"named the stale bundle: {found}")


def test_a_missing_test_targets_bundle_fails_and_is_named(tmp_path: Path) -> None:
    """A test target without its bundle fails, naming the target."""
    build(tmp_path, "CoreTests")
    message = failure(tmp_path, PACKAGE)
    expect("no test binary" in message and "missing: WidgetsTests" in message, message)


def test_no_bundle_at_all_fails(tmp_path: Path) -> None:
    """A build directory with no bundle fails, naming both layouts' bundles."""
    message = failure(tmp_path, PACKAGE)
    expect("KitPackageTests.xctest" in message and "missing: CoreTests, WidgetsTests" in message, message)


def test_a_bundle_without_its_executable_does_not_count(tmp_path: Path) -> None:
    """A bundle directory without its executable is missing."""
    build(tmp_path, "CoreTests")
    (tmp_path / "WidgetsTests.xctest").mkdir()
    expect("missing: WidgetsTests" in failure(tmp_path, PACKAGE), "an empty bundle counted")


def test_a_description_without_test_targets_fails(tmp_path: Path) -> None:
    """A package without test targets fails rather than measure nothing."""
    package = {"name": "Kit", "targets": [{"name": "Core", "type": "regular"}]}
    expect("declares no test targets" in failure(tmp_path, package), "no failure for a package without tests")


def test_a_description_that_is_not_a_package_fails(tmp_path: Path) -> None:
    """A description that is not a package object fails."""
    expect("not an object" in failure(tmp_path, []), "no failure for a list")
    expect("no name or no targets" in failure(tmp_path, {"targets": []}), "no failure without a name")


def test_main_prints_one_binary_per_line(tmp_path: Path) -> None:
    """The command prints each binary on a line of its own, for the shell to read."""
    build(tmp_path, "CoreTests", "WidgetsTests")
    package = tmp_path / "package.json"
    package.write_text(
        '{"name": "Kit", "targets": [{"name": "CoreTests", "type": "test"}, {"name": "WidgetsTests", "type": "test"}]}',
        encoding="utf-8",
    )
    output = io.StringIO()
    with contextlib.redirect_stdout(output):
        status = coverage_binaries.main(["--products", str(tmp_path), "--package", str(package)])
    lines = output.getvalue().splitlines()
    expected = [str(coverage_binaries.binary(tmp_path, name)) for name in ("CoreTests", "WidgetsTests")]
    expect(status == 0 and lines == expected, f"exited {status}, printed {lines}")


def test_main_fails_on_an_unreadable_description(tmp_path: Path) -> None:
    """The command exits 1 when it cannot read the package description."""
    status = coverage_binaries.main(["--products", str(tmp_path), "--package", str(tmp_path / "absent.json")])
    expect(status == 1, f"exited {status}")
