"""Paths and helpers the deck tool's tests share.

The checks raise AssertionError through ``expect`` rather than using bare
``assert``: the repository's lint forbids ``assert`` statements in Python.
"""

from __future__ import annotations

import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
FIXTURES = ROOT / "Packages" / "ChronoTarotKit" / "Tests" / "TarotCoreTests" / "Fixtures"
DECKS = FIXTURES / "decks"
BASE_TEXTS = FIXTURES / "base-text"
BASE_TEXT = BASE_TEXTS / "base-text.json"
VALID_PACK = DECKS / "fixture-deck"
EXPECTATIONS = FIXTURES / "expectations.json"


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


def copy_pack(source: Path, destination: Path) -> Path:
    """Copy a fixture pack into ``destination``, so a test can break it there."""
    return Path(shutil.copytree(source, destination / source.name))
