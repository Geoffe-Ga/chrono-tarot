"""Paths and helpers the deck tool's tests share.

The checks raise AssertionError through ``expect`` rather than using bare
``assert``: the repository's lint forbids ``assert`` statements in Python.
"""

from __future__ import annotations

import contextlib
import io
import json
import shutil
from pathlib import Path
from typing import TYPE_CHECKING

from deck_tool import cli

if TYPE_CHECKING:
    from collections.abc import Callable

ROOT = Path(__file__).resolve().parents[3]
FIXTURES = ROOT / "Packages" / "ChronoTarotKit" / "Tests" / "TarotCoreTests" / "Fixtures"
DECKS = FIXTURES / "decks"
BASE_TEXTS = FIXTURES / "base-text"
BASE_TEXT = BASE_TEXTS / "base-text.json"
VALID_PACK = DECKS / "fixture-deck"
EXPECTATIONS = FIXTURES / "expectations.json"
USAGE_ERROR = 2


def expect(condition: object, message: str) -> None:
    """Fail the test with ``message`` unless ``condition`` holds."""
    if not condition:
        raise AssertionError(message)


def expectations() -> dict[str, dict[str, list[str]]]:
    """The rule identifiers each fixture breaks, in the order Swift reports them, by section."""
    loaded = json.loads(EXPECTATIONS.read_text(encoding="utf-8"))
    sections: dict[str, dict[str, list[str]]] = {"decks": loaded["decks"], "baseText": loaded["baseText"]}
    return sections


def white_space() -> list[int]:
    """The code points the deck rules treat as white space: Unicode's White_Space property."""
    listed: list[int] = json.loads(EXPECTATIONS.read_text(encoding="utf-8"))["whiteSpace"]
    return sorted(listed)


def unicode_version() -> str:
    """The Unicode version the shared fixtures assume, which Python's ``unicodedata`` must be."""
    version: str = json.loads(EXPECTATIONS.read_text(encoding="utf-8"))["unicodeVersion"]
    return version


def copy_pack(source: Path, destination: Path) -> Path:
    """Copy a fixture pack into ``destination``, so a test can break it there."""
    return Path(shutil.copytree(source, destination / source.name))


def run(*argv: str, root: Path = ROOT) -> tuple[int, list[str], str]:
    """Run ``scripts/deck`` in-process: its exit code, stdout lines and stderr."""
    out, err = io.StringIO(), io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
        try:
            code = cli.main(list(argv), root=root)
        except SystemExit as exit_:
            code = exit_.code if isinstance(exit_.code, int) else USAGE_ERROR
    return code, out.getvalue().splitlines(), err.getvalue()


def make_root(tmp_path: Path) -> Path:
    """An empty repository root holding only the schema."""
    root = tmp_path / "repo"
    (root / "schemas").mkdir(parents=True)
    shutil.copy(ROOT / "schemas" / "deck.schema.json", root / "schemas")
    return root


def failure[E: BaseException](kind: type[E], action: Callable[[], object]) -> E:
    """The ``kind`` of exception ``action`` raises; fail the test if it raises none."""
    try:
        action()
    except kind as error:
        return error
    message = f"expected {kind.__name__}, but nothing was raised"
    raise AssertionError(message)
