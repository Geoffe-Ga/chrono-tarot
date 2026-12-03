"""``build``: a pack's card images and thumbnails, made from scans (docs/SPEC.md 8.3 DATA-2, 8.4 TOOL-2).

``SCANS`` holds one scan per position, named ``<position>.<png|jpg|jpeg|tif|tiff>``.
Each is turned upright by its EXIF orientation, converted to sRGB by its ICC
profile (16-bit gray scaled to 8 bits first), flattened onto white where it is
transparent, centre-cropped to the manifest's ``aspectRatio``, scaled down
(never up) with a Lanczos filter, and encoded as 8-bit 4:2:0 HEIC with no alpha
and no metadata. 32-bit integer and floating-point scans are refused. The
encoder is pillow-heif, pinned (docs/adr/0015). It runs single-threaded, so the
same scans and the same pins give the same bytes.

The images are made in a staging copy of the pack beside it and swapped in only
when every DATA-2 budget holds, so a failed build leaves the pack as it was.
Nothing is downloaded: scans are local files.
"""

from __future__ import annotations

import io
import math
import shutil
import tempfile
from pathlib import Path
from typing import TYPE_CHECKING

import pillow_heif
from PIL import Image, ImageCms, ImageOps

from deck_tool import budget, manifest, validate
from deck_tool.positions import ALL, is_position
from deck_tool.rules import DecodeError

if TYPE_CHECKING:
    from collections.abc import Callable, Iterable

# The largest display among the watches that run watchOS 26 and 27, in pixels:
# Apple Watch Ultra 3 and Ultra 4 (49mm), 422 x 514. Read from the Xcode 26.3
# and Xcode 27.2 simulator device types (docs/SPEC.md DATA-2 and Appendix B).
LARGEST_DISPLAY = (422, 514)
# A thumbnail fills a 44 pt square, the height of a list row, at @2x.
THUMBNAIL_BOX = (88, 88)
# Fixed, so the output depends on nothing but the scan. Epic 2 (#25) confirms
# it against the budgets with the real art.
QUALITY = 60
SCAN_SUFFIXES = frozenset({".png", ".jpg", ".jpeg", ".tif", ".tiff"})
# x265 without its thread pool, frame threads or wavefront parallelism: the
# encode is then one deterministic pass.
_X265_SINGLE_THREADED = {"x265:pools": "none", "x265:frame-threads": "1", "x265:wpp": "0"}
# The background a transparent pixel is flattened onto: white, as card stock.
PAPER = (255, 255, 255)
_SRGB = ImageCms.ImageCmsProfile(ImageCms.createProfile("sRGB"))
# The Pillow mode an ICC profile's colour space describes.
_PROFILE_MODES = {"RGB": "RGB", "GRAY": "L", "CMYK": "CMYK"}


class BuildError(Exception):
    """A build cannot finish; the message is one line, naming the position or file."""


class ManifestError(BuildError):
    """``deck.json`` cannot be read or does not decode, so the aspect ratio is unknown."""


class MissingScanError(BuildError):
    """A position has no scan."""


class UnknownScanError(BuildError):
    """A file among the scans is not the one scan of a position."""


class UnreadableScanError(BuildError):
    """A scan cannot be decoded, or its colour profile cannot be applied."""


class ScanTooSmallError(BuildError):
    """A scan, cropped to the aspect ratio, is smaller than the image it must make."""


class SwapError(BuildError):
    """Moving the built images into the pack failed; the old images were put back."""


class OverBudgetError(BuildError):
    """The built images break a DATA-2 budget; the pack was not changed."""

    def __init__(self, report: budget.BudgetReport, problems: list[str]) -> None:
        """Keep the report and every budget broken."""
        super().__init__("; ".join(problems))
        self.report = report
        self.problems = problems


def _size_for(aspect_ratio: tuple[int, int], box: tuple[int, int]) -> tuple[int, int]:
    """The smallest exact multiple of ``aspect_ratio`` that fills ``box`` along its binding side."""
    divisor = math.gcd(*aspect_ratio)
    (width, height), (box_width, box_height) = (aspect_ratio[0] // divisor, aspect_ratio[1] // divisor), box
    # Height binds when the image is relatively narrower than the box. -(-a // b) rounds a / b up.
    height_binds = box_width * height >= box_height * width
    scale = -(-box_height // height) if height_binds else -(-box_width // width)
    return width * scale, height * scale


def card_size(aspect_ratio: tuple[int, int]) -> tuple[int, int]:
    """The card image size for a deck of ``aspect_ratio``, sized for the largest display."""
    return _size_for(aspect_ratio, LARGEST_DISPLAY)


def thumb_size(aspect_ratio: tuple[int, int]) -> tuple[int, int]:
    """The thumbnail size for a deck of ``aspect_ratio``."""
    return _size_for(aspect_ratio, THUMBNAIL_BOX)


def read_aspect_ratio(pack: Path) -> tuple[int, int]:
    """The ``aspectRatio`` of ``pack``'s manifest, decoded as TarotCore decodes it."""
    path = pack / "deck.json"
    try:
        return manifest.decode_manifest(validate.read_document(path)).aspect_ratio
    except DecodeError as error:
        message = f"{path}: {error}"
        raise ManifestError(message) from error
    except OSError as error:
        message = f"{path}: {error.strerror or error}"
        raise ManifestError(message) from error


def find_scans(scans: Path) -> dict[str, Path]:
    """The scan of every position, in tarot order. Hidden files, such as ``.DS_Store``, are ignored."""
    found: dict[str, Path] = {}
    for path in sorted(scans.iterdir()):
        if path.name.startswith("."):
            continue
        position = path.name.removesuffix(path.suffix)
        if not (path.is_file() and path.suffix.lower() in SCAN_SUFFIXES and is_position(position)):
            message = f"{path.name} in {scans} is not a scan: name each <position>{'|'.join(sorted(SCAN_SUFFIXES))}"
            raise UnknownScanError(message)
        if position in found:
            message = f"{path.name} in {scans} is a second scan of {position}, after {found[position].name}"
            raise UnknownScanError(message)
        found[position] = path
    missing = [position for position in ALL if position not in found]
    if missing:
        message = f"{', '.join(missing)}: no scan in {scans}"
        raise MissingScanError(message)
    return {position: found[position] for position in ALL}


def _eight_bit(image: Image.Image) -> Image.Image:
    """``image`` with 16-bit gray scaled to 8 bits (65 535 to 255), not clipped at 255.

    32-bit integer and floating-point images have no defined range, so they are refused.
    """
    if image.mode.startswith("I;16"):
        return image.convert("I").point(lambda value: value / 257 + 0.5).convert("L")
    if image.mode in {"I", "F"}:
        message = f"its {image.mode} pixels (32-bit) have no defined range: export it as 8- or 16-bit"
        raise ValueError(message)
    return image


def _to_srgb(image: Image.Image, icc: object) -> Image.Image:
    """``image`` as 8-bit RGB in sRGB, with the ICC profile ``icc`` applied and any alpha dropped."""
    if not isinstance(icc, bytes) or not icc:
        return image.convert("RGB")
    source = ImageCms.ImageCmsProfile(io.BytesIO(icc))
    space = source.profile.xcolor_space.strip()
    mode = _PROFILE_MODES.get(space)
    if mode is None:
        message = f"its ICC profile describes {space}, not RGB, gray or CMYK"
        raise ImageCms.PyCMSError(message)
    return ImageCms.ImageCmsTransform(source, _SRGB, mode, "RGB").apply(image.convert(mode))


def _one_line(error: BaseException) -> str:
    return " ".join(str(error).split()) or type(error).__name__


def _flatten(colour: Image.Image, upright: Image.Image) -> Image.Image:
    """``colour`` over white paper, through ``upright``'s alpha, if it has any.

    A transparent pixel's stored RGB is arbitrary, so it is replaced by white, the colour of card stock.
    """
    if not upright.has_transparency_data:
        return colour
    alpha = upright.convert("RGBA").getchannel("A")
    return Image.composite(colour, Image.new("RGB", colour.size, PAPER), alpha)


def _open(scan: Path, position: str) -> Image.Image:
    """The scan, decoded, upright, in 8-bit sRGB, and flattened onto white."""
    try:
        with Image.open(scan) as opened:
            opened.load()
            icc = opened.info.get("icc_profile")
            upright = _eight_bit(ImageOps.exif_transpose(opened))
            return _flatten(_to_srgb(upright, icc), upright)
    except (OSError, ValueError, Image.DecompressionBombError, ImageCms.PyCMSError) as error:
        message = f"{position}: {scan.name} cannot be read as an image: {_one_line(error)}"
        raise UnreadableScanError(message) from error


def prepare(scan: Path, position: str, size: tuple[int, int]) -> Image.Image:
    """The scan of ``position`` centre-cropped to ``size``'s ratio and scaled down to ``size``.

    Raises ``UnreadableScanError``, or ``ScanTooSmallError`` rather than enlarge.
    """
    image = _open(scan, position)
    (width, height), (target_width, target_height) = image.size, size
    if width * target_height > height * target_width:  # Wider than the target: trim the sides.
        crop_width, crop_height = height * target_width // target_height, height
    else:  # Taller: trim the top and bottom.
        crop_width, crop_height = width, width * target_height // target_width
    if crop_width < target_width or crop_height < target_height:
        message = (
            f"{position}: {scan.name} is {width}x{height}, {crop_width}x{crop_height} once cropped, smaller than "
            f"{target_width}x{target_height}: scans are never enlarged"
        )
        raise ScanTooSmallError(message)
    left, top = (width - crop_width) // 2, (height - crop_height) // 2
    box = (left, top, left + crop_width, top + crop_height)
    resized = image.resize(size, Image.Resampling.LANCZOS, box=box)
    # A new image from the pixels alone carries no EXIF, XMP, ICC or text.
    return Image.frombytes("RGB", size, resized.tobytes())


def encode(image: Image.Image, destination: Path) -> None:
    """Write ``image`` as HEIC: 8-bit 4:2:0, tagged sRGB, with nothing else attached."""
    clean = Image.frombytes("RGB", image.size, image.convert("RGB").tobytes())
    pillow_heif.from_pillow(clean).save(
        destination,
        quality=QUALITY,
        chroma=420,
        save_nclx_profile=True,
        enc_params=_X265_SINGLE_THREADED,
    )


def _ignore_images(pack: Path) -> Callable[[str, list[str]], Iterable[str]]:
    def ignore(directory: str, _names: list[str]) -> Iterable[str]:
        return (budget.CARDS_DIR, budget.THUMBS_DIR) if Path(directory) == pack else ()

    return ignore


def _make_images(scans: dict[str, Path], staging: Path, aspect_ratio: tuple[int, int]) -> None:
    for folder, size in ((budget.CARDS_DIR, card_size(aspect_ratio)), (budget.THUMBS_DIR, thumb_size(aspect_ratio))):
        (staging / folder).mkdir()
        for position, scan in scans.items():
            encode(prepare(scan, position, size), staging / folder / f"{position}{budget.IMAGE_SUFFIX}")


def _rename(source: Path, target: Path) -> object:
    return source.rename(target)


def swap_in(staging: Path, pack: Path, rename: Callable[[Path, Path], object] = _rename) -> None:
    """Move the staged ``cards/`` and ``thumbs/`` into ``pack``, keeping the old ones in ``staging``.

    If any move fails, the moves already made are undone, so the pack keeps its
    old images, and a ``SwapError`` is raised. ``rename`` is the seam the tests
    use to make a move fail.
    """
    replaced: list[tuple[Path, Path]] = []
    placed: list[Path] = []
    try:
        for folder in (budget.CARDS_DIR, budget.THUMBS_DIR):
            target = pack / folder
            if target.exists():
                rename(target, staging / f"replaced-{folder}")
                replaced.append((staging / f"replaced-{folder}", target))
            rename(staging / folder, target)
            placed.append(target)
    except OSError as error:
        for target in placed:
            rename(target, staging / target.name)
        for backup, target in replaced:
            rename(backup, target)
        message = f"{pack}: the new images could not be moved in, and the old ones were put back: {_one_line(error)}"
        raise SwapError(message) from error


def build_pack(scans: Path, pack: Path, limits: budget.Budget = budget.DATA_2) -> budget.BudgetReport:
    """Make ``pack``'s ``cards/`` and ``thumbs/`` from ``scans``; return what the pack weighs.

    Raises a ``BuildError`` and leaves the pack unchanged if a scan is missing,
    unknown, unreadable or too small, or if the result breaks a budget.
    """
    aspect_ratio = read_aspect_ratio(pack)
    found = find_scans(scans)
    staging = Path(tempfile.mkdtemp(prefix=f".{pack.name}.build-", dir=pack.parent))
    try:
        shutil.copytree(pack, staging, dirs_exist_ok=True, ignore=_ignore_images(pack))
        _make_images(found, staging, aspect_ratio)
        report = budget.measure(staging)
        problems = budget.problems(report, limits)
        if problems:
            raise OverBudgetError(report, problems)
        swap_in(staging, pack)
    finally:
        shutil.rmtree(staging)
    return report
