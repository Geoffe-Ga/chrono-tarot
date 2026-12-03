"""The stable identifier of every way a deck pack can fail.

The identifiers are TarotCore's: ``DeckDecodingError.rule`` and
``DeckViolation.rule`` return the same strings, and
``Fixtures/expectations.json`` holds both languages to them. Python adds two
of its own, ``duplicate-key`` and ``schema``.
"""

from __future__ import annotations

from dataclasses import dataclass
from enum import StrEnum


class Rule(StrEnum):
    """A rule a pack breaks, named as TarotCore names it."""

    # Decoding: the manifest or base text breaks the contract (DeckDecodingError).
    MALFORMED = "malformed"
    MISSING_FIELD = "missing-field"
    UNKNOWN_KEY = "unknown-key"
    UNSUPPORTED_SCHEMA_VERSION = "unsupported-schema-version"
    UNKNOWN_STRUCTURE = "unknown-structure"
    UNKNOWN_ACCESS_KIND = "unknown-access-kind"
    PREMIUM_WITHOUT_PRODUCT_ID = "premium-without-product-id"
    FREE_WITH_PRODUCT_ID = "free-with-product-id"
    UNKNOWN_POSITION = "unknown-position"
    DUPLICATE_PREVIEW_CARD = "duplicate-preview-card"
    UNKNOWN_GROUP = "unknown-group"
    MISSING_GROUP = "missing-group"
    INVALID_COLOR = "invalid-color"
    EMPTY_GRADIENT = "empty-gradient"
    INVALID_ASPECT_RATIO = "invalid-aspect-ratio"
    NEGATIVE_ORDER = "negative-order"
    # The deck tool's own: Swift's JSONDecoder keeps the first of two equal
    # keys and Python the last, so a repeated key is rejected outright.
    DUPLICATE_KEY = "duplicate-key"
    # The deck tool's own: the manifest decodes but breaks the schema.
    SCHEMA = "schema"
    # Validation: the rules of docs/SPEC.md 8.5 (DeckViolation).
    MISSING_BASE_TEXT = "missing-base-text"
    MISSING_FILE = "missing-file"
    ORPHAN_FILE = "orphan-file"
    BLANK_TITLE = "blank-title"
    BLANK_MEANING = "blank-meaning"
    KEYWORD_COUNT = "keyword-count"
    KEYWORD_LENGTH = "keyword-length"
    DUPLICATE_KEYWORD = "duplicate-keyword"
    NO_PREVIEW_CARDS = "no-preview-cards"
    BLANK_PRODUCT_ID = "blank-product-id"
    BLANK_PROVENANCE = "blank-provenance"
    LOW_ACCENT_CONTRAST = "low-accent-contrast"


DESCRIPTIONS: dict[Rule, str] = {
    Rule.MALFORMED: "not JSON, or a value of the wrong type",
    Rule.MISSING_FIELD: "a required field is absent",
    Rule.UNKNOWN_KEY: "a key the contract does not define",
    Rule.UNSUPPORTED_SCHEMA_VERSION: "a schema version this app does not read",
    Rule.UNKNOWN_STRUCTURE: "the structure is not tarot78",
    Rule.UNKNOWN_ACCESS_KIND: "access.kind is neither free nor premium",
    Rule.PREMIUM_WITHOUT_PRODUCT_ID: "a premium deck names no productID",
    Rule.FREE_WITH_PRODUCT_ID: "a free deck names a productID",
    Rule.UNKNOWN_POSITION: "not one of the 78 position identifiers",
    Rule.DUPLICATE_PREVIEW_CARD: "previewCards names this position more than once",
    Rule.UNKNOWN_GROUP: "groups names a group that does not exist",
    Rule.MISSING_GROUP: "groups leaves out a group",
    Rule.INVALID_COLOR: "a theme colour is not # and six hexadecimal digits",
    Rule.EMPTY_GRADIENT: "the theme's gradient has no colours",
    Rule.INVALID_ASPECT_RATIO: "aspectRatio is not two positive integers",
    Rule.NEGATIVE_ORDER: "a card's order is negative",
    Rule.DUPLICATE_KEY: "a key appears twice in one object",
    Rule.SCHEMA: "breaks schemas/deck.schema.json",
    Rule.MISSING_BASE_TEXT: "the base text has no entry for this position",
    Rule.MISSING_FILE: "the pack lacks this card image or thumbnail",
    Rule.ORPHAN_FILE: "no position names this file",
    Rule.BLANK_TITLE: "the title is blank; mark an untitled card with null",
    Rule.BLANK_MEANING: "the meaning is blank",
    Rule.KEYWORD_COUNT: "needs three to six keywords",
    Rule.KEYWORD_LENGTH: "a keyword has no words, or more than three",
    Rule.DUPLICATE_KEYWORD: "a keyword repeats one of the card's, ignoring case and spacing",
    Rule.NO_PREVIEW_CARDS: "the deck previews no cards",
    Rule.BLANK_PRODUCT_ID: "the premium deck's productID is blank",
    Rule.BLANK_PROVENANCE: "this provenance field is blank",
    Rule.LOW_ACCENT_CONTRAST: "the accent falls below 3:1 against this gradient stop",
}


@dataclass(frozen=True)
class Violation:
    """One rule one pack breaks, and where."""

    rule: Rule
    location: str
    message: str


def violation(rule: Rule, location: str, detail: str = "") -> Violation:
    """A violation whose message is the rule's description, then ``detail``."""
    description = DESCRIPTIONS[rule]
    return Violation(rule, location, f"{description}: {detail}" if detail else description)


class DecodeError(Exception):
    """A manifest or base text breaks the contract, so decoding stops.

    Like TarotCore's ``DeckDecodingError``, it is the first failure only:
    nothing after it can be read with confidence.
    """

    def __init__(self, rule: Rule, detail: str = "") -> None:
        """Name the rule and what broke it, such as the unknown key."""
        super().__init__(f"{rule.value}: {detail}")
        self.rule = rule
        self.detail = detail

    def at(self, location: str) -> Violation:
        """This failure as a violation of the file at ``location``."""
        return violation(self.rule, location, self.detail)
