# epic: Decks and content

## Epic Summary

Define the deck pack format and everything that fills it: the card-position identity, the manifest schema and decoder, layered base text with overrides, validation, the Python deck tool, `DeckLibrary`, the owner-approved base text, and the Waite–Smith (1909) art re-mastered from a public-domain 1909 printing.

## Scope

**In scope:**

- Position identifiers `major.00` … `pentacles.14` (§8.1)
- `deck.json` JSON Schema, Swift decoder, layering, and the §8.5 rules
- The deck tool's `validate` and `build` commands and the pre-commit hook (§8.4)
- `DeckLibrary` and the bundle `DeckSource` replacing Epic 1's stub deck
- The content style guide and the 78-card base text, approved by the owner (ADR-0004)
- The Waite–Smith (1909) pack with art and provenance (ADR-0005, ADR-0007)

**Out of scope:**

- The Tarot de Marseille deck and premium access (Epic 6)
- Draw, Reference, and Journal behaviour (Epics 3–5)

## Success Criteria

The epic is done when:

- [ ] The app draws from the real Waite–Smith (1909) pack loaded through `DeckLibrary`
- [ ] `scripts/deck validate` passes on every committed deck and a broken fixture fails it with a typed error
- [ ] Every card's text carries the owner's approval
- [ ] The deck is under the DATA-2 budgets and its provenance record is complete
- [ ] All child issues are closed
- [ ] The app launches, draws, and passes its UI smoke tests on `main` on watchOS 26 and 27

## Child Issues

- [ ] #18 tracer-skeleton: feat(core): define card positions, the deck.json schema, and its Swift decoder
- [ ] #19 core: feat(core): layer base text under deck overrides and validate packs with typed errors
- [ ] #20 core: feat(deck-tool): add `validate` and a pre-commit hook that checks every deck.json
- [ ] #21 core: feat(deck-tool): add `build` to make HEIC cards and thumbnails within the size budget
- [ ] #22 core: feat(decks): add DeckLibrary and the bundle DeckSource, replacing the stub deck
- [ ] #23 core: docs(content): write the content style guide and the Major Arcana base text for owner approval
- [ ] #24 core: docs(content): draft the Minor Arcana base text, one suit per pull request, for owner approval
- [ ] #25 core: feat(decks): build the Waite–Smith (1909) pack from public-domain 1909 scans

## Sequencing Notes

Starts after Epic 1. Issue 5 (`DeckLibrary`) unblocks Epics 3 and 4. The content issues (6–8) can run in parallel with Epics 3–5 because text and art are data.

## SPEC Reference

`docs/SPEC.md`: §8 Content and data (8.1–8.5); §9.2 `TarotCore`, `DeckLibrary`; ADR-0004, ADR-0005, ADR-0007
