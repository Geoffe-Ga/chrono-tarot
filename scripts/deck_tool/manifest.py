"""Decoding ``deck.json`` and ``base-text.json`` (docs/SPEC.md 8.2 and 8.3).

The checks run in the order TarotCore's decoder runs them, so the first
failure, the one reported, is the one Swift reports. Only the fields the rules
of docs/SPEC.md 8.5 read are kept: the schema is the contract for the rest.
"""

from __future__ import annotations

from dataclasses import dataclass
from enum import Enum
from typing import TYPE_CHECKING

from deck_tool.document import StrictObject, as_int, as_ints, as_str, as_strs
from deck_tool.positions import GROUPS, position
from deck_tool.rules import DecodeError, Rule

if TYPE_CHECKING:
    from collections.abc import Callable

    from deck_tool.contrast import Color

SCHEMA_VERSION = 1
STRUCTURE = "tarot78"
_HEX_DIGITS = "0123456789abcdefABCDEF"
_COLOR_LENGTH = 7
_ASPECT_LENGTH = 2
_MANIFEST_KEYS = frozenset(
    {
        "schemaVersion",
        "id",
        "name",
        "structure",
        "access",
        "aspectRatio",
        "theme",
        "groups",
        "previewCards",
        "provenance",
        "cards",
    }
)
_OVERRIDE_KEYS = frozenset(
    {
        "title",
        "numeral",
        "order",
        "upright",
        "reversed",
        "uprightKeywords",
        "reversedKeywords",
        "summary",
    }
)
_ENTRY_KEYS = frozenset({"title", "upright", "reversed", "uprightKeywords", "reversedKeywords", "summary"})
PROVENANCE_FIELDS = ("work", "source", "rights")


class Inherit(Enum):
    """An override field the deck leaves to the base text."""

    INHERIT = "inherit"


@dataclass(frozen=True)
class CardOverride:
    """The fields a deck replaces for one card. ``None`` as a title prints none."""

    title: str | Inherit | None
    upright: str | Inherit
    reversed: str | Inherit
    upright_keywords: tuple[str, ...] | Inherit
    reversed_keywords: tuple[str, ...] | Inherit


@dataclass(frozen=True)
class BaseEntry:
    """The base text of one position."""

    title: str
    upright: str
    reversed: str
    upright_keywords: tuple[str, ...]
    reversed_keywords: tuple[str, ...]


@dataclass(frozen=True)
class Manifest:
    """What the rules of docs/SPEC.md 8.5 read from a decoded ``deck.json``."""

    product_id: str | None
    aspect_ratio: tuple[int, int]
    accent: Color
    gradient: tuple[Color, ...]
    preview_cards: tuple[str, ...]
    provenance: tuple[tuple[str, str], ...]
    cards: dict[str, CardOverride]


def decode_manifest(document: object) -> Manifest:
    """Decode a parsed ``deck.json``, or raise the first ``DecodeError`` Swift would."""
    top = StrictObject(document)
    _check_version(top)
    top.reject_unknown_keys(_MANIFEST_KEYS)
    structure = top.value("structure", as_str)
    if structure != STRUCTURE:
        raise DecodeError(Rule.UNKNOWN_STRUCTURE, structure)
    preview_cards = top.value("previewCards", as_strs)
    top.value("id", as_str)
    top.value("name", as_str)
    product_id = _decode_access(top.object("access"))
    aspect_ratio = _decode_aspect_ratio(top.value("aspectRatio", as_ints))
    accent, gradient = _decode_theme(top.object("theme"))
    _decode_groups(top.object("groups"))
    previews = _decode_preview_cards(preview_cards)
    provenance = _decode_provenance(top.object("provenance"))
    cards = _decode_overrides(top.object("cards")) if top.contains("cards") else {}
    return Manifest(product_id, aspect_ratio, accent, gradient, previews, provenance, cards)


def decode_base_text(document: object) -> dict[str, BaseEntry]:
    """Decode a parsed ``base-text.json`` into its entries by position."""
    top = StrictObject(document)
    _check_version(top)
    top.reject_unknown_keys(frozenset({"schemaVersion", "cards"}))
    cards = top.object("cards")
    entries: dict[str, BaseEntry] = {}
    for key in cards.keys:
        card = position(key)  # The key first, as Swift checks it: Python evaluates `d[k] = v`'s v first.
        entries[card] = _decode_entry(cards.object(key))
    return entries


def _check_version(top: StrictObject) -> None:
    version = top.value("schemaVersion", as_int)
    if version != SCHEMA_VERSION:
        raise DecodeError(Rule.UNSUPPORTED_SCHEMA_VERSION, str(version))


def _decode_access(access: StrictObject) -> str | None:
    """The premium deck's product identifier, or ``None`` for a free deck."""
    access.reject_unknown_keys(frozenset({"kind", "productID"}))
    kind = access.value("kind", as_str)
    product_id = access.value_if_present("productID", as_str)
    if kind == "free":
        if product_id is not None:
            raise DecodeError(Rule.FREE_WITH_PRODUCT_ID, product_id)
        return None
    if kind == "premium":
        if product_id is None:
            raise DecodeError(Rule.PREMIUM_WITHOUT_PRODUCT_ID)
        return product_id
    raise DecodeError(Rule.UNKNOWN_ACCESS_KIND, kind)


def _decode_aspect_ratio(values: tuple[int, ...]) -> tuple[int, int]:
    """Width and height of the card art, both positive."""
    if len(values) != _ASPECT_LENGTH or any(value <= 0 for value in values):
        raise DecodeError(Rule.INVALID_ASPECT_RATIO, str(list(values)))
    width, height = values
    return width, height


def _decode_theme(theme: StrictObject) -> tuple[Color, tuple[Color, ...]]:
    theme.reject_unknown_keys(frozenset({"accent", "gradient"}))
    accent = theme.value("accent", as_str)
    gradient = theme.value("gradient", as_strs)
    if not gradient:
        raise DecodeError(Rule.EMPTY_GRADIENT)
    return _color(accent), tuple(_color(stop) for stop in gradient)


def _color(text: str) -> Color:
    """``#RRGGBB``, with hexadecimal digits in either case."""
    digits = text[1:]
    if not text.startswith("#") or len(text) != _COLOR_LENGTH or any(digit not in _HEX_DIGITS for digit in digits):
        raise DecodeError(Rule.INVALID_COLOR, text)
    return int(digits[0:2], 16), int(digits[2:4], 16), int(digits[4:6], 16)


def _decode_groups(groups: StrictObject) -> None:
    unknown = next((key for key in groups.keys if key not in GROUPS), None)
    if unknown is not None:
        raise DecodeError(Rule.UNKNOWN_GROUP, unknown)
    missing = next((group for group in GROUPS if not groups.contains(group)), None)
    if missing is not None:
        raise DecodeError(Rule.MISSING_GROUP, missing)
    for group in GROUPS:
        groups.value(group, as_str)


def _decode_preview_cards(cards: tuple[str, ...]) -> tuple[str, ...]:
    """The preview cards, each a position and none repeated (``uniqueItems`` in the schema)."""
    previews = tuple(position(card) for card in cards)
    seen: set[str] = set()
    for card in previews:
        if card in seen:
            raise DecodeError(Rule.DUPLICATE_PREVIEW_CARD, card)
        seen.add(card)
    return previews


def _decode_provenance(provenance: StrictObject) -> tuple[tuple[str, str], ...]:
    provenance.reject_unknown_keys(frozenset(PROVENANCE_FIELDS))
    return tuple((field, provenance.value(field, as_str)) for field in PROVENANCE_FIELDS)


def _decode_overrides(cards: StrictObject) -> dict[str, CardOverride]:
    overrides: dict[str, CardOverride] = {}
    for key in cards.keys:
        card = position(key)  # The key first, as Swift checks it: Python evaluates `d[k] = v`'s v first.
        overrides[card] = _decode_override(cards.object(key), key)
    return overrides


def _decode_override(card: StrictObject, at: str) -> CardOverride:
    card.reject_unknown_keys(_OVERRIDE_KEYS)
    order = card.value_if_present("order", as_int)
    if order is not None and order < 0:
        raise DecodeError(Rule.NEGATIVE_ORDER, at)
    title = _optional_override(card, "title")
    _optional_override(card, "numeral")
    upright = _field(card, "upright", as_str)
    reversed_ = _field(card, "reversed", as_str)
    upright_keywords = _field(card, "uprightKeywords", as_strs)
    reversed_keywords = _field(card, "reversedKeywords", as_strs)
    _field(card, "summary", as_str)
    return CardOverride(title, upright, reversed_, upright_keywords, reversed_keywords)


def _field[T](card: StrictObject, key: str, kind: Callable[[object], T]) -> T | Inherit:
    """An override of a field every card has: absent inherits, ``null`` is malformed."""
    value = card.value_if_present(key, kind)
    return Inherit.INHERIT if value is None else value


def _optional_override(card: StrictObject, key: str) -> str | Inherit | None:
    """An override where ``null`` means "none": absent inherits, ``null`` removes."""
    return card.nullable(key) if card.contains(key) else Inherit.INHERIT


def _decode_entry(entry: StrictObject) -> BaseEntry:
    entry.reject_unknown_keys(_ENTRY_KEYS)
    decoded = BaseEntry(
        title=entry.value("title", as_str),
        upright=entry.value("upright", as_str),
        reversed=entry.value("reversed", as_str),
        upright_keywords=entry.value("uprightKeywords", as_strs),
        reversed_keywords=entry.value("reversedKeywords", as_strs),
    )
    entry.value("summary", as_str)
    return decoded
