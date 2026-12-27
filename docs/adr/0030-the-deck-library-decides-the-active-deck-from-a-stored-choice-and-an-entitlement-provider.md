# ADR-0030: The deck library decides the active deck, from a stored choice and an entitlement provider

| | |
| --- | --- |
| **Status** | Accepted; the owner may revise it. Extended by ADR-0035, which withholds a locked deck's art |
| **Date** | 2026-12-24 |
| **Decided by** | The implementer of #43, recorded for the owner |

## Context

Issue #43 lists the decks, lets the wearer choose the active one (FR-DECK-1, FR-DECK-2), and puts a stub where StoreKit will go (IAP-2, #46, #47). The spec says what must hold: the choice persists and applies to Draw, Reference, intents and widgets, only owned decks can be made active (IAP-8), the free deck is always owned (IAP-7), and a premium test deck exercises the path and never ships (IAP-11). It leaves open:

- **Who decides which deck is active.** Before this, `DeckLibrary.activeDeck()` was always the first free deck, and Draw, Reference and the draw service each read it.
- **What happens to a stored choice that cannot be used**, because the deck was refunded or is no longer in the app.
- **How the app learns that ownership changed** while it runs.
- **Where one string is stored**, given that ADR-0022 keeps only switches and lists.
- **How a Release build is kept from unlocking anything** through the stand-in for StoreKit.

## Decision

**DeckLibrary decides, on every read.** The library takes a `ChoiceSettingsStore` and an `EntitlementProvider` at `init`. `activeDeck()` is the stored choice while the app has that deck and the wearer owns it, and the first free deck otherwise. Neither answer is cached, so a choice, a purchase or a refund applies to the next draw, whoever asks: the draw service already reads `activeDeck()` on each draw, so an intent that draws through it follows the choice with no code of its own.

**Falling back never overwrites the choice.** The library logs it and leaves the stored value alone, so a deck that is restored after a refund, or returns in an update, is active again.

**Ownership is one rule.** A deck is owned if its manifest says it is free, whatever a provider answers (IAP-7), or if the provider names it. `choose(deck:)` refuses any other with `DeckLibraryError.deckNotOwned`, so the rule does not depend on the list drawing the right rows.

**`EntitlementProvider` in DeckStore.** `ownedDecks()` answers the one question, and cannot fail: a provider that cannot check answers with the best it knows (IAP-3). `changes()` is a stream that carries no value; it only says "ask again", so there is one source of the answer. The root view runs `CompositionRoot.followEntitlements()`, which reads the Decks list again on each change.

**Two providers.** `FreeDeckEntitlementProvider` owns nothing to buy and has no state: every Release build runs on it until #46. `FakeEntitlementProvider` owns what it is told, for tests and Debug builds.

**The Release proof has four parts.** The fake's whole file is inside `#if DEBUG`, so Release code that named it would not compile. A test pins the Release branch of `LiveLaunch` to `FreeDeckEntitlementProvider`. The archive guard fails a Release archive in which any file names `FakeEntitlementProvider`, or holds the text of the launch argument that hands it a deck. And that archive holds no premium test deck to unlock.

**`DeckChoosing` for the Decks list.** DecksFeature reads the catalog and chooses through this protocol of DeckLibrary's, as Reference reads through `DeckBrowsing` (ADR-0021). It reaches no draw and no journal.

**`SettingChoice`, a third kind of setting.** One optional string per case, beside the switches and lists, with one case, `activeDeck`. The one-time copy to the App Group carries it, and UI tests pin it unset with `-activeDeck ()`: `UserDefaults` reads that as an array, which is not a string. `settings_pins.py` enforces the pin.

**How the areas hear of a change.** The active deck's identifier is part of the root view's `pageKey`, so `pageChanged()` tells Draw and Reference, once per change. Draw loads the new deck's name and colours for its draw control. A card on show keeps its own deck's name, art and colours until it is put away. Reference reads the new deck and keeps the page it was on, because every deck has the same 78 positions. The journal is not told: each entry stores its own deck (DATA-4).

**The premium test deck.** `scripts/development-deck` generates `DevelopmentDecks/premium-test/` beside the free development pack, in other colours, under the rules of ADR-0016. A Debug build lists it as not owned unless a UI test launches with `-ChronoTarotUITestOwnPremiumTestDeck`. The archive guard now recognises a copy of any pack in `DevelopmentDecks/`, by its id or any field of its provenance, and proves it on each archive.

## Options considered

- **The active deck in AppShell, handed to each feature.** The intents and widgets would each need the same rule again, and a feature could hold a stale deck.
- **Clearing a stored choice that cannot be used.** Simpler to reason about, but a refund made by mistake, or one launch in which StoreKit answers late, would lose the wearer's choice for good.
- **A stream of owned identifiers.** One call fewer, but then the stream and `ownedDecks()` could disagree.
- **`Decks/premium-test/`, as the issue says.** `Decks/` is for decks that ship, and the archive guard refuses to run unarmed once it holds a pack (ADR-0016). Debug-only packs belong in `DevelopmentDecks/`, which Release already excludes.
- **The fake in TestSupport.** Tests could use it, but a Debug build could not, because the app never links TestSupport (ADR-0012).

## Consequences

- `DeckLibrary` imports `DeckStore` and `Settings`, and `DecksFeature` imports `DeckLibrary`. DeckStore still imports nothing; StoreKit arrives with #46, behind the same protocol.
- #46 replaces `FreeDeckEntitlementProvider` in `LiveLaunch`'s Release branch, and changes the test that pins it. The free deck's rule and the guard's checks stay.
- #47 tells the wearer when a refund takes the active deck away (IAP-4). Until then the app only falls back, and logs it.
- Entry detail still shows any bundled deck's art. Withholding a locked deck's art (IAP-8) stays with #45 and #47.
- Widgets show no deck yet. The choice is in the App Group's defaults, so an extension can read it when one does.
- When #25 adds the first real deck, `Decks` is read before `DevelopmentDecks`, so it becomes the default deck in Debug builds too.
