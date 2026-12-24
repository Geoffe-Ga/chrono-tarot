"""The development packs (docs/adr/0016, docs/adr/0030): generated, valid, and the same as the committed copies.

One generation into a temporary directory is shared by the tests. Images are
compared by their decoded size and colour, never by their HEIC bytes, which
libheif and x265 may change between machines (see test_build.py).
"""

from __future__ import annotations

import functools
import itertools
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
    """The packs generated once into a temporary directory kept for the session."""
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


def test_the_generated_packs_pass_validate() -> None:
    """The generator writes packs that break no rule, on their own base text."""
    root = generated()
    for pack in development.PACKS:
        problems = validate.validate_pack(
            root / pack.identifier, root / development.BASE_TEXT, schema_path=ROOT / "schemas" / "deck.schema.json"
        )
        expect(problems == [], f"{pack.identifier}: {problems}")


def test_the_committed_packs_are_exactly_the_generated_ones() -> None:
    """DevelopmentDecks/ holds no pack the generator does not write, so none has art from anywhere else."""
    committed = sorted(path.name for path in COMMITTED.iterdir() if path.is_dir())
    expect(committed == ["development", "premium-test"], f"{committed}")
    expect(committed == sorted(pack.identifier for pack in development.PACKS), f"{committed}")


def test_the_committed_text_is_what_the_generator_writes() -> None:
    """DevelopmentDecks/ has not drifted from the script: the JSON files are byte for byte the same."""
    root = generated()
    manifests = [f"{pack.identifier}/{development.MANIFEST}" for pack in development.PACKS]
    for relative in (development.BASE_TEXT, *manifests):
        expect(
            (COMMITTED / relative).read_bytes() == (root / relative).read_bytes(),
            f"{relative} differs from scripts/development-deck's output; run it and commit the result",
        )


def test_the_committed_images_are_the_generated_colours_at_the_built_sizes() -> None:
    """Every committed card and thumbnail is its position's colour, at the size build makes."""
    for pack, position in itertools.product(development.PACKS, ALL):
        for folder, expected in (("cards", CARD), ("thumbs", THUMB)):
            image = COMMITTED / pack.identifier / folder / f"{position}.heic"
            expect(size(image) == expected, f"{image}: {size(image)}")
            found = centre(image)
            wanted = development.pack_colour(pack, position)
            expect(
                all(abs(a - b) <= TOLERANCE for a, b in zip(found, wanted, strict=True)),
                f"{image}: {found}, expected about {wanted}",
            )


def test_one_pack_is_free_and_the_other_premium() -> None:
    """Debug builds open on the free pack, and list the premium one as a deck to own (IAP-11)."""
    access = {pack.identifier: development.manifest(pack)["access"] for pack in development.PACKS}
    expect(access["development"] == {"kind": "free"}, f"{access}")
    expect(
        access["premium-test"] == {"kind": "premium", "productID": "com.creekmasons.ChronoTarot.deck.premium-test"},
        f"{access}",
    )


def test_the_packs_are_original_and_marked_as_development_only() -> None:
    """Each provenance record says the pack is generated and never sold."""
    for pack in development.PACKS:
        provenance = json.dumps(development.manifest(pack)["provenance"])
        expect("Debug builds" in provenance and "never sold" in provenance, provenance)
        expect("No scan, photograph or third-party work" in provenance, provenance)


def test_colours_differ_from_card_to_card_and_stay_in_range() -> None:
    """Each position has its own colour, so a draw visibly changes the card."""
    for pack in development.PACKS:
        expect(
            len({development.pack_colour(pack, position) for position in ALL}) == len(ALL),
            f"two positions of {pack.identifier} share a colour",
        )
    free, premium = development.PACKS
    for position in ALL:
        expect(
            development.pack_colour(free, position) != development.pack_colour(premium, position),
            f"{position} looks the same in both packs, so a change of deck would not show",
        )
    colours = [development.colour(position) for position in ALL]
    expect(all(0 <= channel <= CHANNEL_MAX for rgb in colours for channel in rgb), f"{colours}")


def test_the_script_is_executable_and_names_its_output() -> None:
    """``scripts/development-deck`` runs, and writes into DevelopmentDecks/ only."""
    script = ROOT / "scripts" / "development-deck"
    expect(os.access(script, os.X_OK), "scripts/development-deck is not executable")
    source = script.read_text(encoding="utf-8")
    expect("development.ROOT_NAME" in source, "the script should write to development.ROOT_NAME")
