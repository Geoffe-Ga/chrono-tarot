# epic: System surfaces

## Epic Summary

Take ChronoTarot beyond the app: the widget extension, App Intents for drawing and looking up a card, App Shortcuts, the card of the day with its moon-phase stamp, complications in every accessory family, the Smart Stack, and a draw control if watchOS offers controls.

## Scope

**In scope:**

- Widget extension target sharing the App Group
- Draw and Look-up App Intents, App Shortcuts phrases
- Moon-phase function, card of the day, complications, Smart Stack
- A Control Center / Action button control if available (verify)

**Out of scope:**

- Multi-card spreads (RNG-5 is future work)

## Success Criteria

The epic is done when:

- [ ] Siri draws and saves a card with no artificial delay through `DrawService`
- [ ] The card of the day is stable for the local day, including across time-zone travel
- [ ] Complications render in circular, corner, inline, and rectangular families
- [ ] All child issues are closed
- [ ] The app launches, draws, and passes its UI smoke tests on `main` on watchOS 26 and 27

## Child Issues

- [ ] #50 tracer-skeleton: feat(system): add the widget extension and a stub Draw intent sharing the App Group
- [ ] #51 core: feat(intents): draw and save a card from Siri through DrawService with no delay
- [ ] #52 core: feat(intents): add the Look up a card intent and App Shortcuts phrases
- [ ] #53 core: feat(core): compute the moon's phase from a date as a pure function
- [ ] #54 core: feat(draw): draw a card of the day once per local day with a moon-phase stamp
- [ ] #55 core: feat(widgets): show the card of the day in complications and the Smart Stack
- [ ] #56 polish: feat(system): add a Control Center and Action button control to draw, if watchOS offers it

## Sequencing Notes

Starts after Epic 3 issue 1 and Epic 5 issue 1. Issue 4 (moon phase) can start any time after Epic 1.

## SPEC Reference

`docs/SPEC.md`: §7.5 Card of the day; §7.6 System surfaces; ADR-0002
