"""Tests for scripts/ci/strict_build.py, run by pytest from scripts/check-all.sh.

The inputs are trimmed copies of what Xcode 26.3 and SwiftLint 0.65.1 printed
for this repository: an xcresulttool build-results document, a swiftc driver
line from an xcodebuild log, and swiftlint analyze's summary line.

The checks raise AssertionError through ``expect`` rather than using bare
``assert``: the repository's lint forbids ``assert`` statements in Python.
"""

from __future__ import annotations

from pathlib import Path

# pytest puts scripts/ci, the directory above this test package, on sys.path.
import strict_build

STRICT = (
    "-swift-version 6 -warnings-as-errors -enable-upcoming-feature ExistentialAny "
    "-enable-upcoming-feature InternalImportsByDefault -enable-upcoming-feature MemberImportVisibility"
)


def expect(condition: object, message: str) -> None:
    """Fail the test with ``message`` unless ``condition`` holds."""
    if not condition:
        raise AssertionError(message)


def driver_line(module: str, flags: str = STRICT) -> str:
    """One swiftc driver invocation as xcodebuild logs it, with an escaped space in a path."""
    return (
        "    builtin-SwiftDriver -- /Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain"
        f"/usr/bin/swiftc -module-name {module} -Onone @/tmp/ChronoTarot\\ Watch\\ App.SwiftFileList "
        f"-DDEBUG {flags} -sdk /tmp/sdk"
    )


def results(**overrides: object) -> dict[str, object]:
    """A clean build-results document, with some fields replaced."""
    clean: dict[str, object] = {
        "status": "succeeded",
        "warningCount": 0,
        "warnings": [],
        "analyzerWarningCount": 0,
        "analyzerWarnings": [],
        "errorCount": 0,
        "errors": [],
    }
    return clean | overrides


def test_a_clean_build_has_no_problems() -> None:
    """A clean build has no problems."""
    problems = strict_build.build_result_problems("watch", results())
    expect(problems == [], f"expected none, got {problems}")


def test_an_asset_catalog_warning_fails_the_build() -> None:
    """An asset catalog warning fails the build."""
    warning = {"issueType": "Warning", "message": 'The file "missing.png" for the image set "Broken" does not exist.'}
    problems = strict_build.build_result_problems("watch", results(warningCount=1, warnings=[warning]))
    expect(problems == [f"watch: warning: {warning['message']}"], f"got {problems}")


def test_a_document_without_a_warning_count_fails() -> None:
    """A document without a warning count fails."""
    problems = strict_build.build_result_problems("watch", {"status": "succeeded"})
    expect(len(problems) == 1 and "no warning count" in problems[0], f"got {problems}")


def test_every_module_with_the_strict_flags_passes() -> None:
    """Every module with the strict flags passes."""
    log = "\n".join([driver_line("TarotCore"), "SwiftCompile normal arm64 x.swift", driver_line("AppShell")])
    problems = strict_build.flag_problems(log, {"TarotCore", "AppShell"})
    expect(problems == [], f"expected none, got {problems}")


def test_a_module_without_an_upcoming_feature_fails() -> None:
    """A module without an upcoming feature fails."""
    flags = STRICT.replace("-enable-upcoming-feature ExistentialAny ", "")
    problems = strict_build.flag_problems(driver_line("TarotCore", flags), {"TarotCore"})
    expect(problems == ["TarotCore: compiled without -enable-upcoming-feature ExistentialAny"], f"got {problems}")


def test_a_module_in_swift_5_mode_fails() -> None:
    """A module in swift 5 mode fails."""
    problems = strict_build.flag_problems(driver_line("TarotCore", STRICT.replace("6", "5", 1)), {"TarotCore"})
    expect(
        problems == ["TarotCore: compiled without -swift-version 6", "TarotCore: compiled with -swift-version 5"],
        f"got {problems}",
    )


def test_a_flag_that_undoes_warnings_as_errors_fails() -> None:
    """A flag that undoes warnings as errors fails."""
    problems = strict_build.flag_problems(driver_line("TarotCore", STRICT + " -no-warnings-as-errors"), {"TarotCore"})
    expect(problems == ["TarotCore: compiled with -no-warnings-as-errors"], f"got {problems}")


def test_a_module_missing_from_the_log_fails() -> None:
    """A module missing from the log fails."""
    problems = strict_build.flag_problems(driver_line("TarotCore"), {"TarotCore", "TarotCoreTests"})
    expect(problems == ["TarotCoreTests: not compiled in this build log"], f"got {problems}")


def test_swiftlint_analyze_over_every_file_passes() -> None:
    """Swiftlint analyze over every file passes."""
    problems = strict_build.analyzed_problems("Done analyzing! Found 0 violations, 0 serious in 26 files.\n", 26)
    expect(problems == [], f"expected none, got {problems}")


def test_swiftlint_analyze_over_fewer_files_fails() -> None:
    """Swiftlint analyze over fewer files fails."""
    problems = strict_build.analyzed_problems("Done analyzing! Found 0 violations, 0 serious in 25 files.\n", 26)
    expect(problems == ["swiftlint analyze analyzed 25 files, expected all 26 Swift files"], f"got {problems}")


def test_swiftlint_analyze_without_a_summary_fails() -> None:
    """Swiftlint analyze without a summary fails."""
    problems = strict_build.analyzed_problems("", 26)
    expect(len(problems) == 1 and "no summary line" in problems[0], f"got {problems}")


def test_a_later_swift_version_5_fails_even_after_swift_version_6() -> None:
    """Swiftc takes the last -swift-version, so a 5 after the 6 (an unsafe flag, say) must fail."""
    problems = strict_build.flag_problems(driver_line("TarotCore", STRICT + " -swift-version 5"), {"TarotCore"})
    expect(problems == ["TarotCore: compiled with -swift-version 5"], f"got {problems}")


def test_a_language_mode_other_than_6_fails() -> None:
    """``-language-mode`` is the newer spelling of ``-swift-version`` and must be 6 too."""
    problems = strict_build.flag_problems(driver_line("TarotCore", STRICT + " -language-mode 5"), {"TarotCore"})
    expect(problems == ["TarotCore: compiled with -language-mode 5"], f"got {problems}")


def test_a_manifest_with_unsafe_flags_fails() -> None:
    """``unsafeFlags`` in Package.swift could pass any compiler flag, so the manifest may not use it."""
    manifest = 'let strict: [SwiftSetting] = [.unsafeFlags(["-swift-version", "5"])]\n'
    problems = strict_build.manifest_problems(manifest)
    expect(problems == ["Package.swift uses unsafeFlags, which could undo the strict settings"], f"got {problems}")


def test_the_real_manifest_has_no_unsafe_flags() -> None:
    """The committed Package.swift passes the manifest check."""
    manifest = Path(__file__).resolve().parents[3] / "Packages" / "ChronoTarotKit" / "Package.swift"
    problems = strict_build.manifest_problems(manifest.read_text(encoding="utf-8"))
    expect(problems == [], f"got {problems}")
