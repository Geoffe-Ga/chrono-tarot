# ADR-0004: Card text is drafted for the project and approved by the owner

| | |
| --- | --- |
| **Status** | Accepted; amended by [ADR-0038](0038-later-card-text-ships-without-the-owners-review.md): card text drafted after the Major Arcana ships without the owner's review |
| **Date** | 2026-12-02 |
| **Decided by** | The owner, on the scoping sheet (`d6-card-text`) |

## Context

Reference is the app's main job, so the text is the product. Wrist Arcana's meanings are usable, but its keywords were split from sentences by machine, giving entries such as "A Leap Of Faith Into The Unknown With Optimism". The spec needs, for all 78 cards, an upright meaning, a reversed meaning, keywords for each, and a one-line summary.

## Decision

New text is drafted for ChronoTarot to a short style guide. The owner edits and approves it, card by card. No card's text ships until the owner has approved it.

## Options considered

- **Reuse and tidy Wrist Arcana's text.** Fastest, but it carries over whatever read as generic.
- **New draft, owner edits (chosen).** One consistent voice, written for a small screen, with the owner as editor.
- **The owner writes all of it.** The most distinctive result and the slowest; likely to hold up every later epic.
- **The draft plus A. E. Waite's 1910 wording.** A good later addition. Deferred until the layout is proven.

## Consequences

- A style guide comes first: voice, length limits for a watch screen, and the rule that text describes what a card traditionally means and never predicts.
- Text arrives in pull requests the owner reviews, a suit or a group at a time, so approval is a matter of record.
- A drafted text can be subtly wrong about tradition. Each draft names the sources it leaned on, so the owner can check.
- The Tarot de Marseille needs its own text for its pip and court cards (ADR-0007). It is drafted and approved the same way.
- Text is data. It can be revised in any release without a code change.
