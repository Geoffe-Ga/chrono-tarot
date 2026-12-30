# ADR-0042: The free deck is named "Roses & Lilies Tarot (1909)"

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-29 |
| **Decided by** | The owner |
| **Amends** | [ADR-0007](0007-launch-with-public-domain-decks-only.md), on the free deck's name and the source of its scans |

## Context

ADR-0007 chose the 1909 tarot that Pamela Colman Smith illustrated for A. E. Waite as the free deck, and called it "Waite–Smith (1909)". It bans "Rider" and "Rider-Waite", which are trademarks of U.S. Games Systems.

Research for [#25](https://github.com/Geoffe-Ga/chrono-tarot/issues/25) found that WAITE alone is also a live United States trademark for tarot cards ([no. 1978838](https://tsdr.uspto.gov/statusview/sn74540447)), and so is SMITH-WAITE TAROT DECK ([no. 3684164](https://tsdr.uspto.gov/statusview/sn77510309)). The chosen name used both words.

It also found scans of the first printing, of December 1909, by Saskia Jansen, from Jansen's own deck. They are on [Wikimedia Commons](https://commons.wikimedia.org/wiki/Category:Rider-Waite_tarot_deck_(Roses_%26_Lilies)), marked public domain by the uploader. Collectors call that printing "Roses & Lilies", after the pattern on its back.

This is not legal advice. A lawyer confirms the names and the rights before release (#62).

## Decision

1. **Name.** The free deck is called **Roses & Lilies Tarot (1909)** wherever a wearer or a buyer reads its name.
2. **Source.** Its scans are Saskia Jansen's, once Jansen agrees in writing. No scan is downloaded or committed until the owner has seen and approved the reply.
3. **What does not change.** The pack keeps the identifier `waite-smith-1909`, which nobody is shown and which journal entries and settings may store. The deck's credits still name Smith and Waite as the people who made it.

## Options considered

- **Waite–Smith (1909).** ADR-0007's name. It uses a live mark for the same kind of goods.
- **Pamela Colman Smith Tarot (1909).** Suggested by the research, which missed that PAMELA COLMAN SMITH is itself a live United States trademark for tarot cards ([no. 2265451](https://tsdr.uspto.gov/statusview/sn75302952)), owned by U.S. Games Systems. The owner chose the name above instead.

## Consequences

- SPEC IAP-12, REL-12 and the example manifest in 8.3 use the new name. Older ADRs and the card-text style guide still say "Waite–Smith" for the tradition the deck belongs to, which is a description, not the deck's name.
- REL-12's ban on "Rider" and "Rider-Waite" is unchanged. Whether "Waite" may appear in the listing, as a plain statement of who made the deck, is a question for the lawyer (#62). So is "Pamela Colman Smith". RWS TAROT DECK is a live mark for tarot cards too ([no. 6662780](https://tsdr.uspto.gov/statusview/sn90337398)).
- #25 stays open until the written permission is approved.

## Correction

On 2026-12-29, after this ADR was accepted, the two marks above were added. It had said that "Pamela Colman Smith Tarot (1909)" used no mark the research found. The decision is unchanged.
