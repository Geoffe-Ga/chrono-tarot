"""The ``scripts/deck`` command line (docs/SPEC.md 8.4).

``scripts/deck validate [--base FILE] PACK...`` checks the named packs;
``scripts/deck validate --all`` checks every real pack under ``Decks/`` and
every fixture pack not named ``invalid-*``, and is what the ``deck-validate``
pre-commit hook runs. Each violation is one stdout line,
``<pack>: <rule>: <location>: <message>``. The exit code is 0 when every pack
passes, 1 on any violation or when ``--all`` finds no pack, and 2 on a usage
error or a file that cannot be read.

``scripts/deck budget [--json] PACK...`` (or ``--all``, what the
``deck-budget`` hook runs) measures packs against DATA-2, and
``scripts/deck build [--json] SCANS PACK`` makes a pack's images from scans
(TOOL-2). Both print the three-line size report on stdout and each broken
budget or failure as one stderr line, and exit 0 when every budget holds, 1
when one breaks or a build fails, and 2 on a usage error.
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from typing import TYPE_CHECKING

from deck_tool import budget, build, validate
from deck_tool.schema import SchemaUnusableError

if TYPE_CHECKING:
    from collections.abc import Sequence

ROOT = Path(__file__).resolve().parents[2]
CLEAN, VIOLATIONS, USAGE_ERROR = 0, 1, 2
# Where the base text for the real packs lives (Epic 2's base-text issues).
DECKS = Path("Decks")
DECKS_BASE_TEXT = DECKS / "base-text.json"
FIXTURES = Path("Packages/ChronoTarotKit/Tests/TarotCoreTests/Fixtures")
FIXTURE_DECKS = FIXTURES / "decks"
FIXTURE_BASE_TEXT = FIXTURES / "base-text" / "base-text.json"
INVALID_PREFIX = "invalid-"

Pack = tuple[Path, Path]


def _parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="scripts/deck", description="Prepare and check deck packs.")
    commands = parser.add_subparsers(dest="command", required=True)
    check = commands.add_parser("validate", help="check packs against the schema and docs/SPEC.md 8.5")
    check.add_argument("packs", nargs="*", type=Path, metavar="PACK", help="a pack directory, holding deck.json")
    check.add_argument("--all", action="store_true", dest="all_packs", help="every pack in Decks/ and the fixtures")
    check.add_argument("--base", type=Path, help=f"the base text to layer under (default {DECKS_BASE_TEXT})")
    weigh = commands.add_parser("budget", help="measure packs against the DATA-2 size budget")
    weigh.add_argument("packs", nargs="*", type=Path, metavar="PACK", help="a pack directory, holding deck.json")
    weigh.add_argument("--all", action="store_true", dest="all_packs", help="every pack in Decks/ and the fixtures")
    weigh.add_argument("--json", action="store_true", dest="as_json", help="print the report as JSON")
    make = commands.add_parser("build", help="make a pack's card images and thumbnails from scans")
    make.add_argument("scans", type=Path, metavar="SCANS", help="a directory of <position>.<png|jpg|tif> scans")
    make.add_argument("pack", type=Path, metavar="PACK", help="the pack directory, holding deck.json")
    make.add_argument("--json", action="store_true", dest="as_json", help="print the report as JSON")
    return parser


def discover(root: Path) -> list[Pack]:
    """Every real pack, with the real base text, then every valid fixture pack."""
    real = [(manifest.parent, root / DECKS_BASE_TEXT) for manifest in sorted((root / DECKS).glob("*/deck.json"))]
    fixtures = [
        (manifest.parent, root / FIXTURE_BASE_TEXT)
        for manifest in sorted((root / FIXTURE_DECKS).glob("*/deck.json"))
        if not manifest.parent.name.startswith(INVALID_PREFIX)
    ]
    return real + fixtures


def strays(root: Path) -> list[Path]:
    """Directories under ``Decks/`` that hold no ``deck.json``, which ``--all`` would otherwise skip."""
    decks = root / DECKS
    if not decks.is_dir():
        return []
    return sorted(path for path in decks.iterdir() if path.is_dir() and not (path / "deck.json").is_file())


def _all_packs(root: Path) -> list[Pack] | None:
    """What ``--all`` checks, or ``None`` after saying why there is nothing safe to check."""
    stray = strays(root)
    for path in stray:
        print(f"scripts/deck: {path} is not a deck pack: it has no deck.json", file=sys.stderr)
    found = discover(root)
    if not found:
        print(f"scripts/deck: no deck packs found under {DECKS}/ or {FIXTURE_DECKS}/", file=sys.stderr)
    return None if stray or not found else found


def _check(packs: list[Pack], root: Path) -> int:
    schema_path = root / "schemas" / "deck.schema.json"
    count = 0
    for pack, base in packs:
        for problem in validate.validate_pack(pack, base, schema_path=schema_path):
            print(f"{pack.name}: {problem.rule.value}: {problem.location}: {problem.message}")
            count += 1
    names = ", ".join(pack.name for pack, _ in packs)
    print(f"scripts/deck: {len(packs)} packs checked ({names}): {count} violations", file=sys.stderr)
    return VIOLATIONS if count else CLEAN


def _budget(packs: list[Path], *, as_json: bool) -> int:
    documents: list[dict[str, object]] = []
    failed = False
    for pack in packs:
        report = budget.measure(pack)
        if as_json:
            documents.append({"pack": pack.name, **budget.as_json(report)})
        else:
            for line in budget.render(report):
                print(f"{pack.name}: {line}")
        for problem in budget.problems(report):
            print(f"{pack.name}: {problem}", file=sys.stderr)
            failed = True
    if as_json:
        print(json.dumps(documents, indent=2))
    return VIOLATIONS if failed else CLEAN


def _build(parser: argparse.ArgumentParser, scans: Path, pack: Path, *, as_json: bool) -> int:
    if not scans.is_dir():
        parser.error(f"{scans} is not a directory of scans")
    if not (pack / "deck.json").is_file():
        parser.error(f"{pack} is not a deck pack: it has no deck.json")
    try:
        report = build.build_pack(scans, pack)
    except build.OverBudgetError as error:
        _print_report(pack, error.report, as_json=as_json)
        for problem in error.problems:
            print(f"scripts/deck: {problem}; {pack} was not changed", file=sys.stderr)
        return VIOLATIONS
    except build.BuildError as error:
        print(f"scripts/deck: {error}", file=sys.stderr)
        return VIOLATIONS
    _print_report(pack, report, as_json=as_json)
    return CLEAN


def _print_report(pack: Path, report: budget.BudgetReport, *, as_json: bool) -> None:
    """The size report of one built pack: three lines, or one JSON document."""
    if as_json:
        print(json.dumps({"pack": pack.name, **budget.as_json(report)}, indent=2))
        return
    for line in budget.render(report):
        print(line)


def _packs(parser: argparse.ArgumentParser, args: argparse.Namespace, root: Path) -> list[Pack] | None:
    """The packs ``validate`` or ``budget`` checks, each with its base text."""
    packs: list[Path] = args.packs
    if args.all_packs == bool(packs):
        parser.error("name one or more PACK directories, or pass --all")
    if args.all_packs:
        return _all_packs(root)
    base: Path = getattr(args, "base", None) or root / DECKS_BASE_TEXT
    found = [(pack, base) for pack in packs]
    for pack, _ in found:
        if not (pack / "deck.json").is_file():
            parser.error(f"{pack} is not a deck pack: it has no deck.json")
    return found


def main(argv: Sequence[str] | None = None, root: Path = ROOT) -> int:
    """Run the command; return its exit code."""
    parser = _parser()
    args = parser.parse_args(argv)
    if args.command == "build":
        return _build(parser, args.scans, args.pack, as_json=args.as_json)
    found = _packs(parser, args, root)
    if found is None:
        return VIOLATIONS
    if args.command == "budget":
        return _budget([pack for pack, _ in found], as_json=args.as_json)
    for _, base_text in found:
        if not base_text.is_file():
            parser.error(f"base text {base_text} not found; pass --base")
    try:
        return _check(found, root)
    except (OSError, SchemaUnusableError) as error:
        print(f"scripts/deck: {error}", file=sys.stderr)
        return USAGE_ERROR
