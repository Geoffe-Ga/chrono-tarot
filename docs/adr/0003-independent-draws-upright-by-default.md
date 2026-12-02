# ADR-0003: Draws are independent, and upright unless reversals are turned on

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-02 |
| **Decided by** | The owner, on the scoping sheet (`d10-draw-rules`) |

## Context

Wrist Arcana drew upright cards only and avoided repeating a card within a session. The no-repeat memory lived in one screen's object, so it reset whenever that object was rebuilt, and the Siri intent never saw it. ChronoTarot promises a secure, unbiased draw, and the same draw has to behave identically from the app, from Siri, and from a widget.

## Decision

1. Every draw is independent: a fresh, uniform choice from all 78 cards, with no memory of earlier draws.
2. Draws are upright by default. Reversals are a setting, off until the wearer turns it on. With it on, each draw is upright or reversed with equal probability.

## Options considered

- **Independent, reversals on by default.** The recommendation. It shows off the reversed meanings, at the cost of puzzling a newcomer with an upside-down card.
- **Independent, upright by default (chosen).** The clearest first impression, with reversals one switch away.
- **No repeats until all 78 are drawn.** What Wrist Arcana did. Rejected: it needs a saved list shared by the app, Siri, and widgets, and it makes late draws predictable. The 78th card in a cycle would be certain, which contradicts a secure draw.

## Consequences

- The draw engine keeps no state. Nothing about past draws is stored for the engine's use.
- The same card can come up twice running, about once in 78 draws. The About screen says every draw is a fresh shuffle.
- The reversed meanings are still shown in Reference for every card, whatever the setting.
- A future multi-card spread shuffles the whole deck and takes from the top, so a single spread never repeats a card.
- This is a deliberate change from Wrist Arcana's behaviour.
