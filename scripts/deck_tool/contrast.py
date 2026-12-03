"""WCAG 2 contrast between two theme colours (ADR-0014), as TarotCore's ``Contrast`` computes it."""

from __future__ import annotations

Color = tuple[int, int, int]

# The accent must reach 3:1 against each gradient stop: the WCAG 2 minimum for
# graphical objects and interface components (1.4.11). Exactly 3:1 passes.
MINIMUM_ACCENT_RATIO = 3.0

_RED, _GREEN, _BLUE = 0.2126, 0.7152, 0.0722
_LINEAR_THRESHOLD = 0.04045
_FLARE = 0.05
_CHANNEL_MAX = 255


def _linear(channel: int) -> float:
    """An sRGB channel, decoded from its 8-bit value to linear light."""
    value = channel / _CHANNEL_MAX
    return value / 12.92 if value <= _LINEAR_THRESHOLD else ((value + 0.055) / 1.055) ** 2.4


def relative_luminance(color: Color) -> float:
    """A colour's WCAG 2 relative luminance, from 0 (black) to 1 (white)."""
    red, green, blue = color
    return _RED * _linear(red) + _GREEN * _linear(green) + _BLUE * _linear(blue)


def ratio(first: Color, second: Color) -> float:
    """The contrast ratio of two colours, from 1 (identical) to 21 (black and white)."""
    lighter = max(relative_luminance(first), relative_luminance(second))
    darker = min(relative_luminance(first), relative_luminance(second))
    return (lighter + _FLARE) / (darker + _FLARE)


def too_low(value: float) -> bool:
    """Whether a ratio falls below the accent's minimum."""
    return value < MINIMUM_ACCENT_RATIO
