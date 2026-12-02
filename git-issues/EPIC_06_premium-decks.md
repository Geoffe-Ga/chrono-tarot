# epic: Premium decks

## Epic Summary

Make decks a catalog that can be sold without code changes: the Decks screen, the active deck, per-deck theming, locked previews, StoreKit 2 purchase, restore, refund handling and an offline ownership cache, and the Tarot de Marseille with its own titles, numbering, text, and art.

## Scope

**In scope:**

- `DecksFeature`, `EntitlementProvider` (fake and StoreKit), `DeckStore`
- Deck theming, locked-deck previews, the active-deck rules
- StoreKit configuration file and tests for purchase, cancel, pending, failure, restore, refund
- The premium test deck (never in a release build) and the Tarot de Marseille

**Out of scope:**

- Licensed or revenue-share decks (IAP-13)
- A downloaded-deck `DeckSource` (ADR-0006 leaves the seam only)

## Success Criteria

The epic is done when:

- [ ] Adding a premium deck needs only a pack, a product, and a StoreKit configuration entry
- [ ] Every IAP-10 flow is covered by StoreKit tests
- [ ] Changing the active deck retints the whole interface
- [ ] The Tarot de Marseille validates, is locked until bought, and its text is owner-approved
- [ ] All child issues are closed
- [ ] The app launches, draws, and passes its UI smoke tests on `main` on watchOS 26 and 27

## Child Issues

- [ ] #43 tracer-skeleton: feat(decks): list the deck catalog, choose the active deck, and stub entitlements
- [ ] #44 core: feat(design): retint the whole interface from the active deck's theme
- [ ] #45 core: feat(decks): show only preview cards for locked decks, in Decks and Reference
- [ ] #46 core: feat(store): buy decks with StoreKit 2 and cover every purchase outcome in tests
- [ ] #47 edges: feat(store): restore purchases, relock on refund, and cache ownership offline
- [ ] #48 core: feat(decks): build the Tarot de Marseille pack from public-domain Conver scans
- [ ] #49 core: docs(content): draft the Tarot de Marseille's own text for owner approval

## Sequencing Notes

Starts after Epics 2, 3, and 4 have landed their skeletons.

## SPEC Reference

`docs/SPEC.md`: §7.4 Decks and settings; §10 Premium decks; §6.2 DS-6; ADR-0006, ADR-0007
