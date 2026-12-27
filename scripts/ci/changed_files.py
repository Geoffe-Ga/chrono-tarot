#!/usr/bin/env python3
"""Choose the changed Swift files, and the compiler log, for ``scripts/strict-build.sh --changed`` (#231).

``swiftlint analyze`` passes over a file it has no compiler command for and
still exits 0, so these commands fail before it runs unless every changed file
has a command, from a build that began after the file last changed.

``list``
    Write the Swift files that differ from the merge base of HEAD and
    origin/main, committed, staged, unstaged or new, as absolute paths that
    each end in a NUL. Deleted files are left out. Fails when there are none.

``record``
    Keep a build log's compiler commands, one file per module. An incremental
    build logs only the modules it compiled, so the commands of the others are
    in earlier logs. Each module's file is dated with the start of its build.

``check``
    Write the recorded commands as one compiler log, and fail for each changed
    file that no command compiles (missing), or that changed after the build
    that last compiled it began (stale).

Usage:
    scripts/ci/changed_files.py list --root ROOT --output FILES
    scripts/ci/changed_files.py record BUILD.log --started STAMP --modules DIR
    scripts/ci/changed_files.py check FILES --modules DIR --output COMPILER.log
"""

from __future__ import annotations

import argparse
import os
import shlex
import shutil
import subprocess
import sys
from pathlib import Path

# Python puts this script's directory first on sys.path, so the sibling module imports.
from strict_build import InputError, driver_lines, read_text

# Every Swift file but the package manifest, which no target compiles: the
# pathspecs scripts/strict-build.sh counts the repository's files with.
SWIFT_FILES = ("*.swift", ":!:**/Package.swift")
BASE = "origin/main"


def _git(root: Path, *arguments: str) -> str:
    """What git prints for ``arguments`` in ``root``.

    Raises:
        InputError: git failed.
    """
    command = [shutil.which("git") or "git", "-C", str(root), *arguments]
    # Without the GIT_DIR a hook exports, which would win over ``root``.
    environment = {name: value for name, value in os.environ.items() if not name.startswith("GIT_")}
    done = subprocess.run(command, check=False, capture_output=True, text=True, env=environment)
    if done.returncode != 0:
        message = f"git {' '.join(arguments)} failed: {done.stderr.strip()}"
        raise InputError(message)
    return done.stdout


def changed_swift_files(root: Path, base: str) -> list[Path]:
    """The Swift files in the working tree that differ from the merge base of HEAD and ``base``, sorted.

    Raises:
        InputError: git failed, because ``base`` is unknown, say.
    """
    start = _git(root, "merge-base", base, "HEAD").strip()
    # Against the working tree, so staged and unstaged changes count as well as
    # commits. "d" leaves deleted files out; a rename is its new name alone.
    changed = _git(root, "diff", "--name-only", "-z", "--no-renames", "--diff-filter=d", start, "--", *SWIFT_FILES)
    new = _git(root, "ls-files", "-z", "--others", "--exclude-standard", "--", *SWIFT_FILES)
    return [root / name for name in sorted({name for name in (changed + new).split("\0") if name})]


def record(log: str, started: int, modules: Path) -> None:
    """Keep the compiler commands in a build log, one file per module, dated ``started`` (nanoseconds).

    A module's new commands replace its old ones; other modules keep theirs.

    Raises:
        InputError: a command cannot be split into arguments.
    """
    commands: dict[str, list[str]] = {}
    for module, line, _ in driver_lines(log):
        commands.setdefault(module, []).append(line)
    modules.mkdir(parents=True, exist_ok=True)
    for module, lines in commands.items():
        path = modules / f"{module}.log"
        path.write_text("\n".join(lines) + "\n", encoding="utf-8")
        os.utime(path, ns=(started, started))


def _recorded(modules: Path) -> list[Path]:
    """The recorded modules' files, the last compiled first."""
    return sorted(modules.glob("*.log"), key=lambda path: (-path.stat().st_mtime_ns, path.name))


def compiler_log(modules: Path) -> str:
    """The recorded commands as one compiler log.

    The last compiled come first: SwiftLint uses the first command that names a
    file, so a command left by a module since renamed never wins.
    """
    return "".join(read_text(path) for path in _recorded(modules))


def _compiled(arguments: list[str]) -> set[str]:
    """The files a command compiles: those it names, and those in the file lists it names with ``@``."""
    found = set(arguments)
    for argument in arguments:
        listing = Path(argument.removeprefix("@"))
        # A list that is gone, with its DerivedData, compiles nothing now:
        # SwiftLint cannot read it either.
        if argument.startswith("@") and listing.is_file():
            found.update(shlex.split(read_text(listing)))
    return found


def log_problems(files: list[Path], modules: Path) -> list[str]:
    """One problem per file that the recorded commands do not compile, or compiled before it last changed.

    Raises:
        InputError: a recorded command or file list cannot be read.
    """
    compiled: dict[str, int] = {}
    for path in _recorded(modules):
        for _, _, arguments in driver_lines(read_text(path)):
            for name in _compiled(arguments):
                compiled.setdefault(name, path.stat().st_mtime_ns)
    problems: list[str] = []
    for file in files:
        started = compiled.get(str(file))
        if started is None:
            problems.append(
                f"{file} is not in the compiler log: no target of the watch or StoreKitTests scheme compiles it, "
                "or .build/changed lost its record of an earlier build (delete .build/changed and run again)"
            )
        elif file.stat().st_mtime_ns > started:
            problems.append(f"{file} changed after the build that last compiled it began, so the log is stale")
    return problems


def run(options: argparse.Namespace) -> list[str]:
    """Run the chosen command and return its problems.

    Raises:
        InputError: git failed, or an input is missing or not in the expected shape.
    """
    if options.command == "list":
        files = changed_swift_files(options.root, BASE)
        options.output.write_text("".join(f"{file}\0" for file in files), encoding="utf-8")
        return [] if files else [f"no Swift file differs from {BASE}, so there is nothing to analyze"]
    if options.command == "record":
        record(read_text(options.log), options.started.stat().st_mtime_ns, options.modules)
        return []
    options.output.write_text(compiler_log(options.modules), encoding="utf-8")
    return log_problems([Path(name) for name in read_text(options.files).split("\0") if name], options.modules)


def main(argv: list[str] | None = None) -> int:
    """Entry point: print any problems and return the process exit code."""
    arguments = argparse.ArgumentParser(description=__doc__.splitlines()[0] if __doc__ else None)
    commands = arguments.add_subparsers(dest="command", required=True)
    listing = commands.add_parser("list", help="write the changed Swift files")
    listing.add_argument("--root", type=Path, required=True, help="the top of the checkout, as an absolute path")
    listing.add_argument("--output", type=Path, required=True)
    recording = commands.add_parser("record", help="keep a build log's compiler commands by module")
    recording.add_argument("log", type=Path)
    recording.add_argument("--started", type=Path, required=True, help="a file last modified when the build began")
    recording.add_argument("--modules", type=Path, required=True)
    checking = commands.add_parser("check", help="write the compiler log; fail unless it covers every changed file")
    checking.add_argument("files", type=Path, help="what list wrote")
    checking.add_argument("--modules", type=Path, required=True)
    checking.add_argument("--output", type=Path, required=True)
    options = arguments.parse_args(argv)
    try:
        problems = run(options)
    except InputError as error:
        problems = [str(error)]
    for problem in problems:
        print(f"changed_files.py {options.command}: {problem}", file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
