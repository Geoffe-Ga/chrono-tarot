"""How the deck rules read text, defined scalar by scalar so Swift and Python agree.

TarotCore's ``CardTextRules`` uses the same definitions, and both languages
are tested against ``Fixtures/expectations.json``:

- White space is a scalar with Unicode's White_Space property, the
  ``whiteSpace`` list there. Python's ``str.isspace`` differs (it counts
  U+001C to U+001F), so it is not used.
- Text is blank when every scalar is white space; empty text is blank.
- A keyword's words are its runs of scalars between white space.
- Two keywords repeat when their identities match: the words joined by one
  space, each scalar lowercased by its full Unicode mapping with no context
  (a final capital sigma becomes U+03C3, not the final form U+03C2), then
  put in NFC.
- Object keys are ordered, and compared for duplicates, by their NFC form,
  as Swift orders and compares strings.
"""

from __future__ import annotations

import re
import unicodedata

WHITE_SPACE = frozenset(
    {
        *range(0x09, 0x0E),
        0x20,
        0x85,
        0xA0,
        0x1680,
        *range(0x2000, 0x200B),
        0x2028,
        0x2029,
        0x202F,
        0x205F,
        0x3000,
    }
)
_SEPARATORS = re.compile("[" + "".join(re.escape(chr(point)) for point in sorted(WHITE_SPACE)) + "]+")


def nfc(text: str) -> str:
    """The text in Unicode Normalization Form C."""
    return unicodedata.normalize("NFC", text)


def is_blank(text: str) -> bool:
    """Whether every scalar of the text is white space."""
    return all(ord(scalar) in WHITE_SPACE for scalar in text)


def words(keyword: str) -> list[str]:
    """The keyword's words: its runs of scalars between white space."""
    return [word for word in _SEPARATORS.split(keyword) if word]


def keyword_identity(keyword: str) -> str:
    """What two keywords share when one repeats the other."""
    spaced = " ".join(words(keyword))
    return nfc("".join(scalar.lower() for scalar in spaced))
