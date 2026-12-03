"""The ``build`` command: scans in, HEIC card images and thumbnails out (docs/SPEC.md 8.3 DATA-2, 8.4 TOOL-2).

Scans are generated in a temporary directory as gradients and flat colours,
so nothing large is committed and nothing is random. The assertions read
dimensions, pixels and sizes from the decoded output, never exact HEIC bytes
across machines: libheif and x265 may change them between versions.
"""

from __future__ import annotations

import functools
import json
import re
import shutil
import subprocess
import sys
from typing import TYPE_CHECKING

import pillow_heif
from PIL import Image, ImageCms

from deck_tool import budget, build, validate
from deck_tool.positions import ALL
from deck_tool.tests.support import BASE_TEXT, ROOT, VALID_PACK, copy_pack, expect, failure, run

if TYPE_CHECKING:
    from pathlib import Path

# Written out here rather than read from build.py, so the tests do not take
# their expectations from the code they check. The card is 11:19 at the
# smallest exact multiple that fills the largest supported display's height,
# 514 px on Apple Watch Ultra 3 and Ultra 4; the thumbnail is 11:19 at the
# smallest multiple that fills 88 px, a 44 pt list row at @2x.
CARD = (308, 532)
THUMB = (55, 95)
SCAN = (440, 760)  # 11:19, larger than the card.
OK, FAILED, USAGE_ERROR = 0, 1, 2
RED, GREEN, BLUE = (255, 0, 0), (0, 255, 0), (0, 0, 255)
FAINT, STRONG = 60, 200
SIXTEEN_BIT_GRAY, GRAY_TOLERANCE = 30_000, 2
EIGHT_BIT, CHROMA_420 = 8, 420
# Only mypy installs the image libraries: validate and budget never import them.
HOOKS_WITH_PILLOW = 1


def gradient(size: tuple[int, int]) -> Image.Image:
    """A deterministic RGB gradient of ``size``: red across, green down, blue constant."""
    across = Image.linear_gradient("L").rotate(90).resize(size)
    down = Image.linear_gradient("L").resize(size)
    return Image.merge("RGB", (across, down, Image.new("L", size, 96)))


def make_scans(folder: Path, size: tuple[int, int] = SCAN) -> Path:
    """A scan for every position, all the same gradient PNG."""
    folder.mkdir(parents=True, exist_ok=True)
    first = folder / f"{ALL[0]}.png"
    gradient(size).save(first, format="PNG")
    for position in ALL[1:]:
        shutil.copyfile(first, folder / f"{position}.png")
    return folder


def decoded(path: Path) -> Image.Image:
    """The HEIC file at ``path`` as a Pillow image."""
    return pillow_heif.open_heif(path).to_pillow()


def pixel(image: Image.Image, at: tuple[int, int]) -> tuple[int, ...]:
    """The channel values of one pixel of an RGB image."""
    value = image.getpixel(at)
    if not isinstance(value, tuple):
        message = f"expected an RGB pixel at {at}, got {value!r}"
        raise TypeError(message)
    return tuple(int(channel) for channel in value)


def swapped_primaries() -> bytes:
    """An RGB ICC profile with sRGB's red and green primaries exchanged.

    A pure red pixel tagged with it is sRGB green, so an encoder that ignores
    the profile writes red and one that converts to sRGB writes green.
    """
    data = bytearray(ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes())
    header, entry = 128, 12
    count = int.from_bytes(data[header : header + 4], "big")
    offsets = {
        bytes(data[header + 4 + entry * index : header + 8 + entry * index]): header + 4 + entry * index
        for index in range(count)
    }
    red, green = offsets[b"rXYZ"], offsets[b"gXYZ"]
    data[red + 4 : red + 12], data[green + 4 : green + 12] = data[green + 4 : green + 12], data[red + 4 : red + 12]
    return bytes(data)


def test_the_sizes_derive_from_the_largest_display_and_the_aspect_ratio() -> None:
    """11:19 gives the recorded sizes; another ratio gives its own exact multiple."""
    expect(build.card_size((11, 19)) == CARD, f"card {build.card_size((11, 19))}")
    expect(build.thumb_size((11, 19)) == THUMB, f"thumbnail {build.thumb_size((11, 19))}")
    expect(build.card_size((22, 38)) == CARD, f"22:38 is 11:19: {build.card_size((22, 38))}")
    expect(build.thumb_size((22, 38)) == THUMB, f"22:38 is 11:19: {build.thumb_size((22, 38))}")
    wide = build.card_size((19, 11))  # Width-bound on a 422 x 514 display: 19 x 23 = 437 covers 422.
    expect(wide == (437, 253), f"a 19:11 card is {wide}")


def test_a_card_is_encoded_as_heic_at_the_card_size(tmp_path: Path) -> None:
    """HEIC brand, 8-bit 4:2:0, no alpha, exactly the card size."""
    scan = tmp_path / "major.00.png"
    gradient(SCAN).save(scan)
    output = tmp_path / "major.00.heic"
    build.encode(build.prepare(scan, "major.00", CARD), output)
    heif = pillow_heif.open_heif(output)
    expect(heif.mimetype == "image/heic", f"mimetype {heif.mimetype}")
    expect(heif.size == CARD, f"size {heif.size}")
    expect(not heif.has_alpha, "a card has no alpha plane")
    expect(heif.info["bit_depth"] == EIGHT_BIT and heif.info["chroma"] == CHROMA_420, f"depth, chroma {heif.info}")


def test_a_scan_of_another_aspect_is_cropped_not_stretched(tmp_path: Path) -> None:
    """A square scan with red margins outside the centred 11:19 region comes out all blue."""
    side = 1900
    square = Image.new("RGB", (side, side), RED)
    square.paste(BLUE, (400, 0, 1500, side))  # The centred 1100 x 1900 region is 11:19.
    scan = tmp_path / "major.01.png"
    square.save(scan)
    output = tmp_path / "major.01.heic"
    build.encode(build.prepare(scan, "major.01", CARD), output)
    image = decoded(output)
    expect(image.size == CARD, f"size {image.size}")
    for x in (0, CARD[0] // 2, CARD[0] - 1):
        red, _, blue = pixel(image, (x, CARD[1] // 2))
        expect(red < FAINT and blue > STRONG, f"pixel at x={x} is ({red}, _, {blue}), not blue")


def test_a_scan_smaller_than_the_card_fails_naming_the_position(tmp_path: Path) -> None:
    """Scans are never enlarged."""
    scan = tmp_path / "cups.03.png"
    gradient((CARD[0] - 1, CARD[1] - 1)).save(scan)
    error = failure(build.ScanTooSmallError, lambda: build.prepare(scan, "cups.03", CARD))
    expect(re.match(r"^cups\.03: .*never enlarged$", str(error)), f"message {error}")


def test_a_scan_tall_enough_but_too_narrow_after_cropping_fails(tmp_path: Path) -> None:
    """The guard applies to the cropped region, not the scan as a whole."""
    scan = tmp_path / "cups.04.png"
    gradient((CARD[0] - 1, CARD[1] * 3)).save(scan)
    error = failure(build.ScanTooSmallError, lambda: build.prepare(scan, "cups.04", CARD))
    expect(re.match(r"^cups\.04: .*never enlarged$", str(error)), f"message {error}")


def test_metadata_is_stripped(tmp_path: Path) -> None:
    """EXIF, XMP and ICC data in a scan never reach the output."""
    exif = Image.Exif()
    exif[0x010F] = "Scanner Maker"  # Make
    exif[0x8825] = {2: (51.0, 30.0, 0.0)}  # GPS latitude
    scan = tmp_path / "major.02.jpg"
    gradient(SCAN).save(
        scan,
        format="JPEG",
        exif=exif,
        xmp=b'<x:xmpmeta xmlns:x="adobe:ns:meta/">scanner</x:xmpmeta>',
        icc_profile=ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes(),
    )
    with Image.open(scan) as source:
        expect(source.getexif() and "xmp" in source.info and "icc_profile" in source.info, "the scan carries metadata")
    output = tmp_path / "major.02.heic"
    build.encode(build.prepare(scan, "major.02", CARD), output)
    info = pillow_heif.open_heif(output).info
    expect(not info.get("exif"), f"EXIF in the output: {info.get('exif')!r}")
    expect(not info.get("xmp"), f"XMP in the output: {info.get('xmp')!r}")
    expect(not info.get("icc_profile"), "an ICC profile in the output")
    expect(info.get("metadata") in (None, []), f"other metadata in the output: {info.get('metadata')}")


def test_colour_is_converted_to_srgb(tmp_path: Path) -> None:
    """A scan's ICC profile is applied: red under a profile whose red is sRGB green comes out green."""
    scan = tmp_path / "major.03.png"
    Image.new("RGB", SCAN, RED).save(scan, icc_profile=swapped_primaries())
    output = tmp_path / "major.03.heic"
    build.encode(build.prepare(scan, "major.03", CARD), output)
    red, green, _ = pixel(decoded(output), (CARD[0] // 2, CARD[1] // 2))
    expect(green > STRONG and red < FAINT, f"centre pixel is ({red}, {green}, _), not sRGB green")
    nclx = pillow_heif.open_heif(output).info["nclx_profile"]
    srgb_primaries, srgb_transfer = 1, 13
    expect(
        nclx["color_primaries"] == srgb_primaries and nclx["transfer_characteristics"] == srgb_transfer,
        f"the output is not tagged sRGB: {nclx}",
    )


def test_a_transparent_scan_is_flattened_onto_white(tmp_path: Path) -> None:
    """Transparent pixels become white paper, whatever RGB they store; opaque ones keep their colour."""
    scan = tmp_path / "major.04.png"
    image = Image.new("RGBA", SCAN, (*GREEN, 0))
    image.paste((*BLUE, 255), (SCAN[0] // 2, 0, SCAN[0], SCAN[1]))
    image.save(scan)
    output = tmp_path / "major.04.heic"
    build.encode(build.prepare(scan, "major.04", CARD), output)
    expect(not pillow_heif.open_heif(output).has_alpha, "an alpha plane in the output")
    left = pixel(decoded(output), (CARD[0] // 4, CARD[1] // 2))
    right = pixel(decoded(output), (CARD[0] * 3 // 4, CARD[1] // 2))
    expect(min(left) > STRONG, f"a transparent pixel came out {left}, not white")
    expect(right[0] < FAINT and right[2] > STRONG, f"an opaque blue pixel came out {right}")


def test_an_upright_scan_is_made_from_its_exif_orientation(tmp_path: Path) -> None:
    """Orientation 6 (rotate 90 degrees clockwise to view): the stored left edge becomes the top."""
    stored = Image.new("RGB", (SCAN[1], SCAN[0]), BLUE)  # Landscape as stored.
    stored.paste(RED, (0, 0, SCAN[1] // 2, SCAN[0]))  # Left half red, so the top half once upright.
    exif = Image.Exif()
    exif[0x0112] = 6  # Orientation
    scan = tmp_path / "major.07.png"
    stored.save(scan, exif=exif)
    output = tmp_path / "major.07.heic"
    build.encode(build.prepare(scan, "major.07", CARD), output)
    image = decoded(output)
    top = pixel(image, (CARD[0] * 3 // 4, CARD[1] // 8))
    bottom = pixel(image, (CARD[0] // 4, CARD[1] * 7 // 8))
    expect(top[0] > STRONG and top[2] < FAINT, f"the top is {top}, not red")
    expect(bottom[2] > STRONG and bottom[0] < FAINT, f"the bottom is {bottom}, not blue")


def test_a_16_bit_gray_scan_is_scaled_to_8_bits_not_clipped(tmp_path: Path) -> None:
    """16-bit gray PNG and TIFF, with and without an ICC profile: 30 000 of 65 535 is 117 of 255, not white."""
    srgb = ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB")).tobytes()
    for suffix in (".png", ".tif"):
        for icc in (None, srgb):
            scan = tmp_path / f"cups.0{len(suffix)}{'-icc' if icc else ''}{suffix}"
            Image.new("I;16", SCAN, SIXTEEN_BIT_GRAY).save(scan, icc_profile=icc)
            output = tmp_path / f"{scan.name}.heic"
            build.encode(build.prepare(scan, "cups.05", CARD), output)
            value = pixel(decoded(output), (CARD[0] // 2, CARD[1] // 2))
            expected = round(SIXTEEN_BIT_GRAY / 257)
            close = all(abs(channel - expected) <= GRAY_TOLERANCE for channel in value)
            expect(close, f"{scan.name}: {value}, expected about {expected}")


def test_32_bit_integer_and_floating_point_scans_are_rejected(tmp_path: Path) -> None:
    """Their range is not defined, so they cannot be scaled faithfully."""
    for mode in ("I", "F"):
        scan = tmp_path / f"cups.06-{mode}.tif"
        Image.new(mode, SCAN, SIXTEEN_BIT_GRAY).save(scan)
        error = failure(build.UnreadableScanError, functools.partial(build.prepare, scan, "cups.06", CARD))
        expect(str(error).startswith("cups.06: ") and "8- or 16-bit" in str(error), f"{mode}: message {error}")


def test_the_same_scan_encodes_to_the_same_bytes(tmp_path: Path) -> None:
    """Encoding is single-threaded and carries no timestamp, so a rebuild changes nothing."""
    scan = tmp_path / "major.05.png"
    gradient(SCAN).save(scan)
    first, second = tmp_path / "first.heic", tmp_path / "second.heic"
    build.encode(build.prepare(scan, "major.05", CARD), first)
    build.encode(build.prepare(scan, "major.05", CARD), second)
    expect(first.read_bytes() == second.read_bytes(), "two encodes of one scan differ")


def test_an_unreadable_scan_fails_with_one_line_naming_the_position(tmp_path: Path) -> None:
    """A corrupt file is a typed error with a one-line message, not a traceback."""
    scan = tmp_path / "major.06.png"
    scan.write_bytes(b"\x89PNG\r\n\x1a\n not really a PNG")
    error = failure(build.UnreadableScanError, lambda: build.prepare(scan, "major.06", CARD))
    expect(str(error).startswith("major.06: major.06.png cannot be read"), f"message {error}")
    expect("\n" not in str(error), f"a multi-line message: {error!r}")


def test_a_missing_scan_fails_naming_the_position(tmp_path: Path) -> None:
    """Every position needs a scan."""
    scans = make_scans(tmp_path / "scans")
    (scans / "wands.07.png").unlink()
    error = failure(build.MissingScanError, lambda: build.find_scans(scans))
    expect(str(error).startswith("wands.07: no scan"), f"message {error}")


def test_an_unknown_file_among_the_scans_fails_naming_it(tmp_path: Path) -> None:
    """No orphans: anything that is not a scan of a position is an error."""
    for name in ("notes.txt", "major.22.png", "major.00.gif", "major.00.png.bak"):
        scans = make_scans(tmp_path / name / "scans")
        if name == "major.00.gif":
            (scans / "major.00.png").unlink()
        (scans / name).write_bytes(b"")
        error = failure(build.UnknownScanError, functools.partial(build.find_scans, scans))
        expect(str(error).startswith(f"{name} in "), f"{name}: message {error}")


def test_two_scans_of_one_position_fail(tmp_path: Path) -> None:
    """``major.00.png`` and ``major.00.jpg`` cannot both be the source."""
    scans = make_scans(tmp_path / "scans")
    shutil.copyfile(scans / "major.00.png", scans / "major.00.jpg")
    error = failure(build.UnknownScanError, lambda: build.find_scans(scans))
    expect(str(error).startswith("major.00.png in ") and "second scan of major.00" in str(error), f"message {error}")


def test_hidden_files_among_the_scans_are_ignored(tmp_path: Path) -> None:
    """Finder's ``.DS_Store`` is not a scan and not an error."""
    scans = make_scans(tmp_path / "scans")
    (scans / ".DS_Store").write_bytes(b"")
    found = build.find_scans(scans)
    expect(list(found) == list(ALL), f"{len(found)} scans found")


def test_build_writes_a_card_and_thumbnail_for_every_position_and_the_pack_validates(tmp_path: Path) -> None:
    """``scripts/deck build SCANS PACK``: 78 cards and 78 thumbnails, the report, exit 0."""
    scans = make_scans(tmp_path / "scans")
    pack = copy_pack(VALID_PACK, tmp_path)
    code, lines, err = run("build", str(scans), str(pack))
    expect(code == OK, f"exit {code}: {lines} {err}")
    expect([line.split()[0] for line in lines] == ["cards", "thumbs", "deck"], f"report {lines}")
    expect(lines[2].endswith("budget  OK"), f"deck line {lines[2]}")
    expect(validate.validate_pack(pack, BASE_TEXT) == [], "the built pack validates")
    for position in ALL:
        card = pillow_heif.open_heif(pack / "cards" / f"{position}.heic")
        thumb = pillow_heif.open_heif(pack / "thumbs" / f"{position}.heic")
        expect(card.size == CARD and thumb.size == THUMB, f"{position}: card {card.size}, thumbnail {thumb.size}")
    expect(not any(path.name.startswith(".") for path in tmp_path.iterdir()), "a staging directory was left behind")


def test_build_json_reports_the_same_numbers(tmp_path: Path) -> None:
    """``--json`` prints the report as one JSON document, with the pack's name."""
    scans = make_scans(tmp_path / "scans")
    pack = copy_pack(VALID_PACK, tmp_path)
    code, lines, err = run("build", "--json", str(scans), str(pack))
    data = json.loads("\n".join(lines))
    expect(code == OK, f"exit {code}: {err}")
    expect(data == {"pack": pack.name, **budget.as_json(budget.measure(pack))}, f"report {data}")


def test_a_build_over_budget_leaves_the_pack_unchanged(tmp_path: Path) -> None:
    """The new images are staged and swapped in only when every budget holds."""
    scans = make_scans(tmp_path / "scans")
    pack = copy_pack(VALID_PACK, tmp_path)
    before = {path: path.read_bytes() for path in sorted(pack.rglob("*")) if path.is_file()}
    tiny = budget.Budget(card_average=1, thumb_average=1, deck_total=1)
    error = failure(build.OverBudgetError, lambda: build.build_pack(scans, pack, tiny))
    expect(len(error.problems) == len(["cards", "thumbs", "deck"]), f"problems {error.problems}")
    after = {path: path.read_bytes() for path in sorted(pack.rglob("*")) if path.is_file()}
    expect(after == before, "the pack changed")
    expect(sorted(path.name for path in tmp_path.iterdir()) == ["fixture-deck", "scans"], "staging left behind")


def test_build_exits_1_with_one_line_when_a_scan_is_missing(tmp_path: Path) -> None:
    """The failure is one stderr line naming the position, and the pack is untouched."""
    scans = make_scans(tmp_path / "scans", size=CARD)
    (scans / "pentacles.14.png").unlink()
    pack = copy_pack(VALID_PACK, tmp_path)
    code, lines, err = run("build", str(scans), str(pack))
    expect(code == FAILED and lines == [], f"exit {code}: {lines}")
    expect(err.count("\n") == 1 and "pentacles.14" in err, f"stderr {err!r}")


def test_build_exits_1_when_the_manifest_does_not_decode(tmp_path: Path) -> None:
    """The aspect ratio comes from deck.json, so a broken one stops the build."""
    scans = make_scans(tmp_path / "scans", size=CARD)
    pack = copy_pack(VALID_PACK, tmp_path)
    manifest = json.loads((pack / "deck.json").read_text(encoding="utf-8"))
    manifest["aspectRatio"] = [0, 19]
    (pack / "deck.json").write_text(json.dumps(manifest), encoding="utf-8")
    code, _, err = run("build", str(scans), str(pack))
    expect(code == FAILED and "invalid-aspect-ratio" in err, f"exit {code}: {err!r}")


def test_build_usage_errors_exit_2(tmp_path: Path) -> None:
    """A missing argument, a SCANS that is not a directory, or a PACK without deck.json."""
    scans = make_scans(tmp_path / "scans", size=CARD)
    for argv in (
        ["build"],
        ["build", str(tmp_path / "nowhere"), str(VALID_PACK)],
        ["build", str(scans), str(tmp_path)],
    ):
        code, _, err = run(*argv)
        expect(code == USAGE_ERROR, f"{argv}: exit {code}, {err!r}")


def test_the_tool_pins_pillow_and_pillow_heif_where_mypy_and_the_hooks_see_them() -> None:
    """Dependabot bumps requirements-dev.txt but not a hook's additional_dependencies."""
    requirements = (ROOT / "requirements-dev.txt").read_text(encoding="utf-8")
    config = (ROOT / ".pre-commit-config.yaml").read_text(encoding="utf-8")
    for package in ("pillow", "pillow-heif"):
        pin = re.findall(rf"^{package}==([\d.]+)$", requirements, re.MULTILINE)
        hooked = re.findall(rf'"{package}==([\d.]+)"', config)
        expect(len(pin) == 1, f"requirements-dev.txt pins {package} {pin}")
        expect(hooked == pin * HOOKS_WITH_PILLOW, f"the hooks pin {package} {hooked}, requirements-dev.txt {pin}")


def test_a_failed_swap_puts_the_old_images_back(tmp_path: Path) -> None:
    """If moving the new thumbnails in fails, the old cards and thumbnails are restored and the error is typed."""
    pack, staging = tmp_path / "pack", tmp_path / "staging"
    for root, label in ((pack, b"old"), (staging, b"new")):
        for folder in ("cards", "thumbs"):
            (root / folder).mkdir(parents=True)
            (root / folder / "major.00.heic").write_bytes(label)

    def rename(source: Path, target: Path) -> object:
        if source == staging / "thumbs":
            message = "injected failure"
            raise OSError(message)
        return source.rename(target)

    error = failure(build.BuildError, functools.partial(build.swap_in, staging, pack, rename=rename))
    expect("injected failure" in str(error), f"message {error}")
    for folder in ("cards", "thumbs"):
        content = (pack / folder / "major.00.heic").read_bytes()
        expect(content == b"old", f"{folder} holds {content!r} after a failed swap")


def test_validate_and_budget_never_import_the_image_libraries() -> None:
    """The deck-validate and deck-budget hooks install neither Pillow nor pillow-heif."""
    program = (
        "import sys\n"
        f"sys.path.insert(0, {str(ROOT / 'scripts')!r})\n"
        "from deck_tool import cli\n"
        "codes = [cli.main(['validate', '--all']), cli.main(['budget', '--all'])]\n"
        "loaded = sorted({name.split('.')[0] for name in sys.modules} & {'PIL', 'pillow_heif'})\n"
        "print('RESULT', codes, loaded, file=sys.stderr)\n"
    )
    result = subprocess.run([sys.executable, "-c", program], capture_output=True, text=True, check=False, cwd=ROOT)
    verdict = [line for line in result.stderr.splitlines() if line.startswith("RESULT")]
    expect(verdict == ["RESULT [0, 0] []"], f"got {verdict}: {result.stderr[-500:]}")
