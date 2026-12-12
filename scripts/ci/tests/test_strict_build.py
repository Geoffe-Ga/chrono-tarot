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
    problems = strict_build.analyzed_problems(SUMMARY, 26, CLEAN_LOG)
    expect(problems == [], f"expected none, got {problems}")


def test_swiftlint_analyze_over_fewer_files_fails() -> None:
    """Swiftlint analyze over fewer files fails."""
    problems = strict_build.analyzed_problems(SUMMARY.replace("26 files", "25 files"), 26, CLEAN_LOG)
    expect(problems == ["swiftlint analyze analyzed 25 files, expected all 26 Swift files"], f"got {problems}")


def test_swiftlint_analyze_without_a_summary_fails() -> None:
    """Swiftlint analyze without a summary fails."""
    problems = strict_build.analyzed_problems("", 26, CLEAN_LOG)
    expect(len(problems) == 1 and "no summary line" in problems[0], f"got {problems}")


# swiftlint analyze's summary over all 26 files, and a compiler log with no
# error in it: two modules' driver lines, a file and a module whose names hold
# "Error", a command xcodebuild echoes, indented, that holds "error: ", and a
# warning, which the warnings check fails, not this one.
SUMMARY = "Done analyzing! Found 0 violations, 0 serious in 26 files.\n"
CLEAN_LOG = "\n".join(
    (
        driver_line("TarotCore"),
        driver_line("CardImageErrorTests"),
        "SwiftCompile normal arm64 /x/Sources/DesignSystem/CardImageError.swift",
        "    Run script: error: an echoed command, not a diagnostic",
        "/x/Sources/DesignSystem/CardFrame.swift:12:5: warning: variable 'a' was never used",
        "** TEST BUILD SUCCEEDED **",
        "",
    )
)
# Everything but the progress lines that SwiftLint 0.65.1 printed, beside its
# summary, on Xcode 26.3, with the checkout's path shortened to /x (#165):
# SourceKit type-checking code inside an inactive #if block in CardFrame.swift
# for the unused_import rule, with the source line and carets it echoes, and
# eight bare "buffer" lines. Every file was analysed (#161).
CARD_FRAME_NOISE = (
    "/x/Packages/ChronoTarotKit/Sources/DesignSystem/CardFrame.swift:39:58: error: value of type 'GeometryProxy' "
    "has no member 'concentricCornerRadii'"
)
BUFFER_NOISE = "source location isn't inside this buffer"
SOURCEKIT_NOISE = (
    "Analyzing Swift files in current working directory\n"
    f"{CARD_FRAME_NOISE}\n"
    "    if #available(watchOS 27, *), let concentric = proxy.concentricCornerRadii {\n"
    "                                                   ~~~~~ ^~~~~~~~~~~~~~~~~~~~~\n"
) + f"{BUFFER_NOISE}\n" * 8


def test_a_compile_error_in_the_compiler_log_fails_a_clean_analyze() -> None:
    """A compile error in the compiler log fails, though analyze found nothing: it may have skipped code (#161)."""
    error = "/x/Sources/DesignSystem/CardFrame.swift:39:58: error: value of type 'GeometryProxy' has no member 'x'"
    problems = strict_build.analyzed_problems(SUMMARY, 26, CLEAN_LOG + error + "\n")
    wanted = f"the compiler log swiftlint analyze read has a compile error, so it may have skipped code: {error}"
    expect(problems == [wanted], f"got {problems}")


def test_a_compiler_log_with_errors_names_each() -> None:
    """Every kind of compile error is named: a file's, the driver's, a fatal one, and the failed build's banner."""
    errors = [
        "/x/A.swift:1:2: error: cannot find 'y' in scope",
        "error: emit-module command failed with exit code 1 (use -v to see invocation)",
        "<unknown>:0: fatal error: module map file not found",
        "** BUILD FAILED **",
    ]
    problems = strict_build.analyzed_problems(SUMMARY, 26, CLEAN_LOG + "\n".join(errors) + "\n")
    expect(len(problems) == 1, f"expected one problem, got {problems}")
    expect("has 4 compile errors" in problems[0], f"got {problems}")
    expect(all(error in problems[0] for error in errors), f"not every error is named: {problems}")


def test_a_compile_error_is_named_when_analyze_printed_no_summary() -> None:
    """A run that printed no summary still names the log's compile error, which may be why it stopped."""
    error = "error: emit-module command failed with exit code 1"
    problems = strict_build.analyzed_problems("", 26, CLEAN_LOG + error + "\n")
    named, missing = problems
    expect(error in named and "no summary line" in missing, f"got {problems}")


def test_the_known_sourcekit_noise_beside_a_clean_compiler_log_passes() -> None:
    """The allowlisted SourceKit lines in analyze's output pass: the file was analysed, and the log is clean."""
    problems = strict_build.analyzed_problems(SOURCEKIT_NOISE + SUMMARY, 26, CLEAN_LOG)
    expect(problems == [], f"expected none, got {problems}")


def test_each_known_sourcekit_line_passes_on_its_own() -> None:
    """The allowlisted CardFrame.swift line and the bare buffer line, which holds no ``error:``, each pass alone."""
    for line in (CARD_FRAME_NOISE, BUFFER_NOISE):
        problems = strict_build.analyzed_problems(f"{line}\n{SUMMARY}", 26, CLEAN_LOG)
        expect(problems == [], f"{line!r} failed: {problems}")


def test_an_unknown_sourcekit_error_in_analyze_output_fails_and_is_named() -> None:
    """An error line analyze prints that is not allowlisted fails, though it found nothing, and is named (#165)."""
    error = "/x/Sources/DrawFeature/DrawView.swift:12:3: error: cannot find 'shuffle' in scope"
    problems = strict_build.analyzed_problems(f"{SOURCEKIT_NOISE}{error}\n{SUMMARY}", 26, CLEAN_LOG)
    wanted = (
        f"swiftlint analyze printed an error outside the known SourceKit noise, so it may have skipped code: {error} "
        "(fix it, or if it is proven noise, add it to KNOWN_ANALYZE_ERRORS in scripts/ci/strict_build.py)"
    )
    expect(problems == [wanted], f"got {problems}")


def test_every_unknown_error_in_analyze_output_is_named() -> None:
    """Several unknown errors are counted and each is named, a SwiftLint ``Error:`` included."""
    errors = [
        "/x/A.swift:1:2: error: cannot find 'y' in scope",
        "<unknown>:0: fatal error: module map file not found",
        "Error: Could not read compiler log",
    ]
    problems = strict_build.analyzed_problems("\n".join(errors) + "\n" + SUMMARY, 26, CLEAN_LOG)
    expect(len(problems) == 1 and "printed 3 errors" in problems[0], f"got {problems}")
    expect(all(error in problems[0] for error in errors), f"not every error is named: {problems}")


def test_the_card_frame_message_in_another_file_fails() -> None:
    """The known message is allowlisted for CardFrame.swift only: the same error in another file fails."""
    moved = CARD_FRAME_NOISE.replace("CardFrame.swift", "CardBack.swift")
    problems = strict_build.analyzed_problems(f"{moved}\n{SUMMARY}", 26, CLEAN_LOG)
    expect(len(problems) == 1 and moved in problems[0], f"got {problems}")


def test_the_card_frame_message_in_a_file_whose_name_ends_the_same_fails() -> None:
    """The entry names the whole file: ``NotCardFrame.swift`` in the same directory is another file."""
    other = CARD_FRAME_NOISE.replace("/CardFrame.swift", "/NotCardFrame.swift")
    problems = strict_build.analyzed_problems(f"{other}\n{SUMMARY}", 26, CLEAN_LOG)
    expect(len(problems) == 1 and other in problems[0], f"got {problems}")


def test_the_card_frame_line_glued_after_another_diagnostic_fails() -> None:
    """A path prefix is a plain path: another error with the known line stuck on after it is not the known line."""
    glued = f"/a/B.swift:1:1: error: cannot find 'x' in scope {CARD_FRAME_NOISE.removeprefix('/x')}"
    problems = strict_build.analyzed_problems(f"{glued}\n{SUMMARY}", 26, CLEAN_LOG)
    expect(len(problems) == 1 and glued in problems[0], f"got {problems}")


def test_the_card_frame_line_glued_after_a_progress_line_fails() -> None:
    """A progress line run into the known line, as interleaved output could print it, fails too."""
    glued = f"Analyzing 'X.swift' (1/2){CARD_FRAME_NOISE.removeprefix('/x')}"
    problems = strict_build.analyzed_problems(f"{glued}\n{SUMMARY}", 26, CLEAN_LOG)
    expect(len(problems) == 1 and glued in problems[0], f"got {problems}")


def test_the_card_frame_line_passes_from_any_checkout() -> None:
    """The known line passes from a worktree, from CI's runner checkout, and with a relative path."""
    tail = CARD_FRAME_NOISE.removeprefix("/x/")
    for prefix in (
        "/Users/me/chrono-tarot/.claude/worktrees/agent-1/",
        "/Users/runner/work/chrono-tarot/chrono-tarot/",
        "",
    ):
        problems = strict_build.analyzed_problems(f"{prefix}{tail}\n{SUMMARY}", 26, CLEAN_LOG)
        expect(problems == [], f"{prefix!r} failed: {problems}")


def test_an_unknown_error_says_how_to_fix_it() -> None:
    """The failure says what to do: fix the error, or allowlist proven noise in KNOWN_ANALYZE_ERRORS."""
    problems = strict_build.analyzed_problems(f"Error: Could not read compiler log\n{SUMMARY}", 26, CLEAN_LOG)
    expect(
        len(problems) == 1 and "KNOWN_ANALYZE_ERRORS in scripts/ci/strict_build.py" in problems[0], f"got {problems}"
    )


def test_every_allowlist_entry_matches_a_line_analyze_really_printed() -> None:
    """No entry in the allowlist is dead: each matches a line of the recorded Xcode 26 output."""
    lines = SOURCEKIT_NOISE.splitlines()
    for name, known in strict_build.KNOWN_ANALYZE_ERRORS.items():
        expect(any(known.fullmatch(line) for line in lines), f"{name} matches no recorded line")


def test_another_message_in_card_frame_fails() -> None:
    """A different error in CardFrame.swift fails, even at the known line and column."""
    other = CARD_FRAME_NOISE.replace("'concentricCornerRadii'", "'safeAreaInsets2'")
    problems = strict_build.analyzed_problems(f"{other}\n{SUMMARY}", 26, CLEAN_LOG)
    expect(len(problems) == 1 and other in problems[0], f"got {problems}")


def test_the_card_frame_message_at_another_line_fails() -> None:
    """The entry is keyed to its line too: the message at another line is a new reference, and fails."""
    moved = CARD_FRAME_NOISE.replace(":39:58:", ":52:58:")
    problems = strict_build.analyzed_problems(f"{moved}\n{SUMMARY}", 26, CLEAN_LOG)
    expect(len(problems) == 1 and moved in problems[0], f"got {problems}")


def test_the_card_frame_message_with_more_after_it_fails() -> None:
    """An entry matches the whole line, not a prefix of it."""
    longer = CARD_FRAME_NOISE + "; did you mean 'cornerRadii'?"
    problems = strict_build.analyzed_problems(f"{longer}\n{SUMMARY}", 26, CLEAN_LOG)
    expect(len(problems) == 1 and longer in problems[0], f"got {problems}")


def test_the_buffer_message_as_an_error_in_a_file_fails() -> None:
    """The buffer noise is allowlisted as SourceKit prints it, bare: inside a located error line it fails."""
    located = f"/x/Sources/DesignSystem/CardFrame.swift:39:58: error: {BUFFER_NOISE}"
    problems = strict_build.analyzed_problems(f"{located}\n{SUMMARY}", 26, CLEAN_LOG)
    expect(len(problems) == 1 and located in problems[0], f"got {problems}")


def test_an_unknown_error_is_named_when_analyze_printed_no_summary() -> None:
    """A run that printed no summary still names the unknown error, which may be why it stopped."""
    error = "Error: Could not read compiler log"
    problems = strict_build.analyzed_problems(error + "\n", 26, CLEAN_LOG)
    named, missing = problems
    expect(error in named and "no summary line" in missing, f"got {problems}")


def test_the_analyzed_check_reads_the_compiler_log(tmp_path: Path) -> None:
    """The command line passes the compiler log to the check, so a compile error in it fails the step."""
    output = tmp_path / "analyze.txt"
    output.write_text(SUMMARY, encoding="utf-8")
    log = tmp_path / "build.log"
    log.write_text(CLEAN_LOG, encoding="utf-8")
    arguments = ["analyzed", str(output), "--files", "26", "--log", str(log)]
    expect(strict_build.main(arguments) == 0, "a clean log failed")
    log.write_text(CLEAN_LOG + "error: emit-module command failed\n", encoding="utf-8")
    expect(strict_build.main(arguments) == 1, "a log with a compile error passed")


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
