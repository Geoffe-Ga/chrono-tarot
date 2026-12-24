"""The development packs: placeholder text and art for Debug builds only (docs/adr/0016).

``scripts/development-deck`` writes ``DevelopmentDecks/``: a ``base-text.json``
of placeholder text, and two packs, whose card images and thumbnails ``build``
makes from flat colour scans generated here, one colour per position:
``development``, the free deck a Debug build opens on, and ``premium-test``,
a premium deck that exercises the catalog and entitlements (IAP-11,
docs/adr/0030). Nothing is downloaded and nothing third-party is used, so the
provenance records can say each pack is this repository's own work.

The app bundles ``DevelopmentDecks/`` in Debug builds only, and the archive
guard fails a Release archive that holds it (scripts/ci/archive_guard.py).
The script is deterministic: the same pins write the same text and the same
pixels.
"""

from __future__ import annotations

import json
import tempfile
from dataclasses import dataclass
from pathlib import Path
from typing import TYPE_CHECKING

from PIL import Image

from deck_tool import build
from deck_tool.positions import ALL

if TYPE_CHECKING:
    from deck_tool import budget

ROOT_NAME = "DevelopmentDecks"
PACK_ID = "development"
PREMIUM_ID = "premium-test"
BASE_TEXT = "base-text.json"
MANIFEST = "deck.json"
# 11:19, the aspect ratio below, and larger than the card build makes, so
# nothing is scaled up.
ASPECT_RATIO = (11, 19)
SCAN_SIZE = (440, 760)
# One hue per group; the number shades it, so neighbouring cards differ.
GROUP_COLOURS: dict[str, tuple[int, int, int]] = {
    "major": (92, 64, 160),
    "wands": (176, 84, 40),
    "cups": (40, 104, 176),
    "swords": (96, 112, 128),
    "pentacles": (56, 136, 72),
}
SHADE_STEP = 4


@dataclass(frozen=True)
class Pack:
    """What tells one development pack from another; everything else is the same in both."""

    identifier: str
    name: str
    access: dict[str, str]
    theme: dict[str, object]
    preview_cards: tuple[str, ...]
    # Which channel of a position's colour becomes red, green and blue, so a
    # card of one pack never looks like the same card of the other.
    channels: tuple[int, int, int]
    purpose: str


PACKS = (
    Pack(
        identifier=PACK_ID,
        name="Development Deck",
        access={"kind": "free"},
        theme={"accent": "#C9A227", "gradient": ["#1B1030", "#2A1B5E", "#3B2A7A"]},
        preview_cards=("major.00", "major.01", "major.02", "major.03"),
        channels=(0, 1, 2),
        purpose="Placeholder art and text for development builds of ChronoTarot.",
    ),
    Pack(
        identifier=PREMIUM_ID,
        name="Premium Test Deck",
        # No such product is for sale: App Store Connect never lists it.
        access={"kind": "premium", "productID": "com.creekmasons.ChronoTarot.deck.premium-test"},
        theme={"accent": "#7FD1C7", "gradient": ["#0B1F1E", "#12302E", "#1B4542"]},
        preview_cards=("major.04", "major.05", "cups.01", "swords.01"),
        channels=(1, 2, 0),
        purpose="Placeholder art and text for testing decks that are bought, in development builds of ChronoTarot.",
    ),
)


def colour(position: str) -> tuple[int, int, int]:
    """The flat colour of a position's placeholder card in the free pack."""
    group, number = position.split(".")
    lift = int(number) * SHADE_STEP
    red, green, blue = GROUP_COLOURS[group]
    return (min(red + lift, 255), min(green + lift, 255), min(blue + lift, 255))


def _entry(position: str) -> dict[str, object]:
    return {
        "title": f"Placeholder {position}",
        "upright": f"Placeholder upright meaning for {position}, for development builds only.",
        "reversed": f"Placeholder reversed meaning for {position}, for development builds only.",
        "uprightKeywords": ["placeholder", "development only", f"upright {position}"],
        "reversedKeywords": ["stand-in", "not for release", f"reversed {position}"],
        "summary": f"Placeholder summary for {position}.",
    }


def base_text() -> dict[str, object]:
    """The placeholder base text: every position, every field."""
    return {"schemaVersion": 1, "cards": {position: _entry(position) for position in ALL}}


def pack_colour(pack: Pack, position: str) -> tuple[int, int, int]:
    """The flat colour of a position's placeholder card in ``pack``."""
    channels = colour(position)
    red, green, blue = pack.channels
    return (channels[red], channels[green], channels[blue])


def manifest(pack: Pack) -> dict[str, object]:
    """A development pack's ``deck.json``."""
    return {
        "schemaVersion": 1,
        "id": pack.identifier,
        "name": pack.name,
        "structure": "tarot78",
        "access": pack.access,
        "aspectRatio": list(ASPECT_RATIO),
        "theme": pack.theme,
        "groups": {
            "major": "Major Arcana",
            "wands": "Wands",
            "cups": "Cups",
            "swords": "Swords",
            "pentacles": "Pentacles",
        },
        "previewCards": list(pack.preview_cards),
        "provenance": {
            "work": (
                f"{pack.purpose} It is not a tarot deck, "
                "is bundled only in Debug builds, and is never sold (docs/adr/0016)."
            ),
            "source": (
                "Generated by scripts/development-deck: one flat colour per position, encoded by "
                "scripts/deck build. No scan, photograph or third-party work is used."
            ),
            "rights": "Original to this repository, which holds every right to it.",
        },
    }


def json_text(document: dict[str, object]) -> str:
    """A document as the repository writes JSON: two-space indent, UTF-8, a final newline."""
    return json.dumps(document, indent=2, ensure_ascii=False) + "\n"


def write_scans(pack: Pack, directory: Path) -> None:
    """One flat colour scan per position of ``pack``, ``<position>.png``, in ``directory``."""
    for position in ALL:
        Image.new("RGB", SCAN_SIZE, pack_colour(pack, position)).save(directory / f"{position}.png")


def generate(root: Path) -> dict[str, budget.BudgetReport]:
    """Write the base text and every pack under ``root``; return each pack's size report, by identifier.

    Raises:
        build.BuildError: the images could not be built within budget.
    """
    root.mkdir(parents=True, exist_ok=True)
    (root / BASE_TEXT).write_text(json_text(base_text()), encoding="utf-8")
    return {pack.identifier: _generate_pack(root, pack) for pack in PACKS}


def _generate_pack(root: Path, pack: Pack) -> budget.BudgetReport:
    directory = root / pack.identifier
    directory.mkdir(exist_ok=True)
    (directory / MANIFEST).write_text(json_text(manifest(pack)), encoding="utf-8")
    with tempfile.TemporaryDirectory() as scans:
        write_scans(pack, Path(scans))
        return build.build_pack(Path(scans), directory)
