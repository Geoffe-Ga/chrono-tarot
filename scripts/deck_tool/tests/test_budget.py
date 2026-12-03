"""The DATA-2 size budget: measuring a pack, judging it, and reporting it (docs/SPEC.md 8.3).

The judgement is a pure function of byte counts, so the boundaries are tested
with plain numbers and files of exact lengths, not with encoded images.
"""

from __future__ import annotations

import json
import shutil
from typing import TYPE_CHECKING

from deck_tool import budget, cli
from deck_tool.positions import ALL
from deck_tool.tests.support import VALID_PACK, copy_pack, expect, make_root, run

if TYPE_CHECKING:
    from pathlib import Path

# Written out here rather than read from budget.py, so the tests do not take
# their expectations from the code they check. Decimal units, as NFR-4 and
# scripts/ci/archive_guard.py use.
CARD_AVERAGE = 60_000
THUMB_AVERAGE = 6_000
DECK_TOTAL = 5_200_000
CARDS = len(ALL)
OK, FAILED = 0, 1
SMALL, LARGE, TINY = 1_000, 3_000, 100


def report(card: int = 0, thumb: int = 0, deck: int = 0, count: int = 1) -> budget.BudgetReport:
    """A report of ``count`` cards and thumbnails of the given sizes, in a deck of ``deck`` bytes."""
    return budget.BudgetReport(
        cards=budget.Sizes.of([card] * count),
        thumbs=budget.Sizes.of([thumb] * count),
        deck=deck,
    )


def fill(pack: Path, card: int, thumb: int) -> None:
    """Give every image in ``pack`` an exact length, in bytes."""
    for position in ALL:
        (pack / "cards" / f"{position}.heic").write_bytes(b"c" * card)
        (pack / "thumbs" / f"{position}.heic").write_bytes(b"t" * thumb)


def test_the_budgets_are_the_ones_data_2_states() -> None:
    """60 KB average per card, 6 KB average per thumbnail, 5.2 MB per deck, in decimal bytes."""
    expect(budget.DATA_2.card_average == CARD_AVERAGE, f"card average {budget.DATA_2.card_average}")
    expect(budget.DATA_2.thumb_average == THUMB_AVERAGE, f"thumbnail average {budget.DATA_2.thumb_average}")
    expect(budget.DATA_2.deck_total == DECK_TOTAL, f"deck total {budget.DATA_2.deck_total}")


def test_a_card_average_at_the_budget_passes_and_one_byte_over_fails() -> None:
    """The average is compared exactly, without rounding to kilobytes."""
    expect(budget.problems(report(card=CARD_AVERAGE)) == [], "60 000 bytes is within the card budget")
    over = budget.problems(report(card=CARD_AVERAGE + 1))
    expect(len(over) == 1, f"one problem expected, got {over}")
    expect(over[0].startswith("cards average 60001 bytes"), f"the message names cards: {over}")


def test_a_thumbnail_average_at_the_budget_passes_and_one_byte_over_fails() -> None:
    """The thumbnail budget is an average too, as DATA-2 records."""
    expect(budget.problems(report(thumb=THUMB_AVERAGE)) == [], "6 000 bytes is within the thumbnail budget")
    over = budget.problems(report(thumb=THUMB_AVERAGE + 1))
    expect(len(over) == 1, f"one problem expected, got {over}")
    expect(over[0].startswith("thumbs average 6001 bytes"), f"the message names thumbnails: {over}")


def test_an_average_is_over_only_when_the_total_is() -> None:
    """One large card is allowed if the others make up for it."""
    sizes = budget.Sizes.of([CARD_AVERAGE * 2, 0])
    mixed = budget.BudgetReport(cards=sizes, thumbs=budget.Sizes.of([]), deck=0)
    expect(budget.problems(mixed) == [], f"an average of exactly 60 000 passes: {budget.problems(mixed)}")


def test_a_deck_at_exactly_5_2_megabytes_passes_and_one_byte_more_fails() -> None:
    """The deck total is the whole pack, compared exactly."""
    expect(budget.problems(report(deck=DECK_TOTAL)) == [], "5 200 000 bytes is within the deck budget")
    over = budget.problems(report(deck=DECK_TOTAL + 1))
    expect(len(over) == 1, f"one problem expected, got {over}")
    expect(over[0].startswith("deck 5200001 bytes"), f"the message names the deck: {over}")


def test_every_budget_broken_is_its_own_problem() -> None:
    """A report over every budget lists three problems, cards first."""
    over = budget.problems(report(card=CARD_AVERAGE + 1, thumb=THUMB_AVERAGE + 1, deck=DECK_TOTAL + 1))
    expect([line.split()[0] for line in over] == ["cards", "thumbs", "deck"], f"three problems: {over}")


def test_measure_counts_apparent_bytes_of_every_file_in_the_pack(tmp_path: Path) -> None:
    """Count, average and largest per category; the deck is every file, deck.json included."""
    pack = copy_pack(VALID_PACK, tmp_path)
    fill(pack, card=SMALL, thumb=TINY)
    (pack / "cards" / "major.00.heic").write_bytes(b"c" * LARGE)
    manifest = (pack / "deck.json").stat().st_size
    measured = budget.measure(pack)
    expect(measured.cards.count == CARDS, f"{measured.cards.count} cards")
    expect(measured.cards.largest == LARGE, f"largest card {measured.cards.largest}")
    expect(measured.cards.total == SMALL * (CARDS - 1) + LARGE, f"card total {measured.cards.total}")
    expect(measured.thumbs.count == CARDS and measured.thumbs.largest == TINY, f"thumbs {measured.thumbs}")
    expected_deck = measured.cards.total + measured.thumbs.total + manifest
    expect(measured.deck == expected_deck, f"deck {measured.deck}, expected {expected_deck}")


def test_the_report_has_the_three_line_shape_of_the_issue() -> None:
    """``cards 78 avg … max …``, ``thumbs …``, then the deck against its budget."""
    sizes = budget.BudgetReport(
        cards=budget.Sizes.of([54_200] * CARDS),
        thumbs=budget.Sizes.of([5_100] * (CARDS - 1) + [6_000]),
        deck=4_620_000,
    )
    expect(
        budget.render(sizes)
        == [
            "cards   78  avg 54.2 KB  max 54.2 KB",
            "thumbs  78  avg  5.1 KB  max  6.0 KB",
            "deck    4.62 MB / 5.20 MB budget  OK",
        ],
        f"got {budget.render(sizes)}",
    )


def test_the_summary_says_over_when_any_budget_is_broken() -> None:
    """The third line is the pack's verdict: a card average over the budget makes it OVER, too."""
    lines = budget.render(report(card=CARD_AVERAGE + 1))
    expect(lines[2].endswith("budget  OVER"), f"got {lines[2]}")


def test_the_deck_line_says_over_when_the_deck_is_over() -> None:
    """The deck total alone over its budget makes the verdict OVER."""
    lines = budget.render(report(deck=DECK_TOTAL + 1))
    expect(lines[2].endswith("budget  OVER"), f"got {lines[2]}")


def test_the_json_report_carries_the_same_numbers() -> None:
    """``--json`` is for a later consumer, so it carries exact bytes, the budgets and the verdict."""
    data = budget.as_json(report(card=CARD_AVERAGE + 1, thumb=10, deck=20, count=2))
    expect(
        data["cards"] == {"count": 2, "totalBytes": 120_002, "averageBytes": 60_001.0, "largestBytes": 60_001},
        f"cards {data['cards']}",
    )
    expect(data["deck"] == {"totalBytes": 20}, f"deck {data['deck']}")
    expect(
        data["budget"]
        == {"cardAverageBytes": CARD_AVERAGE, "thumbAverageBytes": THUMB_AVERAGE, "deckBytes": DECK_TOTAL},
        f"budget {data['budget']}",
    )
    problems = data["problems"]
    expect(data["ok"] is False and isinstance(problems, list) and len(problems) == 1, f"verdict {data}")
    expect(json.loads(json.dumps(data)) == data, "the report is plain JSON")


def test_budget_passes_a_pack_within_the_budget(tmp_path: Path) -> None:
    """``scripts/deck budget PACK`` prints the report and exits 0."""
    pack = copy_pack(VALID_PACK, tmp_path)
    fill(pack, card=CARD_AVERAGE, thumb=THUMB_AVERAGE)  # 78 x 66 KB, plus deck.json, is within 5.2 MB.
    code, lines, err = run("budget", str(pack))
    expect(code == OK, f"exit {code}: {lines} {err}")
    expect(lines[0] == f"{pack.name}: cards   78  avg 60.0 KB  max 60.0 KB", f"got {lines}")


def test_budget_fails_a_pack_over_the_budget_naming_the_budget(tmp_path: Path) -> None:
    """One byte over the card average fails, on stderr, with the pack's name."""
    pack = copy_pack(VALID_PACK, tmp_path)
    fill(pack, card=CARD_AVERAGE, thumb=THUMB_AVERAGE)  # 78 x 66 KB, plus deck.json, is within 5.2 MB.
    (pack / "cards" / "major.00.heic").write_bytes(b"c" * (CARD_AVERAGE + CARDS))
    code, lines, err = run("budget", str(pack))
    expect(code == FAILED, f"exit {code}: {lines} {err}")
    expect(f"{pack.name}: cards average" in err, f"stderr names the budget: {err}")


def test_budget_json_is_one_document_per_pack(tmp_path: Path) -> None:
    """``--json`` prints a list with one object per pack, keyed by its name."""
    pack = copy_pack(VALID_PACK, tmp_path)
    code, lines, _ = run("budget", "--json", str(pack))
    data = json.loads("\n".join(lines))
    expect(code == OK and [entry["pack"] for entry in data] == [pack.name], f"exit {code}: {data}")


def test_budget_all_checks_every_pack_the_validator_checks(tmp_path: Path) -> None:
    """``--all`` finds the same packs as ``validate --all`` and fails on any pack over budget."""
    root = make_root(tmp_path)
    real = copy_pack(VALID_PACK, root / "Decks")
    fill(real, card=CARD_AVERAGE + 1, thumb=0)
    code, lines, err = run("budget", "--all", root=root)
    expect(code == FAILED, f"exit {code}: {lines} {err}")
    expect(any(line.startswith(f"{real.name}: deck") for line in lines), f"the real pack is measured: {lines}")
    expect("cards average" in err, f"stderr names the budget: {err}")


def test_budget_all_fails_when_it_finds_no_pack(tmp_path: Path) -> None:
    """A gate that measures nothing must not pass."""
    code, _, err = run("budget", "--all", root=tmp_path)
    expect(code == FAILED and "no deck packs found" in err, f"exit {code}: {err}")


def test_the_repository_packs_are_within_the_budget() -> None:
    """What the deck-budget hook runs: every committed pack."""
    code, lines, err = run("budget", "--all")
    expect(code == OK, f"exit {code}: {lines} {err}")


def test_discovery_skips_hidden_directories_such_as_a_killed_build(tmp_path: Path) -> None:
    """A staging copy left by a killed build, ``Decks/.<name>.build-*``, holds a deck.json but is no pack."""
    root = make_root(tmp_path)
    real = copy_pack(VALID_PACK, root / "Decks")
    staging = root / "Decks" / f".{real.name}.build-abc123"
    shutil.copytree(real, staging)
    expect([pack for pack, _ in cli.discover(root)] == [real], f"found {cli.discover(root)}")
    expect(cli.strays(root) == [], f"strays {cli.strays(root)}")
