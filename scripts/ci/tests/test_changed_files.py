"""Tests for scripts/ci/changed_files.py and ``scripts/strict-build.sh --changed``, run by pytest from check-all.sh.

The first half tests the Python against temporary git repositories and compiler
logs. The second half runs a copy of the real shell script in a temporary
checkout, with fake ``uname``, ``xcodebuild``, ``xcrun`` and SwiftLint, so it
runs on Linux too and shows that each guard fails the command, not only that a
function returns a problem (#231).

The checks raise AssertionError through ``expect`` rather than using bare
``assert``: the repository's lint forbids ``assert`` statements in Python.
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
from pathlib import Path

# pytest puts scripts/ci, the directory above this test package, on sys.path.
import changed_files
import strict_build

REPO = Path(__file__).resolve().parents[3]
STRICT_BUILD = REPO / "scripts" / "strict-build.sh"
SECOND = 1_000_000_000
USAGE_ERROR = 2


def expect(condition: object, message: str) -> None:
    """Fail the test with ``message`` unless ``condition`` holds."""
    if not condition:
        raise AssertionError(message)


def clean_environment() -> dict[str, str]:
    """The environment without git's variables: in a hook, git exports GIT_DIR, which would point at this repository."""
    kept = {name: value for name, value in os.environ.items() if not name.startswith("GIT_")}
    return kept | {"GIT_CONFIG_GLOBAL": os.devnull, "GIT_CONFIG_NOSYSTEM": "1"}


def git(root: Path, *arguments: str) -> None:
    """Run git in ``root`` as a fixed author."""
    author = ("-c", "user.name=Test", "-c", "user.email=test@example.invalid")
    command = [shutil.which("git") or "git", "-C", str(root), *author, *arguments]
    subprocess.run(command, check=True, capture_output=True, env=clean_environment())


def write(path: Path, text: str = "import Testing\n") -> Path:
    """Write ``text`` to ``path``, with its directories."""
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")
    return path


def commit(root: Path) -> None:
    """Commit everything in ``root``."""
    git(root, "add", "--all")
    git(root, "commit", "--quiet", "--message", "change")


def new_repository(tmp_path: Path) -> Path:
    """A repository whose origin/main holds four Swift files and a package manifest."""
    root = tmp_path.resolve() / "checkout"
    for name in ("Old.swift", "Doomed.swift", "Staged.swift", "Kit/Package.swift", "With Space.swift"):
        write(root / name)
    write(root / ".gitignore", ".build/\n")
    git(root, "init", "--quiet", "--initial-branch=main")
    commit(root)
    git(root, "update-ref", "refs/remotes/origin/main", "HEAD")
    return root


def names(root: Path) -> list[str]:
    """The changed files' paths, relative to ``root``."""
    return [str(path.relative_to(root)) for path in changed_files.changed_swift_files(root, "origin/main")]


def test_committed_staged_unstaged_and_new_files_are_listed(tmp_path: Path) -> None:
    """A file counts as changed however far its change got: committed, staged, unstaged or untracked."""
    repository = new_repository(tmp_path)
    write(repository / "Committed.swift")
    commit(repository)
    write(repository / "Staged.swift", "import Staged\n")
    git(repository, "add", "Staged.swift")
    write(repository / "With Space.swift", "import Unstaged\n")
    write(repository / "Sub" / "\u00c9t\u00e9.swift")
    listed = names(repository)
    expect(
        listed == ["Committed.swift", "Staged.swift", "Sub/\u00c9t\u00e9.swift", "With Space.swift"], f"got {listed}"
    )


def test_deleted_files_manifests_and_other_files_are_not_listed(tmp_path: Path) -> None:
    """A deleted file cannot be analyzed, and no target compiles Package.swift: the full step leaves it out too."""
    repository = new_repository(tmp_path)
    (repository / "Doomed.swift").unlink()
    git(repository, "rm", "--quiet", "Old.swift")
    write(repository / "Kit" / "Package.swift", "// changed\n")
    write(repository / "notes.md")
    write(repository / ".build" / "Generated.swift")
    listed = names(repository)
    expect(listed == [], f"got {listed}")


def test_a_renamed_file_is_listed_under_its_new_name(tmp_path: Path) -> None:
    """A rename is a new file to compile, though git can show it as unchanged content."""
    repository = new_repository(tmp_path)
    git(repository, "mv", "Old.swift", "New.swift")
    listed = names(repository)
    expect(listed == ["New.swift"], f"got {listed}")


def test_changes_on_main_since_the_branch_left_it_are_not_listed(tmp_path: Path) -> None:
    """The comparison is with the merge base, so other branches' merged work is not this branch's change."""
    repository = new_repository(tmp_path)
    git(repository, "switch", "--quiet", "--create", "branch")
    write(repository / "Mine.swift")
    commit(repository)
    git(repository, "switch", "--quiet", "main")
    write(repository / "Old.swift", "import Theirs\n")
    commit(repository)
    git(repository, "update-ref", "refs/remotes/origin/main", "HEAD")
    git(repository, "switch", "--quiet", "branch")
    listed = names(repository)
    expect(listed == ["Mine.swift"], f"got {listed}")


def test_an_unknown_base_fails(tmp_path: Path) -> None:
    """Without origin/main nothing can be compared, which is an error and not an empty list."""
    repository = new_repository(tmp_path)
    git(repository, "update-ref", "-d", "refs/remotes/origin/main")
    try:
        listed = names(repository)
    except strict_build.InputError as error:
        expect("origin/main" in str(error), f"got {error}")
    else:
        message = f"listed {listed} without a base"
        raise AssertionError(message)


def test_no_changed_file_fails_the_list_command(tmp_path: Path) -> None:
    """An empty list exits 1, so the command cannot pass by analyzing nothing."""
    repository = new_repository(tmp_path)
    status = changed_files.main(["list", "--root", str(repository), "--output", str(tmp_path / "files")])
    expect(status == 1, f"exited {status}")


class Build:
    """Compiler logs of builds in ``root``, recorded per module as strict-build.sh records them."""

    def __init__(self, root: Path) -> None:
        """Start with no build recorded."""
        self.root = root
        self.modules = root / "modules"

    def line(self, module: str, files: list[Path]) -> str:
        """A driver line for ``module``, whose files are in a SwiftFileList on disk, escaped as Xcode does."""
        listing = write(
            self.root / "My Lists" / f"{module}.SwiftFileList",
            "".join(f"{str(file).replace(' ', chr(92) + ' ')}\n" for file in files),
        )
        escaped = str(listing).replace(" ", "\\ ")
        return f"    builtin-SwiftDriver -- /x/swiftc -module-name {module} -Onone @{escaped} -sdk /x/sdk"

    def record(self, *lines: str, started: int) -> None:
        """Record a build that began at ``started`` nanoseconds and logged ``lines``."""
        changed_files.record("\n".join(("note: noise", *lines, "** TEST BUILD SUCCEEDED **")), started, self.modules)

    def problems(self, *files: Path) -> list[str]:
        """What is wrong with the recorded log for ``files``."""
        return changed_files.log_problems(list(files), self.modules)


def at(path: Path, time: int) -> Path:
    """A Swift file last modified at ``time`` nanoseconds."""
    write(path)
    os.utime(path, ns=(time, time))
    return path


def test_a_file_the_log_compiles_has_no_problem(tmp_path: Path) -> None:
    """A file in a recorded module's file list, older than the build, is covered, spaces in its path included."""
    build = Build(tmp_path)
    file = at(tmp_path / "Watch App" / "A.swift", 5 * SECOND)
    build.record(build.line("App", [file]), started=6 * SECOND)
    expect(build.problems(file) == [], f"got {build.problems(file)}")


def test_a_file_no_module_compiles_is_missing(tmp_path: Path) -> None:
    """A changed file in no file list is named: SwiftLint would skip it and still exit 0."""
    build = Build(tmp_path)
    known, unknown = at(tmp_path / "A.swift", SECOND), at(tmp_path / "B.swift", SECOND)
    build.record(build.line("Core", [known]), started=2 * SECOND)
    problems = build.problems(known, unknown)
    expect(len(problems) == 1 and "B.swift" in problems[0] and "not in the compiler log" in problems[0], f"{problems}")


def test_a_log_whose_file_lists_are_gone_is_missing(tmp_path: Path) -> None:
    """The strict build's own log is this case: its DerivedData, and the lists in it, are deleted at the end."""
    build = Build(tmp_path)
    file = at(tmp_path / "A.swift", SECOND)
    build.record(build.line("Core", [file]), started=2 * SECOND)
    shutil.rmtree(tmp_path / "My Lists")
    problems = build.problems(file)
    expect(len(problems) == 1 and "not in the compiler log" in problems[0], f"got {problems}")


def test_no_recorded_build_is_missing(tmp_path: Path) -> None:
    """With no build recorded, every changed file is missing."""
    build = Build(tmp_path)
    problems = build.problems(at(tmp_path / "A.swift", SECOND))
    expect(len(problems) == 1 and "not in the compiler log" in problems[0], f"got {problems}")


def test_a_file_changed_after_its_module_was_compiled_is_stale(tmp_path: Path) -> None:
    """A later build that did not compile the file's module does not make the module's log fresh."""
    build = Build(tmp_path)
    file = at(tmp_path / "A.swift", 3 * SECOND)
    build.record(build.line("Core", [file]), started=2 * SECOND)
    build.record(build.line("Other", []), started=4 * SECOND)
    problems = build.problems(file)
    expect(len(problems) == 1 and "A.swift" in problems[0] and "stale" in problems[0], f"got {problems}")


def test_a_module_the_last_build_did_not_compile_keeps_its_log(tmp_path: Path) -> None:
    """An incremental build logs only what it compiled; an unchanged module's earlier lines still count."""
    build = Build(tmp_path)
    file = at(tmp_path / "A.swift", SECOND)
    build.record(build.line("Core", [file]), started=2 * SECOND)
    build.record(started=3 * SECOND)
    expect(build.problems(file) == [], f"got {build.problems(file)}")


def test_the_newest_modules_come_first_in_the_log(tmp_path: Path) -> None:
    """SwiftLint uses the first command that names a file, so a renamed module's old lines come last."""
    build = Build(tmp_path)
    file = at(tmp_path / "A.swift", SECOND)
    build.record(build.line("Alpha", [file]), started=2 * SECOND)
    build.record(build.line("Beta", [file]), started=3 * SECOND)
    log = changed_files.compiler_log(build.modules)
    expect(re.findall(r"-module-name (\w+)", log) == ["Beta", "Alpha"], f"got {log}")
    expect("noise" not in log, "the log holds lines that are not compiler commands")


def analyzer_rules(config: str) -> set[str]:
    """The rules listed under ``analyzer_rules`` in .swiftlint.yml."""
    block = re.search(r"^analyzer_rules:\n((?:  - \w+\n)+)", config, re.MULTILINE)
    return set(re.findall(r"- (\w+)", block[1])) if block else set()


def test_every_analyzer_rule_runs_early_but_unused_declaration() -> None:
    """A new analyzer rule must be sorted: run it on the changed files, or say here why it needs every file.

    unused_declaration compares declarations with their uses in every file, so
    on a few files it reports ones that are used elsewhere.
    """
    early = set(re.findall(r"--only-rule (\w+)", STRICT_BUILD.read_text(encoding="utf-8")))
    configured = analyzer_rules((REPO / ".swiftlint.yml").read_text(encoding="utf-8"))
    expect(early | {"unused_declaration"} == configured, f"early {early}, configured {configured}")
    expect("unused_declaration" not in early, "unused_declaration cannot run on a few files")


def test_the_full_step_counts_the_same_kind_of_file() -> None:
    """The pathspecs that choose Swift files are the ones strict-build.sh counts with in the full step."""
    wanted = " ".join(f"'{spec}'" for spec in changed_files.SWIFT_FILES)
    expect(f"-- {wanted} |" in STRICT_BUILD.read_text(encoding="utf-8"), f"strict-build.sh does not count {wanted}")


FAKES = {
    "uname": "echo Darwin\n",
    "xcrun": "echo '{}'\n",
    # Runs the case's build script, which prints the log and sets the exit status.
    "xcodebuild": 'echo "$*" >>"${FAKE}/xcodebuild.calls"\n. "${FAKE}/build"\n',
}
# Records its arguments, one per line, then behaves as the case says.
FAKE_SWIFTLINT = 'printf "%s\\n" "$@" >"${FAKE}/swiftlint.arguments"\n. "${FAKE}/analyze"\n'


class Checkout:
    """A temporary checkout with the real scripts, one changed file, and fake tools."""

    def __init__(self, root: Path) -> None:
        """Copy the scripts in, change one file, and make a build and an analysis that succeed."""
        self.root = root
        self.fake = root.parent / "fake"
        for script in ("strict-build.sh", "ci/changed_files.py", "ci/strict_build.py"):
            write(root / "scripts" / script)
            shutil.copy(REPO / "scripts" / script, root / "scripts" / script)
        self.executable(root / "scripts" / "tools" / "swiftlint.sh", FAKE_SWIFTLINT)
        for name, body in FAKES.items():
            self.executable(self.fake / "bin" / name, body)
        self.file = write(root / "Watch App" / "Mine.swift")
        self.compiles(self.file)
        self.analyzes("Done analyzing! Found 0 violations, 0 serious in 1 file.")

    @staticmethod
    def executable(path: Path, body: str) -> None:
        """Write an executable bash script."""
        write(path, f"#!/usr/bin/env bash\n{body}").chmod(0o755)

    def compiles(self, *files: Path, then: str = "") -> None:
        """Make the next builds compile ``files`` as one module, then run ``then``."""
        line = Build(self.fake).line("Core", list(files))
        write(self.fake / "build", f"cat <<'LOG'\n{line}\nLOG\n{then}\n")

    def builds_nothing(self) -> None:
        """Make the next builds succeed with nothing to compile."""
        write(self.fake / "build", "echo '** TEST BUILD SUCCEEDED **'\n")

    def analyzes(self, output: str, status: int = 0) -> None:
        """Make SwiftLint print ``output`` and exit with ``status``."""
        write(self.fake / "analyze", f"cat <<'OUT'\n{output}\nOUT\nexit {status}\n")

    def run(self, *arguments: str) -> tuple[int, str]:
        """Run strict-build.sh; its exit status, and everything it printed."""
        environment = clean_environment() | {"FAKE": str(self.fake)}
        environment["PATH"] = f"{self.fake / 'bin'}{os.pathsep}{environment['PATH']}"
        command = [str(self.root / "scripts" / "strict-build.sh"), *arguments]
        done = subprocess.run(
            command, check=False, env=environment, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True
        )
        return done.returncode, done.stdout

    def fails(self, *wanted: str) -> None:
        """Run ``--changed`` and expect it to fail, printing each text in ``wanted``."""
        status, output = self.run("--changed")
        expect(status != 0, f"passed:\n{output}")
        for text in wanted:
            expect(text in output, f"no {text!r} in:\n{output}")

    def passes(self) -> str:
        """Run ``--changed``, expect it to pass, and return what it printed."""
        status, output = self.run("--changed")
        expect(status == 0, f"exited {status}:\n{output}")
        return output


def test_the_command_analyzes_the_changed_file_by_its_absolute_path(tmp_path: Path) -> None:
    """SwiftLint finds no compiler arguments for a relative path, and then exits 0 having analyzed nothing."""
    checkout = Checkout(new_repository(tmp_path))
    checkout.passes()
    arguments = (checkout.fake / "swiftlint.arguments").read_text(encoding="utf-8").splitlines()
    expect(arguments[0] == "analyze" and "--strict" in arguments, f"got {arguments}")
    expect(arguments[-1] == str(checkout.file), f"got {arguments}")
    expect("unused_import" in arguments and "unused_declaration" not in arguments, f"got {arguments}")


def test_the_command_fails_before_building_when_nothing_changed(tmp_path: Path) -> None:
    """A branch with no Swift change is told so at once, and does not pass."""
    checkout = Checkout(new_repository(tmp_path))
    checkout.file.unlink()
    checkout.fails("no Swift file")
    expect(not (checkout.fake / "xcodebuild.calls").exists(), "it built with nothing to analyze")


def test_the_command_fails_when_the_analyzer_finds_a_violation(tmp_path: Path) -> None:
    """An unused import fails the command and its line is shown."""
    checkout = Checkout(new_repository(tmp_path))
    violation = f"{checkout.file}:1:1: error: Unused Import Violation: (unused_import)"
    checkout.analyzes(f"{violation}\nDone analyzing! Found 1 violation, 1 serious in 1 file.", status=2)
    checkout.fails(violation)


def test_the_command_fails_when_the_analyzer_crashes(tmp_path: Path) -> None:
    """A SourceKit segfault fails the command, which says how to find the file."""
    checkout = Checkout(new_repository(tmp_path))
    checkout.analyzes("Collecting 'Mine.swift' (1/1)", status=139)
    checkout.fails("exit 139", "Collecting 'Mine.swift' (1/1)")


def test_the_command_fails_when_the_analyzer_prints_no_summary(tmp_path: Path) -> None:
    """An analyzer that exits 0 without a summary did not finish."""
    checkout = Checkout(new_repository(tmp_path))
    checkout.analyzes("Collecting 'Mine.swift' (1/1)")
    checkout.fails("no summary line")


def test_the_command_fails_when_fewer_files_were_analyzed_than_changed(tmp_path: Path) -> None:
    """None of one, and one of two, both fail, though SwiftLint exits 0."""
    checkout = Checkout(new_repository(tmp_path))
    checkout.analyzes("Done analyzing! Found 0 violations, 0 serious in 0 files.")
    checkout.fails("analyzed 0 files")
    second = write(checkout.root / "Second.swift")
    checkout.compiles(checkout.file, second)
    checkout.analyzes("Done analyzing! Found 0 violations, 0 serious in 1 file.")
    checkout.fails("analyzed 1 files, expected all 2")


def test_the_command_treats_sourcekit_errors_as_the_full_step_does(tmp_path: Path) -> None:
    """The known CardFrame.swift line passes, and any other error line fails."""
    checkout = Checkout(new_repository(tmp_path))
    known = (
        "/x/Packages/ChronoTarotKit/Sources/DesignSystem/CardFrame.swift:39:58: error: value of type 'GeometryProxy' "
        "has no member 'concentricCornerRadii'"
    )
    summary = "Done analyzing! Found 0 violations, 0 serious in 1 file."
    checkout.analyzes(f"{known}\n{summary}")
    checkout.passes()
    checkout.analyzes(f"{known.replace('39:58', '40:58')}\n{summary}")
    checkout.fails("outside the known SourceKit noise")


def test_the_command_fails_when_the_build_did_not_compile_the_file(tmp_path: Path) -> None:
    """A changed file that is in no target fails before SwiftLint can pass over it."""
    checkout = Checkout(new_repository(tmp_path))
    checkout.compiles(checkout.root / "Old.swift")
    checkout.fails("Mine.swift", "not in the compiler log")


def test_the_command_fails_when_the_file_changed_during_the_build(tmp_path: Path) -> None:
    """The log is stale for a file edited after the build began: the build may have read the old text."""
    checkout = Checkout(new_repository(tmp_path))
    checkout.compiles(checkout.file, then=f"touch -t 209901010000 '{checkout.file}'")
    checkout.fails("Mine.swift", "stale")


def test_the_command_fails_when_the_build_fails(tmp_path: Path) -> None:
    """A compile error stops the command."""
    checkout = Checkout(new_repository(tmp_path))
    checkout.compiles(checkout.file, then="echo 'A.swift:1:1: error: no'; exit 65")
    checkout.fails("A.swift:1:1: error: no", "the watch build failed")


def test_a_file_only_the_storekit_tests_scheme_compiles_is_analyzed(tmp_path: Path) -> None:
    """The watch scheme never builds the StoreKit tests, so their own scheme is built too (docs/adr/0036)."""
    checkout = Checkout(new_repository(tmp_path))
    script = (checkout.fake / "build").read_text(encoding="utf-8")
    write(checkout.fake / "build", f'if [[ "$*" == *"-scheme StoreKitTests"* ]]; then\n{script}\nfi\n')
    checkout.passes()


def test_a_failed_build_of_the_storekit_tests_fails_the_command(tmp_path: Path) -> None:
    """The second build counts as the first does, and what the first compiled is remembered."""
    checkout = Checkout(new_repository(tmp_path))
    script = (checkout.fake / "build").read_text(encoding="utf-8")
    write(checkout.fake / "build", f'if [[ "$*" == *"-scheme StoreKitTests"* ]]; then exit 65; fi\n{script}')
    checkout.fails("the store build failed")
    checkout.builds_nothing()
    checkout.passes()


def test_a_second_run_with_nothing_to_build_still_analyzes(tmp_path: Path) -> None:
    """The commands of an earlier build are kept, so a run after a warm build passes on them."""
    checkout = Checkout(new_repository(tmp_path))
    checkout.passes()
    checkout.builds_nothing()
    checkout.passes()


def test_modules_a_failed_build_compiled_are_remembered(tmp_path: Path) -> None:
    """After a failed build is fixed, the next build does not compile, or log, the modules that had succeeded."""
    checkout = Checkout(new_repository(tmp_path))
    checkout.compiles(checkout.file, then="exit 65")
    checkout.fails("the watch build failed")
    checkout.builds_nothing()
    checkout.passes()


def test_an_unknown_argument_prints_the_usage(tmp_path: Path) -> None:
    """A typo does not fall back to another mode."""
    checkout = Checkout(new_repository(tmp_path))
    status, output = checkout.run("--change")
    expect(status == USAGE_ERROR and "--changed" in output, f"exited {status}:\n{output}")
