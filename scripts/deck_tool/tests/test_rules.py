"""The pieces the rules are built from: positions, contrast, rule names, and the pins."""

from __future__ import annotations

import re

from deck_tool import contrast, positions, text
from deck_tool.rules import DESCRIPTIONS, Rule
from deck_tool.tests.support import ROOT, expect

POSITION_COUNT = 78
ACCENT_MINIMUM = 3.0
BLACK_ON_WHITE = 21.0
VIOLET_ON_WHITE = 4.83
GOLD_ON_WHITE = 2.42
# deck-validate and deck-budget each install jsonschema.
DECK_HOOKS = 2


def test_there_are_78_positions_in_tarot_order() -> None:
    """The Major Arcana, then wands, cups, swords and pentacles (docs/SPEC.md 8.1)."""
    expect(len(positions.ALL) == POSITION_COUNT, f"{len(positions.ALL)} positions")
    expect(len(set(positions.ALL)) == POSITION_COUNT, "a position repeats")
    expect(positions.ALL[0] == "major.00" and positions.ALL[-1] == "pentacles.14", f"{positions.ALL[::77]}")
    expect(positions.ALL[22] == "wands.01", positions.ALL[22])


def test_a_position_is_a_group_and_two_digits_in_range() -> None:
    """``major.8``, ``major.22``, ``wands.00`` and ``coins.01`` are not positions."""
    for valid in ["major.00", "major.21", "wands.01", "pentacles.14"]:
        expect(positions.is_position(valid), valid)
    for invalid in ["major.8", "major.22", "wands.00", "cups.15", "coins.01", "major.08.1", "major.\uff108", ""]:
        expect(not positions.is_position(invalid), invalid)


def test_contrast_matches_wcag_2() -> None:
    """Black on white is 21:1, a colour against itself 1:1, and the spec's examples hold."""
    expect(round(contrast.ratio((0, 0, 0), (255, 255, 255)), 2) == BLACK_ON_WHITE, "black on white")
    expect(contrast.ratio((0x7B, 0x5C, 0xD6), (0x7B, 0x5C, 0xD6)) == 1.0, "identity")
    expect(round(contrast.ratio((0x7B, 0x5C, 0xD6), (255, 255, 255)), 2) == VIOLET_ON_WHITE, "#7B5CD6 on white")
    expect(round(contrast.ratio((0xC9, 0xA2, 0x27), (255, 255, 255)), 2) == GOLD_ON_WHITE, "#C9A227 on white")


def test_the_minimum_is_3_to_1_inclusive() -> None:
    """ADR-0014: the accent must reach 3:1, and exactly 3:1 passes."""
    expect(contrast.MINIMUM_ACCENT_RATIO == ACCENT_MINIMUM, f"{contrast.MINIMUM_ACCENT_RATIO}")
    expect(not contrast.too_low(ACCENT_MINIMUM), "3:1 must pass")
    expect(contrast.too_low(2.999), "below 3:1 must fail")


def test_the_accents_nearest_3_to_1_on_black_fall_either_side_of_it() -> None:
    """No 8-bit pair reaches exactly 3:1; TarotCore's DeckValidationTests check the same two pairs."""
    black = (0, 0, 0)
    expect(not contrast.too_low(contrast.ratio((0x96, 0x0F, 0xB1), black)), "#960FB1 on black is just above 3:1")
    expect(contrast.too_low(contrast.ratio((0x33, 0x64, 0x2C), black)), "#33642C on black is just below 3:1")


def test_blank_means_every_scalar_is_white_space() -> None:
    """Empty and White_Space-only text is blank; a combining mark or a control character is not."""
    for blank in ["", " ", "\t\n", "\u3000\u00a0\u2028"]:
        expect(text.is_blank(blank), repr(blank))
    for filled in ["a", " \u0301", "\u001f", "\u001c", "\u200b"]:
        expect(not text.is_blank(filled), repr(filled))


def test_words_split_on_runs_of_white_space_scalars() -> None:
    """U+001F does not split a word; U+3000 does."""
    expect(text.words(" the  open\u3000road ") == ["the", "open", "road"], "white space splits")
    expect(text.words("one\u001ftwo") == ["one\u001ftwo"], "a control character does not split")


def test_keyword_identity_is_nfc_then_per_scalar_lowercase() -> None:
    """Canonically equivalent and case-different keywords are the same; final sigma has no context."""
    expect(text.keyword_identity("\u00e9t\u00e9") == text.keyword_identity("e\u0301te\u0301"), "NFC")
    expect(
        text.keyword_identity("\u039f\u0394\u039f\u03a3") == text.keyword_identity("\u03bf\u03b4\u03bf\u03c3"), "\u03a3"
    )
    expect(text.keyword_identity(" Open   Road ") == "open road", "spacing and case")


def test_every_rule_is_described_and_named_in_kebab_case() -> None:
    """Each identifier reads well in a violation line."""
    expect(set(DESCRIPTIONS) == set(Rule), f"undescribed {set(Rule) - set(DESCRIPTIONS)}")
    for rule in Rule:
        expect(re.fullmatch(r"[a-z]+(-[a-z]+)*", rule.value), rule.value)


def test_every_swift_rule_identifier_is_a_python_rule() -> None:
    """The ``rule`` strings in TarotCore are exactly the shared ones.

    Python adds two of its own: ``duplicate-key``, which Swift's JSONDecoder
    cannot see, and ``schema``, for a manifest the decoder accepts but the
    schema rejects.
    """
    sources = ROOT / "Packages" / "ChronoTarotKit" / "Sources" / "TarotCore"
    text = "".join(
        (sources / name).read_text(encoding="utf-8") for name in ["DeckDecodingError.swift", "DeckViolation.swift"]
    )
    swift = set(re.findall(r'case \.\w+(?:\([^)]*\))?: "([a-z-]+)"', text))
    python = {rule.value for rule in Rule} - {Rule.DUPLICATE_KEY.value, Rule.SCHEMA.value}
    expect(swift == python, f"on one side only: {sorted(swift ^ python)}")


def test_the_hook_and_the_tooling_pin_the_same_jsonschema() -> None:
    """Dependabot bumps requirements-dev.txt but not a hook's additional_dependencies."""
    requirements = (ROOT / "requirements-dev.txt").read_text(encoding="utf-8")
    config = (ROOT / ".pre-commit-config.yaml").read_text(encoding="utf-8")
    pin = re.findall(r"^jsonschema==([\d.]+)$", requirements, re.MULTILINE)
    hooked = re.findall(r'"jsonschema==([\d.]+)"', config)
    stubs = re.findall(r'"types-jsonschema==([\d.]+)"', config)
    expect(len(pin) == 1, f"requirements-dev.txt pins jsonschema {pin}")
    expect(hooked == pin * DECK_HOOKS, f"the deck hooks pin {hooked}, requirements-dev.txt {pin}")
    expect(len(stubs) == 1 and stubs[0].startswith(f"{pin[0]}."), f"types-jsonschema {stubs} for jsonschema {pin}")
