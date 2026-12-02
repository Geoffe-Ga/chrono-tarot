# ADR-0005: The base deck's art is re-sourced from a 1909 printing and re-mastered

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-12-02 |
| **Decided by** | The owner, on the scoping sheet (`d7-base-art`) |

## Context

Wrist Arcana's card art was never in its repository. One script downloaded 78 scans and another turned them into PNG files up to 2,000 pixels tall, far larger than any watch displays. Which printing those scans show, and on what basis they may be used, was not written down.

The spec requires art to be committed with its deck, at watch size, with its source recorded.

## Decision

The free deck's art is re-sourced from scans of a 1909 printing of the tarot Pamela Colman Smith illustrated for A. E. Waite, then cropped, colour-corrected, and encoded consistently for the watch. Wrist Arcana's processed files are not reused.

## Options considered

- **Reuse Wrist Arcana's files.** Half a day's work, with quality and provenance unknown.
- **Re-source and re-master (chosen).** Several days of careful work for a sharp, consistent set with a recorded source.
- **Commission a restoration.** The most distinctive result, at a fee and on someone else's schedule.

## Consequences

- The printing matters. The 1909 artwork is in the public domain; U.S. Games Systems claims copyright in its 1971 recoloured edition. The scans must come from an identified early printing, never from the later edition.
- Scans come only from a source that states they are public domain or CC0. Many image libraries allow non-commercial use only, which does not cover an app that sells decks.
- The deck's manifest records the work, the source of the scans, and the rights basis (spec DATA-6). A deck without that record fails validation.
- The deck tool does the batch work to the size budgets in the spec. All 78 images are checked by eye at the smallest display size.
- Art is data. It can be replaced in any release.

See ADR-0007 for the rights position of each launch deck and the sources behind it.
