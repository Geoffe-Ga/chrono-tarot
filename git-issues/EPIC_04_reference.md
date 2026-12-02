# epic: Reference

## Epic Summary

Serve the reader with a physical deck: groups, cards in tarot order, card detail with the upright/reversed flip, search by name, number, or keyword, recently viewed cards, and Digital Crown stepping, all reachable within three interactions (S1).

## Scope

**In scope:**

- `ReferenceFeature` model and views over the real `DeckLibrary`
- Flip, search, recents, Crown stepping, keyword chips, detail effects
- The S1 interaction-count UI test

**Out of scope:**

- Locked premium decks showing previews only (FR-REF-8, Epic 6)
- Writing to the journal (FR-REF-7 forbids it)

## Success Criteria

The epic is done when:

- [ ] Any card's meaning is on screen within three interactions of opening Reference (S1)
- [ ] Search returns results as the wearer types, by name, number, or keyword
- [ ] Reference never writes to the journal (tested)
- [ ] All child issues are closed
- [ ] The app launches, draws, and passes its UI smoke tests on `main` on watchOS 26 and 27

## Child Issues

- [ ] #32 tracer-skeleton: feat(reference): list groups and cards and show card detail from the deck library
- [ ] #33 core: feat(reference): flip card detail between upright and reversed
- [ ] #34 core: feat(reference): search cards by name, number, or keyword as the wearer types
- [ ] #35 core: feat(reference): show recently viewed cards at the top of Reference
- [ ] #36 polish: feat(reference): step cards with the Digital Crown, finish detail effects, and prove S1

## Sequencing Notes

Starts after Epic 2 issue 5. Runs in parallel with Epics 3 and 5.

## SPEC Reference

`docs/SPEC.md`: §7.2 Reference; §6.3 card detail effects; §6.4 UX-4; §3.3 S1
