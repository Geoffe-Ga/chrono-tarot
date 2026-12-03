"""The 78 position identifiers every deck has, such as ``major.08`` (docs/SPEC.md 8.1).

It mirrors TarotCore's ``CardPosition``: a group, a dot, and two ASCII digits
in the group's range.
"""

from __future__ import annotations

from deck_tool.rules import DecodeError, Rule

# Each group and the numbers its positions carry, in tarot order.
GROUPS: dict[str, range] = {
    "major": range(22),
    "wands": range(1, 15),
    "cups": range(1, 15),
    "swords": range(1, 15),
    "pentacles": range(1, 15),
}

ALL: tuple[str, ...] = tuple(f"{group}.{number:02d}" for group, numbers in GROUPS.items() for number in numbers)
_KNOWN = frozenset(ALL)


def is_position(identifier: str) -> bool:
    """Whether ``identifier`` names one of the 78 positions."""
    return identifier in _KNOWN


def position(identifier: str) -> str:
    """``identifier``, or a ``unknown-position`` error if it names no position."""
    if not is_position(identifier):
        raise DecodeError(Rule.UNKNOWN_POSITION, identifier)
    return identifier
