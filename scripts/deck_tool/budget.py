"""The DATA-2 size budget of a deck pack (docs/SPEC.md 8.3).

Sizes are apparent bytes in decimal units (1 KB = 1 000 bytes, 1 MB =
1 000 000 bytes), the convention ``scripts/ci/archive_guard.py`` uses for
NFR-4: its ``MEGABYTE`` and ``apparent_size``. They are repeated here rather
than imported, so the deck tool does not depend on a CI script. Measuring
needs no image library, so the gate can check a pack without decoding it.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import TYPE_CHECKING

if TYPE_CHECKING:
    from collections.abc import Sequence
    from pathlib import Path

KILOBYTE = 1_000
MEGABYTE = 1_000_000
CARDS_DIR = "cards"
THUMBS_DIR = "thumbs"
IMAGE_SUFFIX = ".heic"


@dataclass(frozen=True)
class Budget:
    """The limits a pack must keep, in bytes."""

    card_average: int
    thumb_average: int
    deck_total: int


# DATA-2: card images average at most 60 KB, thumbnails average at most 6 KB,
# and the whole pack, deck.json included, at most 5.2 MB (the owner's ruling on
# #21, so a deck at both averages, 78 x 66 KB = 5.148 MB, fits).
DATA_2 = Budget(card_average=60 * KILOBYTE, thumb_average=6 * KILOBYTE, deck_total=5_200 * KILOBYTE)


@dataclass(frozen=True)
class Sizes:
    """The sizes of one kind of image in a pack."""

    count: int
    total: int
    largest: int

    @classmethod
    def of(cls, sizes: Sequence[int]) -> Sizes:
        """Summarize a list of file sizes."""
        return cls(count=len(sizes), total=sum(sizes), largest=max(sizes, default=0))

    @property
    def average(self) -> float:
        """The mean size, or 0 when there are none."""
        return self.total / self.count if self.count else 0.0

    def over(self, average: int) -> bool:
        """Whether the mean exceeds ``average``, compared exactly in whole bytes."""
        return self.total > average * self.count


@dataclass(frozen=True)
class BudgetReport:
    """What a pack weighs: its card images, its thumbnails and all of it."""

    cards: Sizes
    thumbs: Sizes
    deck: int


def _apparent(path: Path) -> int:
    """A file's length; a symbolic link counts at its own size and is not followed."""
    return path.lstat().st_size


def measure(pack: Path) -> BudgetReport:
    """Measure ``pack``: its card images, its thumbnails, and every file in it."""
    files = [path for path in pack.rglob("*") if path.is_symlink() or path.is_file()]

    def sizes(folder: str) -> Sizes:
        return Sizes.of(
            [_apparent(path) for path in files if path.parent == pack / folder and path.suffix == IMAGE_SUFFIX]
        )

    return BudgetReport(cards=sizes(CARDS_DIR), thumbs=sizes(THUMBS_DIR), deck=sum(_apparent(path) for path in files))


def problems(report: BudgetReport, budget: Budget = DATA_2) -> list[str]:
    """One line for each budget ``report`` breaks: cards, then thumbnails, then the deck."""
    found = [
        f"{name} average {sizes.average:.0f} bytes is over the {limit} byte budget (DATA-2)"
        for name, sizes, limit in (
            ("cards", report.cards, budget.card_average),
            ("thumbs", report.thumbs, budget.thumb_average),
        )
        if sizes.over(limit)
    ]
    if report.deck > budget.deck_total:
        found.append(f"deck {report.deck} bytes is over the {budget.deck_total} byte budget (DATA-2)")
    return found


def _line(name: str, sizes: Sizes) -> str:
    return (
        f"{name:<6}{sizes.count:>4}  avg {sizes.average / KILOBYTE:>4.1f} KB  max {sizes.largest / KILOBYTE:>4.1f} KB"
    )


def render(report: BudgetReport, budget: Budget = DATA_2) -> list[str]:
    """The three-line report: cards, thumbnails, then the deck against its budget and the pack's verdict.

    The verdict is OVER when any budget breaks, not only the deck's.
    """
    verdict = "OVER" if problems(report, budget) else "OK"
    deck = f"{'deck':<6}{report.deck / MEGABYTE:>6.2f} MB / {budget.deck_total / MEGABYTE:.2f} MB budget  {verdict}"
    return [_line("cards", report.cards), _line("thumbs", report.thumbs), deck]


def _sizes_json(sizes: Sizes) -> dict[str, int | float]:
    return {
        "count": sizes.count,
        "totalBytes": sizes.total,
        "averageBytes": sizes.average,
        "largestBytes": sizes.largest,
    }


def as_json(report: BudgetReport, budget: Budget = DATA_2) -> dict[str, object]:
    """The report as plain JSON values, in exact bytes, with the budgets and the verdict."""
    found = problems(report, budget)
    return {
        "cards": _sizes_json(report.cards),
        "thumbs": _sizes_json(report.thumbs),
        "deck": {"totalBytes": report.deck},
        "budget": {
            "cardAverageBytes": budget.card_average,
            "thumbAverageBytes": budget.thumb_average,
            "deckBytes": budget.deck_total,
        },
        "problems": found,
        "ok": not found,
    }
