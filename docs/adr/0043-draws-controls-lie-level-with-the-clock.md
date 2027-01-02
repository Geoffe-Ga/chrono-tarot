# ADR-0043: Draw's controls lie level with the clock, as an overlay and not a toolbar

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2027-01-02 |
| **Decided by** | The owner, on [#281](https://github.com/Geoffe-Ga/chrono-tarot/issues/281) (the gear at the top left, level with the clock, taking no room from the page; a bigger orb that looks like a button); the implementer of #281 (an overlay rather than a toolbar, the card of the day's control beside the gear, and the orb's own press in place of interactive glass) |
| **Amends** | [ADR-0020](0020-settings-live-in-their-own-module.md), on where Draw's gear sits |

## Context

ADR-0020 gave the gear a row of its own above Draw's screen, which the card of the day's control later joined. The row took 44 pt from the page, and the orb was between 45.5 and 57 pt across.

ADR-0020 also gave two reasons against a toolbar: watchOS wraps a toolbar item in nested elements that each take its identifier, and a toolbar needs a `NavigationStack`, whose bar takes height from the card. #281 measured both on the watchOS 26.2 simulators.

## Decision

1. **An overlay level with the clock.** The gear and the card of the day's control lie over the page, in the strip the clock is in, at the top left. DesignSystem's `clockRow` centres them in the strip, or puts them at the top of the screen where the strip is shorter than 44 pt. They are not in a stack with the page, so they take no height from it, and nothing moves as they come and go.
2. **Where they show does not change.** The gear shows at the draw control and on the deck-failure screen, and not over a card.
3. **The orb has its own press.** The orb is a raised button on a base: under a finger it sinks and dims, and with Reduce Motion it only dims. Its glass is no longer the system's interactive glass.

## Options considered

| Option | Height it takes from the page | Outcome |
| --- | --- | --- |
| A row above the page (ADR-0020) | 44 pt | Replaced: the orb needs the height |
| A toolbar item | 7.5 pt at 40 mm and 9 pt at 46 mm, for the navigation bar | Rejected: it also gave four nested elements with the gear's identifier, and lay 9 pt below the clock |
| An overlay in the clock's strip | None | Chosen |

For the press, interactive glass was tried with the new orb on the 46 mm simulator. It swelled and whitened the orb and greyed its glyph, against a press that sinks and dims.

## Consequences

- The orb takes 0.6 of the stage's width on all eight screen sizes, 90 to 119 pt across. SPEC section 15 lists each.
- The app, not the system, now keeps the controls clear of the clock. They are 99 pt wide together at every text size, and a unit test holds the card of the day's control to its size. The widest times and the system's status icons were not measured.
- The strip's height is read from the safe area, so the controls follow a change to it in a later watchOS. They need a look on each new screen size.
- No glass in the app reacts to touch by itself now. A new glass control needs a press of its own.
- The rest of ADR-0020 stands.
