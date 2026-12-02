# ADR-0002: Version 1 adds a card of the day, with a moon-phase stamp on that card only

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-02 |
| **Decided by** | The owner, on the scoping sheet (`d2-differentiators`) |

## Context

App Review guideline 4.3(b) accepts a new tarot app only if it offers "a meaningfully different or improved experience". The baseline in the spec is fast reference, a secure draw with a Liquid Glass reveal, a journal, and Siri. The question was what else the first submission should carry, knowing each addition delays it.

## Decision

Version 1 adds:

1. **A card of the day.** One optional draw per local day, shown in complications and the Smart Stack.
2. **A moon-phase stamp on the card of the day.** The name and symbol of the moon's phase on the day the card was drawn. Ordinary draws do not carry it.

## Options considered

- **Card of the day (chosen).** The one extra that only a watch can do: it puts the app on the watch face.
- **Moon-phase stamp on every draw.** Offered on the sheet. The owner narrowed it to the card of the day, which keeps ordinary draws and the journal plain.
- **Three-card spread.** Deferred. Adding it later needs a journal migration, because one entry would hold three cards.
- **On-device generated reflections.** Deferred. Generated text can read as prediction, its output is not deterministic, and which watches can run the model is unconfirmed.

## Consequences

- The app gains a widget extension, and the journal store lives in an App Group so the extension and the intents can read it. The spec already assumes both.
- The moon's phase is computed on the watch from the date alone, by a pure function in `TarotCore`, so it works offline and is tested against a table of known dates. It names one of eight phases and should agree with a published almanac to within a day.
- A journal entry records whether it is an ordinary draw or a card of the day. The phase is derived from the entry's date, not stored.
- The store listing can say the app lives on the watch face, which is the strongest single line in the review notes.
