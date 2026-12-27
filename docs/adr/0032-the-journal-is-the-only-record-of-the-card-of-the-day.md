# ADR-0032: The journal is the only record of the card of the day, and a card's day ends where it was drawn and where the wearer is

| | |
| --- | --- |
| **Status** | Accepted; the owner may revise it |
| **Date** | 2026-12-24 |
| **Decided by** | The implementer of #54, recorded for the owner |

## Context

Once per local day the wearer can draw a card of the day (FR-DAY-1). It must not change until the next local day, "including across time-zone travel within that day" (FR-DAY-2), and nothing is drawn unless the wearer asks (FR-DAY-3). The spec leaves open:

- **What "the next local day" is** for a wearer who flew somewhere the date is already another one, or whose clock was changed.
- **Where the app remembers that today's card was drawn.**
- **What happens** when the card is deleted, when its save fails, when the journal cannot be read or opened ([ADR-0027](0027-protect-the-journal-until-first-unlock-and-run-without-a-store-that-will-not-open.md)), and when its deck is no longer available.

## Decision

**The journal is the only record.** Today's card is the newest entry of kind `daily` whose day has not ended. No setting, file or cache repeats it, so nothing can disagree with the Journal. Each entry already stores its kind, instant and zone (docs/SPEC.md 8.6), so the stored schema does not change.

**A card's day is its own date, in both places.** The card belongs to the date it was drawn on, in the zone it was drawn in. It is today's from the earlier start of that date to the later end of it, comparing the zone it was drawn in with the zone the wearer is in now. `DailyCardPeriod` in TarotCore computes this from dates and zones alone:

- **At home**, that is midnight to midnight, 23 to 25 hours when clocks change.
- **Flown east**, a change of zone alone never ends the day. A card drawn at 21:00 in New York is still today's in Paris at 05:30, and stops being so at 06:00, midnight in New York.
- **Flown west**, a date the wearer lives through twice has one card: a card drawn in Paris on the 24th lasts to the end of the 24th in New York.
- **The clock set back.** A card dated after today is not today's, so a clock that ran ahead does not cost the wearer today's card. When that date comes, the card is its card.
- **More than one qualifies**, as when the wearer drew on two dates in Paris and then flew west: the newest is today's, so the flight changes nothing.

**Two calls, not one.** `DailyCardDrawing` has `cardOfTheDay(now:calendar:)`, which only reads, and `drawCardOfTheDay(now:calendar:)`, which returns today's card if there is one and otherwise draws and saves it. Everything that runs without the wearer asking has only the first to call: launch, a change of page, coming back to the front, and a new day, zone or clock. The second runs from one place, a tap on the invitation.

**One card for two requests at once.** The service answers daily draws one at a time, from the read to the save, so the second finds the first one's card.

**When something is missing, the app says what is true.**

- **Deleted from the Journal.** Today has no card again, and the invitation returns. The wearer may draw another, a new independent draw.
- **The save fails.** The card is shown, stamped, and said not to be saved, as for any draw (FR-DRAW-4). Today still has no card, so the invitation stays, and another tap draws another card.
- **The journal cannot be read or opened.** No daily card is drawn, because there may already be one. A tap says that the card of the day needs the journal, which could not be read. Ordinary draws work as before.
- **The deck is gone.** The card stays today's. It is shown in the words its entry saved, with a placeholder for its art and no keywords (FR-JRN-10), and is never replaced by a card from another deck.

**The stamp is computed, not stored**, from the entry's date in the zone it was drawn in (FR-DAY-5), so it reads the same everywhere the wearer goes.

## Options considered

- **The date alone, in the zone the wearer is in.** The simplest rule. But a card drawn at 21:00 in New York would be yesterday's on landing in Paris six hours later, which FR-DAY-2 forbids.
- **The date alone, in the zone the card was drawn in.** Flying west then offers a second card for a date that already has one.
- **24 hours from the draw.** Not a local day: a card drawn at 22:00 would block the next evening's until 22:00.
- **A stored "drawn today" flag, or the card's identifier in the settings.** A second record that a deletion, a failed save or a restored journal could contradict.
- **Remembering a card whose save failed until midnight.** The app would claim a card the Journal does not hold, and forget it at the next launch.
- **Drawing when the journal cannot be read.** It could give one day two cards, and could not save either.
- **Blocking a second card after a deletion.** This needs a record of something the wearer asked to be deleted (NFR-8).

## Consequences

- `JournalStore` gains `dailyCards(drawnIn:)`, which reads only the daily entries of a range of dates.
- A wearer who flies far enough east waits longer than usual for the next card: up to the later of the two midnights.
- A wearer can draw again after deleting. This is a private journal, and nothing is won by it.
- #55's complications can read the same rule. The widget process must read through `cardOfTheDay` or `DailyCardPeriod` rather than decide the day itself.
- The intent of #51 has only `CardDrawing`, so what it draws is always ordinary and carries no stamp (FR-DAY-4).
