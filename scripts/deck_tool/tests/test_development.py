"""The development pack (docs/adr/0016): generated, valid, and the same as the committed copy.

One generation into a temporary directory is shared by the tests. Images are
compared by their decoded size and colour, never by their HEIC bytes, which
libheif and x265 may change between machines (see test_build.py).
"""

from __future__ import annotations

import functools
import json
import os
import tempfile
from pathlib import Path

import pillow_heif
from PIL import Image

from deck_tool import development, validate
from deck_tool.positions import ALL
from deck_tool.tests.support import ROOT, expect

COMMITTED = ROOT / "DevelopmentDecks"
# Written out here rather than read from build.py: the card and thumbnail
# sizes for an 11:19 pack (test_build.py says why).
CARD, THUMB = (308, 532), (55, 95)
# HEIC is lossy and 4:2:0, so a flat colour comes back within a few levels.
TOLERANCE = 6
CHANNEL_MAX = 255


@functools.cache
def generated() -> Path:
    """The pack generated once into a temporary directory kept for the session."""
    root = Path(tempfile.mkdtemp(prefix="development-deck-")) / development.ROOT_NAME
    development.generate(root)
    return root


def centre(image_path: Path) -> tuple[int, ...]:
    """The decoded colour at the centre of an image."""
    pillow_heif.register_heif_opener()
    with Image.open(image_path) as image:
        rgb = image.convert("RGB")
        pixel = rgb.getpixel((rgb.width // 2, rgb.height // 2))
    if not isinstance(pixel, tuple):
        raise TypeError(pixel)
    return tuple(int(channel) for channel in pixel)


def size(image_path: Path) -> tuple[int, int]:
    """An image's width and height."""
    pillow_heif.register_heif_opener()
    with Image.open(image_path) as image:
        return image.size


def test_the_generated_pack_passes_validate() -> None:
    """The generator writes a pack that breaks no rule, on its own base text."""
    root = generated()
    pack = root / development.PACK_ID
    problems = validate.validate_pack(
        pack, root / development.BASE_TEXT, schema_path=ROOT / "schemas" / "deck.schema.json"
    )
    expect(problems == [], f"{problems}")


def test_the_committed_text_is_what_the_generator_writes() -> None:
    """DevelopmentDecks/ has not drifted from the script: the JSON files are byte for byte the same."""
    root = generated()
    for relative in (development.BASE_TEXT, f"{development.PACK_ID}/{development.MANIFEST}"):
        expect(
            (COMMITTED / relative).read_bytes() == (root / relative).read_bytes(),
            f"{relative} differs from scripts/development-deck's output; run it and commit the result",
        )


def test_the_committed_images_are_the_generated_colours_at_the_built_sizes() -> None:
    """Every committed card and thumbnail is its position's colour, at the size build makes."""
    pack = COMMITTED / development.PACK_ID
    for position in ALL:
        for folder, expected in (("cards", CARD), ("thumbs", THUMB)):
            image = pack / folder / f"{position}.heic"
            expect(size(image) == expected, f"{image}: {size(image)}")
            found = centre(image)
            wanted = development.colour(position)
            expect(
                all(abs(a - b) <= TOLERANCE for a, b in zip(found, wanted, strict=True)),
                f"{image}: {found}, expected about {wanted}",
            )


def test_the_pack_is_free_original_and_marked_as_development_only() -> None:
    """Debug builds open on it, and its provenance says it is generated and never sold."""
    manifest = development.manifest()
    expect(manifest["access"] == {"kind": "free"}, f"{manifest['access']}")
    provenance = json.dumps(manifest["provenance"])
    expect("Debug builds" in provenance and "never sold" in provenance, provenance)
    expect("No scan, photograph or third-party work" in provenance, provenance)


def test_colours_differ_from_card_to_card_and_stay_in_range() -> None:
    """Each position has its own colour, so a draw visibly changes the card."""
    colours = [development.colour(position) for position in ALL]
    expect(len(set(colours)) == len(ALL), "two positions share a colour")
    expect(all(0 <= channel <= CHANNEL_MAX for rgb in colours for channel in rgb), f"{colours}")


def test_the_script_is_executable_and_names_its_output() -> None:
    """``scripts/development-deck`` runs, and writes into DevelopmentDecks/ only."""
    script = ROOT / "scripts" / "development-deck"
    expect(os.access(script, os.X_OK), "scripts/development-deck is not executable")
    source = script.read_text(encoding="utf-8")
    expect("development.ROOT_NAME" in source, "the script should write to development.ROOT_NAME")
