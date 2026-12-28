# ADR-0038: Later card text ships without the owner's review

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-27 |
| **Decided by** | The owner, on 2026-12-27: "Merge PR 106 once it passes, and ship the later card text without my review." What takes the review's place is the implementer's |
| **Amends** | [ADR-0004](0004-card-text-drafted-then-owner-edited.md) |

## Context

ADR-0004 has the owner edit and approve every card's text before it ships. The style guide and the 22 Major Arcana cards waited for that review in one pull request ([#106](https://github.com/Geoffe-Ga/chrono-tarot/pull/106)). On 2026-12-27 the owner approved them as written, and then gave up the review of the text still to come: they see the text as a reading, and accept that a small inaccuracy may remain.

## Decision

**The owner's approval of #106 covers the style guide, with its length limits, and the 22 Major Arcana cards.** Automation merges it once its checks and review pass.

**Text drafted after it ships without the owner's review.** That is the Minor Arcana ([#24](https://github.com/Geoffe-Ga/chrono-tarot/issues/24)) and the Tarot de Marseille's own text ([#49](https://github.com/Geoffe-Ga/chrono-tarot/issues/49)).

Everything else in ADR-0004 stands. In place of the owner's review, each pull request of card text:

- names, card by card, the public-domain source the draft leaned on, and any theme that source does not give;
- is checked against those sources and the style guide by a reviewer who did not draft it;
- passes the tests of the text and every other check a pull request must pass.

This is about card text alone. The owner still approves the decks' art and scans, the App Store listing and each release.

## Options considered

- **Keep the review of every card.** The surest about tradition, but the text waits for one person, and every deck waits for the text.
- **Review a sample of each suit.** Less to read, with the same wait.
- **No review by the owner (chosen).**

## Consequences

- A reading that is subtly wrong about tradition is more likely to ship. Text is data, so any release can correct it.
- The owner can still change any card at any time.
- The issue bodies in `git-issues/` were written under ADR-0004 and still ask for the owner's approval. This record replaces that part of them.
