"""``scripts/deck build``: the command around ``deck_tool.build`` (docs/SPEC.md 8.4, TOOL-2).

``deck_tool.cli`` imports this module only for ``build``, so ``validate`` and
``budget`` never load Pillow or pillow-heif.
"""

from __future__ import annotations

import json
import sys
from typing import TYPE_CHECKING

from deck_tool import budget, build

if TYPE_CHECKING:
    import argparse
    from pathlib import Path

OK, FAILED = 0, 1


def run(parser: argparse.ArgumentParser, scans: Path, pack: Path, *, as_json: bool) -> int:
    """Build ``pack`` from ``scans`` and print its size report; return the exit code."""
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
        return FAILED
    except build.BuildError as error:
        print(f"scripts/deck: {error}", file=sys.stderr)
        return FAILED
    _print_report(pack, report, as_json=as_json)
    return OK


def _print_report(pack: Path, report: budget.BudgetReport, *, as_json: bool) -> None:
    """The size report of one built pack: three lines, or one JSON document."""
    if as_json:
        print(json.dumps({"pack": pack.name, **budget.as_json(report)}, indent=2))
        return
    for line in budget.render(report):
        print(line)
