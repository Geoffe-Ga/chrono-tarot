# epic: Draw

## Epic Summary

Make the draw real and worth showing: the secure, unbiased, stateless draw engine and the shared `DrawService`, the reveal and card detail, the Liquid Glass orb, reversals, Double Tap, haptics, Always On behaviour, and the failure paths.

## Scope

**In scope:**

- Draw engine in `TarotCore` (RNG-1 to RNG-7) and `DrawService` (draw, then save)
- `DrawFeature` model and views: reveal, card detail, quick reveal
- Glass orb, morph, mesh gradient, and accessibility fallbacks (DS-1 to DS-5, UX-2)
- Reversals and quick-reveal settings (FR-DRAW-3, FR-SET-1 in part)
- Double Tap, haptics, Always On (UX-3, UX-5, UX-6)
- Save failure and deck load failure (FR-DRAW-4, FR-DRAW-8)

**Out of scope:**

- Journal persistence (Epic 5); this epic saves through the `JournalStore` protocol
- Card of the day and intents (Epic 7)
- Restore Purchases and About (Epics 6 and 8)

## Success Criteria

The epic is done when:

- [ ] From launch, one tap or one Double Tap produces a revealed card (S2)
- [ ] The counting-generator test proves the engine unbiased by construction
- [ ] A failed save still shows the card and tells the wearer it was not saved
- [ ] All child issues are closed
- [ ] The app launches, draws, and passes its UI smoke tests on `main` on watchOS 26 and 27

## Child Issues

- [ ] #26 tracer-skeleton: feat(draw): add the draw engine and DrawService behind the existing draw control
- [ ] #27 core: feat(draw): reveal the card at full height and open card detail
- [ ] #28 core: feat(draw): make the draw control a Liquid Glass orb that morphs into the card
- [ ] #29 core: feat(draw): add reversals and quick reveal as settings
- [ ] #30 polish: feat(draw): add Double Tap, draw and reveal haptics, and Always On behaviour
- [ ] #31 edges: feat(draw): handle a failed save and a deck that fails to load

## Sequencing Notes

Starts after Epic 2 issue 5. Runs in parallel with Epics 4 and 5. Issue 6 also waits on Epic 5 issue 1.

## SPEC Reference

`docs/SPEC.md`: §6.3, §6.4, §7.1, §11 Randomness; ADR-0003
