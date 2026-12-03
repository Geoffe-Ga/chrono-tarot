"""The rules of docs/SPEC.md 8.5, checked after decoding, as TarotCore checks them.

Every violation is reported, in TarotCore's order: base text, files, card
text by position, then the manifest and its theme.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import TYPE_CHECKING

from deck_tool import contrast
from deck_tool.manifest import BaseEntry, CardOverride, Inherit, Manifest
from deck_tool.positions import ALL
from deck_tool.rules import Rule, Violation, violation

if TYPE_CHECKING:
    from collections.abc import Iterable

MANIFEST = "deck.json"
EXPECTED_FILES = frozenset(f"{folder}/{card}.heic" for card in ALL for folder in ("cards", "thumbs"))
KEYWORDS_PER_ORIENTATION = range(3, 7)
WORDS_PER_KEYWORD = range(1, 4)


@dataclass(frozen=True)
class Meaning:
    """A card's meaning and keywords in one orientation, after layering."""

    orientation: str
    text: str
    keywords: tuple[str, ...]


@dataclass(frozen=True)
class ResolvedCard:
    """One card with the base text layered under the deck's override (docs/SPEC.md 8.2)."""

    position: str
    title: str | None
    meanings: tuple[Meaning, Meaning]


def violations(manifest: Manifest, base: dict[str, BaseEntry], files: frozenset[str]) -> list[Violation]:
    """Every rule of docs/SPEC.md 8.5 the pack breaks."""
    found = [violation(Rule.MISSING_BASE_TEXT, card) for card in ALL if card not in base]
    found += file_violations(files)
    for card in ALL:
        if card in base:
            found += card_violations(resolve(card, base[card], manifest.cards.get(card)))
    return found + manifest_violations(manifest)


def file_violations(files: frozenset[str]) -> list[Violation]:
    """One image and one thumbnail per position, and nothing else but ``deck.json``."""
    missing = [violation(Rule.MISSING_FILE, path) for path in sorted(EXPECTED_FILES - files)]
    orphans = [violation(Rule.ORPHAN_FILE, path) for path in sorted(files - EXPECTED_FILES - {MANIFEST})]
    return missing + orphans


def resolve(card: str, base: BaseEntry, override: CardOverride | None) -> ResolvedCard:
    """Layer the deck's override, if it has one, over the base entry."""
    if override is None:
        override = CardOverride(Inherit.INHERIT, Inherit.INHERIT, Inherit.INHERIT, Inherit.INHERIT, Inherit.INHERIT)
    return ResolvedCard(
        position=card,
        title=_pick(override.title, base.title),
        meanings=(
            Meaning(
                "upright",
                _pick(override.upright, base.upright),
                _pick(override.upright_keywords, base.upright_keywords),
            ),
            Meaning(
                "reversed",
                _pick(override.reversed, base.reversed),
                _pick(override.reversed_keywords, base.reversed_keywords),
            ),
        ),
    )


def card_violations(card: ResolvedCard) -> list[Violation]:
    """Non-empty title and meanings, three to six keywords, each short and unique."""
    found: list[Violation] = []
    if card.title is not None and is_blank(card.title):
        found.append(violation(Rule.BLANK_TITLE, card.position))
    for meaning in card.meanings:
        found += _meaning_violations(card.position, meaning)
    return found + _duplicates(card)


def manifest_violations(manifest: Manifest) -> list[Violation]:
    """Preview cards, the product identifier, provenance, and the accent's contrast."""
    found: list[Violation] = []
    if not manifest.preview_cards:
        found.append(violation(Rule.NO_PREVIEW_CARDS, "previewCards"))
    if manifest.product_id is not None and is_blank(manifest.product_id):
        found.append(violation(Rule.BLANK_PRODUCT_ID, "access.productID"))
    found += [
        violation(Rule.BLANK_PROVENANCE, f"provenance.{field}") for field, text in manifest.provenance if is_blank(text)
    ]
    for index, stop in enumerate(manifest.gradient):
        ratio = contrast.ratio(manifest.accent, stop)
        if contrast.too_low(ratio):
            found.append(violation(Rule.LOW_ACCENT_CONTRAST, f"theme.gradient[{index}]", f"{ratio:.2f}:1"))
    return found


def is_blank(text: str) -> bool:
    """Whether the text is empty or only white space."""
    return all(character.isspace() for character in text)


def words(keyword: str) -> list[str]:
    """A keyword's words, split on runs of white space."""
    return keyword.split()


def _pick[T](override: T | Inherit, base: T) -> T:
    return base if isinstance(override, Inherit) else override


def _meaning_violations(card: str, meaning: Meaning) -> list[Violation]:
    location = f"{card} {meaning.orientation}"
    found: list[Violation] = []
    if is_blank(meaning.text):
        found.append(violation(Rule.BLANK_MEANING, location))
    if len(meaning.keywords) not in KEYWORDS_PER_ORIENTATION:
        found.append(violation(Rule.KEYWORD_COUNT, location, f"found {len(meaning.keywords)}"))
    found += [
        violation(Rule.KEYWORD_LENGTH, location, repr(keyword))
        for keyword in meaning.keywords
        if len(words(keyword)) not in WORDS_PER_KEYWORD
    ]
    return found


def _duplicates(card: ResolvedCard) -> list[Violation]:
    """Every keyword of the card, upright then reversed, that repeats an earlier one."""
    seen: set[str] = set()
    found: list[Violation] = []
    for keyword in _keywords(card.meanings):
        normalized = " ".join(words(keyword)).lower()
        if normalized in seen:
            found.append(violation(Rule.DUPLICATE_KEYWORD, card.position, repr(keyword)))
        seen.add(normalized)
    return found


def _keywords(meanings: Iterable[Meaning]) -> list[str]:
    return [keyword for meaning in meanings for keyword in meaning.keywords]
