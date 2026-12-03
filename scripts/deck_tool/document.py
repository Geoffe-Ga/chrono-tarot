"""Strict JSON reading, the way TarotCore decodes a deck file.

A missing field, an unknown key, a value of the wrong type and an explicit
``null`` where a value is required are each a ``DecodeError`` named by the
rule TarotCore's ``StrictObject`` throws. Unlike TarotCore, a key that appears
twice in one object is also an error: Swift would keep the first value and
Python the last, so neither may decide (issue #20).
"""

from __future__ import annotations

import json
from typing import TYPE_CHECKING

from deck_tool.rules import DecodeError, Rule
from deck_tool.text import nfc

if TYPE_CHECKING:
    from collections.abc import Callable

# A parsed JSON value.
type JSON = dict[str, JSON] | list[JSON] | str | int | float | bool | None

# Swift decodes integers as Int, which is 64-bit on every platform the app runs on.
_INT_MIN, _INT_MAX = -(2**63), 2**63 - 1


def _unique_keys(pairs: list[tuple[str, object]]) -> dict[str, object]:
    """An object's fields, or a ``duplicate-key`` error if a key repeats.

    Keys are compared in NFC, as Swift compares strings, so ``Å`` written as
    U+00C5 and as A + U+030A are one key twice.
    """
    fields: dict[str, object] = {}
    seen: set[str] = set()
    for key, value in pairs:
        normalized = nfc(key)
        if normalized in seen:
            raise DecodeError(Rule.DUPLICATE_KEY, key)
        seen.add(normalized)
        fields[key] = value
    return fields


def _reject_constant(name: str) -> object:
    """``NaN`` and ``Infinity`` are not JSON, though Python's reader accepts them."""
    raise DecodeError(Rule.MALFORMED, name)


def parse(data: bytes) -> JSON:
    """Parse UTF-8 JSON text strictly, or raise ``DecodeError``.

    As Foundation's ``JSONDecoder`` does, it skips a leading UTF-8 byte order
    mark, and rejects an escaped surrogate left unpaired (not a Unicode
    scalar) and nesting too deep to read.
    """
    try:
        text = data.decode("utf-8-sig")
        parsed: JSON = json.loads(text, object_pairs_hook=_unique_keys, parse_constant=_reject_constant)
        # A lone surrogate is not a Unicode scalar, so the parsed text cannot be encoded.
        json.dumps(parsed, ensure_ascii=False).encode("utf-8")
    except UnicodeError as error:
        raise DecodeError(Rule.MALFORMED, "the text is not valid Unicode") from error
    except json.JSONDecodeError as error:
        raise DecodeError(Rule.MALFORMED, f"line {error.lineno} column {error.colno}: {error.msg}") from error
    except RecursionError as error:
        raise DecodeError(Rule.MALFORMED, "nested too deeply") from error
    return parsed


def as_str(value: object) -> str:
    """A JSON string."""
    if not isinstance(value, str):
        raise DecodeError(Rule.MALFORMED, f"expected a string, found {json.dumps(value)}")
    return value


def as_int(value: object) -> int:
    """A JSON number with no fractional part that fits a Swift ``Int``."""
    if isinstance(value, bool) or not isinstance(value, int | float):
        raise DecodeError(Rule.MALFORMED, f"expected an integer, found {json.dumps(value)}")
    if isinstance(value, float) and not value.is_integer():
        raise DecodeError(Rule.MALFORMED, f"expected an integer, found {value}")
    number = int(value)
    if not _INT_MIN <= number <= _INT_MAX:
        raise DecodeError(Rule.MALFORMED, f"{number} does not fit a 64-bit integer")
    return number


def as_strs(value: object) -> tuple[str, ...]:
    """A JSON array of strings."""
    return tuple(as_str(item) for item in _as_list(value))


def as_ints(value: object) -> tuple[int, ...]:
    """A JSON array of integers."""
    return tuple(as_int(item) for item in _as_list(value))


def _as_list(value: object) -> list[object]:
    if not isinstance(value, list):
        raise DecodeError(Rule.MALFORMED, f"expected an array, found {json.dumps(value)}")
    items: list[object] = value
    return items


class StrictObject:
    """A JSON object read field by field, as TarotCore's ``StrictObject`` reads it."""

    def __init__(self, value: object) -> None:
        """Wrap ``value``, which must be a JSON object."""
        if not isinstance(value, dict):
            raise DecodeError(Rule.MALFORMED, f"expected an object, found {json.dumps(value)[:40]}")
        fields: dict[str, object] = value
        self._fields = fields

    @property
    def keys(self) -> list[str]:
        """The object's keys in the order Swift sorts strings: by their NFC scalars."""
        return sorted(self._fields, key=nfc)

    def reject_unknown_keys(self, allowed: frozenset[str]) -> None:
        """Raise ``unknown-key`` for the first key, in sorted order, outside ``allowed``."""
        unknown = next((key for key in self.keys if key not in allowed), None)
        if unknown is not None:
            raise DecodeError(Rule.UNKNOWN_KEY, unknown)

    def contains(self, key: str) -> bool:
        """Whether the object holds ``key``, even with a ``null`` value."""
        return key in self._fields

    def value[T](self, key: str, kind: Callable[[object], T]) -> T:
        """A required field's value, read by ``kind``."""
        if not self.contains(key):
            raise DecodeError(Rule.MISSING_FIELD, key)
        return kind(self._fields[key])

    def value_if_present[T](self, key: str, kind: Callable[[object], T]) -> T | None:
        """An optional field's value. ``null`` is not a value, so it is malformed."""
        return kind(self._fields[key]) if self.contains(key) else None

    def nullable(self, key: str) -> str | None:
        """A present field that is a string, or ``null`` meaning "none"."""
        value = self._fields[key]
        return None if value is None else as_str(value)

    def object(self, key: str) -> StrictObject:
        """A required field that is itself an object."""
        return self.value(key, StrictObject)
