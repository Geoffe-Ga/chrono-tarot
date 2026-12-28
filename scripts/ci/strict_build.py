#!/usr/bin/env python3
"""Hold a clean build to the strict rules of docs/SPEC.md 12.2. scripts/strict-build.sh runs it.

Three checks, one per subcommand:

``warnings``
    Every ``xcrun xcresulttool get build-results`` document given reports a
    succeeded build with no warnings, analyzer warnings or errors. The asset and
    string catalog compilers have no warnings-as-errors setting, so this is how
    their warnings fail the build (QE-2). It counts every warning, from any tool.

``flags``
    Every Swift module the build log compiles was given ``-swift-version 6``,
    ``-warnings-as-errors`` and ``-enable-upcoming-feature`` for ExistentialAny,
    InternalImportsByDefault and MemberImportVisibility, and none of the flags
    that undo them (QE-1 to QE-3). Every ``-swift-version`` or
    ``-language-mode`` it was given must be 6, because swiftc honours the last
    one. Each module named must appear, and Package.swift may not use
    ``unsafeFlags``. Because the flags come from the xcconfig and manifest
    settings, this also confirms the setting names on whichever Xcode ran the
    build. The log may hold no compile error either: nothing else reads the
    package's own log for one (docs/adr/0041).

``analyzed``
    ``swiftlint analyze`` analyzed as many files as the repository has Swift
    files, so it cannot pass by finding no compiler arguments, and the
    compiler log it read has no compile error, so it cannot pass on code the
    compiler never built (QE-5, #161). Analyze's own output may hold no
    ``error:`` line but the known SourceKit noise in ``KNOWN_ANALYZE_ERRORS``,
    each entry keyed to its file and message, so a new SourceKit error that
    could cost coverage fails the step and is named (#165).

Usage:
    scripts/ci/strict_build.py warnings RESULTS.json...
    scripts/ci/strict_build.py flags BUILD.log --package PACKAGE.json --manifest Package.swift [--module NAME]...
    scripts/ci/strict_build.py analyzed SWIFTLINT.txt --files N --log BUILD.log
"""

from __future__ import annotations

import argparse
import itertools
import json
import re
import shlex
import sys
from pathlib import Path
from typing import TYPE_CHECKING, Any

if TYPE_CHECKING:
    from collections.abc import Iterator

# The flags every Swift module must be compiled with, as consecutive arguments.
REQUIRED_FLAGS: tuple[tuple[str, ...], ...] = (
    ("-swift-version", "6"),
    ("-warnings-as-errors",),
    ("-enable-upcoming-feature", "ExistentialAny"),
    ("-enable-upcoming-feature", "InternalImportsByDefault"),
    ("-enable-upcoming-feature", "MemberImportVisibility"),
)
# Flags that would undo them.
FORBIDDEN_FLAGS = ("-no-warnings-as-errors", "-suppress-warnings", "-disable-upcoming-feature")
# The two spellings of the language mode; each occurrence must be 6.
LANGUAGE_MODE_FLAGS = ("-swift-version", "-language-mode")

_DRIVER = "builtin-SwiftDriver -- "
# A compile error in an xcodebuild log: a diagnostic at the start of a line,
# with or without a location ("<file>:<line>:<column>: error: ...", "error:
# ...", "<unknown>:0: fatal error: ..."), or the banner of a failed build.
# Indented lines are commands xcodebuild echoes, not diagnostics.
_COMPILE_ERROR = re.compile(r"^(?:\S.*?: )?(?:fatal )?error: .*$|^\*\* (?:[A-Z]+ )*FAILED \*\*$", re.MULTILINE)
# How many compile errors a failure names; it counts them all.
_ERRORS_SHOWN = 10
# An error line in swiftlint analyze's output: a SourceKit diagnostic
# ("<file>:<line>:<column>: error: ..."), a fatal one, or SwiftLint's own
# "Error: ...". The source line and carets SourceKit echoes under a diagnostic
# hold no "error:" and are not counted. Any other line that quotes "error:",
# a progress line naming such a file, say, fails too: deliberately, since a
# loud false alarm, fixed by one allowlist entry, costs less than a quiet miss.
_ANALYZE_ERROR = re.compile(r"\berror:", re.IGNORECASE)
# The error lines swiftlint analyze is known to print without passing over any
# code, and why. Each pattern must match a whole line and names the file, the
# line and column, and the message, so a new error in the same file, the same
# message in another file, or the same message at another line still fails.
# A path prefix may only be a plain path, with no space or colon, so another
# diagnostic or a progress line run into the known line does not match it.
# Add an entry only with evidence that its line costs no coverage, as #161 has.
KNOWN_ANALYZE_ERRORS: dict[str, re.Pattern[str]] = {
    # On Xcode 26 (Swift 6.2) the unused_import rule asks SourceKit about every
    # reference in CardFrame.swift, inside the inactive
    # `#if compiler(>=6.4) && os(watchOS)` block too. SourceKit type-checks the
    # watchOS 27 call that ADR-0017 guards there and prints the failure. A
    # `#if false` in its place prints the same line, so neither the SDK nor the
    # guard's conditions play a part. The file is still analysed: an unused
    # private function or import planted in it is reported (#161). Xcode 27
    # prints nothing here. The line and column are exact: if the call moves,
    # the step fails and names the new position, to be checked and copied here.
    # Remove this entry with the compiler(>=6.4) guard, when the strict build
    # no longer runs on Xcode 26.
    "CardFrame.swift concentricCornerRadii (ADR-0017)": re.compile(
        r"(?:/[^\s:]*/)?Packages/ChronoTarotKit/Sources/DesignSystem/CardFrame\.swift:39:58: "
        r"error: value of type 'GeometryProxy' has no member 'concentricCornerRadii'"
    ),
}
# SourceKit's bare "source location isn't inside this buffer", which Xcode 26
# prints eight times beside the entry above, holds no "error:", so it needs no
# entry and passes as it is. Inside an error line it fails like any other.
_ANALYZED = re.compile(r"Done analyzing! Found (?P<violations>\d+) violations?, \d+ serious in (?P<files>\d+) files?\.")


class InputError(Exception):
    """An input file is missing or not in the expected shape."""


def _load_json(path: Path) -> dict[str, Any]:
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as error:
        message = f"cannot read {path}: {error}"
        raise InputError(message) from error
    if not isinstance(value, dict):
        message = f"{path} is not a JSON object"
        raise InputError(message)
    return value


def build_result_problems(name: str, results: dict[str, Any]) -> list[str]:
    """Problems in one build-results document: a failed build, or any warning or error."""
    if "warningCount" not in results or "warnings" not in results:
        return [f"{name}: no warning count; this is not xcresulttool build-results output"]
    problems: list[str] = []
    if results.get("status") != "succeeded":
        problems.append(f"{name}: the build status is {results.get('status')!r}, expected 'succeeded'")
    for key in ("warnings", "analyzerWarnings", "errors"):
        issues = results.get(key) or []
        problems += [f"{name}: {key[:-1]}: {issue.get('message', issue)}" for issue in issues]
    counted = sum(int(results.get(key, 0)) for key in ("warningCount", "analyzerWarningCount", "errorCount"))
    if counted and not problems:
        problems.append(f"{name}: counts {counted} warnings or errors without listing them")
    return problems


def _contains(arguments: list[str], flag: tuple[str, ...]) -> bool:
    width = len(flag)
    return any(tuple(arguments[index : index + width]) == flag for index in range(len(arguments) - width + 1))


def driver_lines(log: str) -> Iterator[tuple[str, str, list[str]]]:
    """Each swiftc driver invocation in an xcodebuild log: its module, its whole line, and its arguments.

    Raises:
        InputError: an invocation cannot be split into arguments.
    """
    for line in log.splitlines():
        if _DRIVER not in line or " -module-name " not in line:
            continue
        try:
            arguments = shlex.split(line.split(_DRIVER, 1)[1])
        except ValueError as error:
            message = f"cannot split a compiler invocation: {error}: {line[:200]}"
            raise InputError(message) from error
        yield arguments[arguments.index("-module-name") + 1], line, arguments


def compiler_invocations(log: str) -> dict[str, list[list[str]]]:
    """The swiftc driver invocations in an xcodebuild log, as argument lists, by module name.

    Raises:
        InputError: an invocation cannot be split into arguments.
    """
    found: dict[str, list[list[str]]] = {}
    for module, _, arguments in driver_lines(log):
        found.setdefault(module, []).append(arguments)
    return found


def flag_problems(log: str, modules: set[str]) -> list[str]:
    """Problems with the compiler flags: a module not compiled, or compiled without a strict flag.

    Raises:
        InputError: an invocation cannot be split into arguments.
    """
    invocations = compiler_invocations(log)
    problems = [f"{module}: not compiled in this build log" for module in sorted(modules - invocations.keys())]
    for module, calls in sorted(invocations.items()):
        for arguments in calls:
            problems += [
                f"{module}: compiled without {' '.join(flag)}"
                for flag in REQUIRED_FLAGS
                if not _contains(arguments, flag)
            ]
            problems += [f"{module}: compiled with {flag}" for flag in FORBIDDEN_FLAGS if flag in arguments]
            # swiftc honours the last language mode it is given, so every one must be 6.
            problems += [
                f"{module}: compiled with {flag} {value}"
                for flag, value in itertools.pairwise(arguments)
                if flag in LANGUAGE_MODE_FLAGS and value != "6"
            ]
    # One message per module and flag, however many invocations repeat it.
    return list(dict.fromkeys(problems))


def manifest_problems(manifest: str) -> list[str]:
    """Problems with Package.swift: ``unsafeFlags`` could pass any compiler flag, including ones that undo these."""
    if "unsafeFlags" in manifest:
        return ["Package.swift uses unsafeFlags, which could undo the strict settings"]
    return []


def package_targets(package: dict[str, Any]) -> set[str]:
    """Every target name, tests included, in ``swift package dump-package`` output.

    Raises:
        InputError: the description lists no targets.
    """
    targets = package.get("targets")
    if not isinstance(targets, list) or not targets:
        message = "the package description lists no targets"
        raise InputError(message)
    return {str(target.get("name")) for target in targets if isinstance(target, dict)}


def _named(errors: list[str]) -> str:
    """The first errors, joined, with a marker when there are more."""
    return "; ".join(errors[:_ERRORS_SHOWN]) + ("; ..." if len(errors) > _ERRORS_SHOWN else "")


def unknown_analyze_errors(output: str) -> list[str]:
    """The error lines in swiftlint analyze's output that no ``KNOWN_ANALYZE_ERRORS`` entry matches whole."""
    lines = (line.strip() for line in output.splitlines())
    return [
        line
        for line in lines
        if _ANALYZE_ERROR.search(line) and not any(known.fullmatch(line) for known in KNOWN_ANALYZE_ERRORS.values())
    ]


def compile_errors(log: str) -> list[str]:
    """The compile errors in an xcodebuild log."""
    return [match.group(0).strip() for match in _COMPILE_ERROR.finditer(log)]


def analyzed_problems(output: str, expected_files: int, log: str) -> list[str]:
    """Problems with a swiftlint analyze run over a compiler log.

    No summary, violations, fewer files than expected, a compile error in the
    log it read, or an error line in its own output that is not known noise:
    code that did not compile, or that SourceKit could not type-check, can be
    passed over without a violation (#161, #165).
    """
    problems: list[str] = []
    errors = compile_errors(log)
    if errors:
        count = "a compile error" if len(errors) == 1 else f"{len(errors)} compile errors"
        problems.append(
            f"the compiler log swiftlint analyze read has {count}, so it may have skipped code: {_named(errors)}"
        )
    unknown = unknown_analyze_errors(output)
    if unknown:
        count = "an error" if len(unknown) == 1 else f"{len(unknown)} errors"
        problems.append(
            f"swiftlint analyze printed {count} outside the known SourceKit noise, "
            f"so it may have skipped code: {_named(unknown)} (fix it, or if it is proven noise, "
            "add it to KNOWN_ANALYZE_ERRORS in scripts/ci/strict_build.py)"
        )
    match = _ANALYZED.search(output)
    if match is None:
        return [*problems, "swiftlint analyze printed no summary line; did it run?"]
    if int(match["violations"]) != 0:
        problems.append(f"swiftlint analyze found {match['violations']} violations")
    if int(match["files"]) != expected_files:
        problems.append(f"swiftlint analyze analyzed {match['files']} files, expected all {expected_files} Swift files")
    return problems


def run(options: argparse.Namespace) -> list[str]:
    """Run the chosen check and return its problems.

    Raises:
        InputError: an input is missing or not in the expected shape.
    """
    if options.check == "warnings":
        return [problem for path in options.results for problem in build_result_problems(path.name, _load_json(path))]
    if options.check == "flags":
        modules = package_targets(_load_json(options.package)) | set(options.module)
        log = read_text(options.log)
        errors = compile_errors(log)
        found = [f"the compiler log has {len(errors)} compile error(s): {_named(errors)}"] if errors else []
        return manifest_problems(read_text(options.manifest)) + found + flag_problems(log, modules)
    return analyzed_problems(read_text(options.output), options.files, read_text(options.log))


def read_text(path: Path) -> str:
    """The text of ``path``.

    Raises:
        InputError: it cannot be read.
    """
    try:
        return path.read_text(encoding="utf-8", errors="replace")
    except OSError as error:
        message = f"cannot read {path}: {error}"
        raise InputError(message) from error


def main(argv: list[str] | None = None) -> int:
    """Entry point: print the outcome and return the process exit code."""
    arguments = argparse.ArgumentParser(description=__doc__.splitlines()[0] if __doc__ else None)
    checks = arguments.add_subparsers(dest="check", required=True)
    warnings = checks.add_parser("warnings", help="no warnings in xcresulttool build-results documents")
    warnings.add_argument("results", type=Path, nargs="+")
    flags = checks.add_parser("flags", help="the strict flags on every Swift module in a build log")
    flags.add_argument("log", type=Path)
    flags.add_argument("--package", type=Path, required=True, help="swift package dump-package output")
    flags.add_argument("--manifest", type=Path, required=True, help="the package's Package.swift")
    flags.add_argument("--module", action="append", default=[], help="another module that must be compiled")
    analyzed = checks.add_parser("analyzed", help="swiftlint analyze covered every Swift file")
    analyzed.add_argument("output", type=Path)
    analyzed.add_argument("--files", type=int, required=True, help="how many Swift files the repository has")
    analyzed.add_argument("--log", type=Path, required=True, help="the compiler log swiftlint analyze read")
    options = arguments.parse_args(argv)
    try:
        problems = run(options)
    except InputError as error:
        problems = [str(error)]
    if problems:
        print(f"Strict build check '{options.check}' failed ({len(problems)}):", file=sys.stderr)
        for problem in problems:
            print(f"  {problem}", file=sys.stderr)
        return 1
    print(f"Strict build check '{options.check}' passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
