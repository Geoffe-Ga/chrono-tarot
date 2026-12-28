# ADR-0035: The deck library hands out a locked deck's preview cards alone, and Decks sells through DeckSelling

| | |
| --- | --- |
| **Status** | Accepted; the owner may revise it |
| **Date** | 2026-12-27 |
| **Decided by** | The implementer of #45, recorded for the owner |

## Context

Issue #45 shows a deck the wearer does not own by its preview cards: in Decks with a description, a price and a buy button (FR-DECK-3), and in Reference (FR-REF-8). A locked deck's art is in the bundle but is never shown beyond those cards (IAP-8). ADR-0030 left that rule to this issue: until now `DeckLibrary` gave the file of any card of any deck to whoever asked. These questions were open:

- **Where the rule is kept.** Reference, the Journal, Draw and the card of the day each ask for art, and each could forget it.
- **How Reference reaches a locked deck.** It browses the active deck, which is never a locked one.
- **Where the price and the purchase come from** before StoreKit does (#46).
- **What a page does when ownership changes** while it is open.
- **What the description is.** The manifest has no such field.

## Decision

**One rule, in `DeckLibrary`.** The library makes the only `DeckImages`, and names in it the files of every card of a deck the wearer owns, and of the preview cards alone of one they do not. `DeckImages.url(_:at:)` answers `nil` for a card it does not name, and `imageURL(_:at:inDeck:)` throws `deckNotOwned`. What is owned is asked on each read, as ADR-0030 has it, so a purchase and a refund both apply to the next read. No view decides anything: one that is handed no file has none to decode.

**`DeckPreview`** is what the library says of a deck to someone who does not own it: its name, its preview cards in the manifest's order, their images, its description, and the product it is sold as. It holds no other card. `DeckBrowsing.lockedDecks()` gives Reference one for each deck that is not owned, and `DeckChoosing.preview(ofDeck:)` gives Decks the one it opens.

**Every route to art:**

| Route | Why it is safe |
| --- | --- |
| Reference's groups, search, recent cards, card detail and Flip | They show the active deck, which is an owned one. If it is lost between two reads, a card with no file is not listed, found or opened |
| Reference's locked decks: list, card detail and Flip | They are built from `DeckPreview` |
| The Decks list and a deck's page | The list has no art. The page is built from `DeckPreview` |
| A draw, and its card detail | A draw takes the active deck and its art from one answer about what is owned (`activeDeckWithImages()`). A refund that lands during a draw applies to the next one, so no draw is lost (#47). Until then such a draw failed with the deck-unavailable screen and saved nothing |
| The card of the day, read back later | The library refuses the file, so the card shows its saved words with no art |
| The Journal's rows and entry detail | The library names no file, so a row has a plain placeholder and detail has one in the deck's colours |
| A widget's link | It opens the Journal's entry or Draw's card of the day, above |
| Widgets, and the intents | They show words, never a deck's art. An intent draws from the active deck |

**`DeckSelling` in DeckStore** has two calls: `price(of:)`, a string the store wrote or `nil`, and `buy(_:)`, which says how it ended. `EntitlementProvider` includes it, so #46 has one type to write. DecksFeature is handed only `DeckSelling`, so it cannot ask what is owned and disagree with the library. Until #46 a Release build's provider has no price, so nothing can be bought.

**The price has three states**: being asked for, known, and not to be had. Buy works only when it is known. Opening the page again asks again.

**After a purchase the library is asked, not the store.** The page follows the catalog, which is read again after each purchase and each time the provider says something changed. So a deck bought on another device turns the open page from Buy to Use This Deck. Buying a deck does not make it active.

**The areas hear of it as they hear of the active deck.** The identifiers of the owned decks join the root view's `pageKey` and `journalReloadKey`. Reference drops a deck the wearer now owns from its list, and closes a preview page of it that is open. The Journal drops the art of a deck the wearer does not own as soon as it hears, even off screen, and finds its preview cards' again when it next reads.

**Something already on show stays.** A card on show in Draw keeps its art (ADR-0030), and so does an entry detail that is open at the moment of a refund, until it is closed. Reference is different, because it is there to be browsed: when the active deck is lost it drops the old deck's art at once and shows the free deck's.

**The description is the manifest's `provenance.work`**, which names the work and its maker. It is a required field, so the manifest does not change.

## Options considered

- **The rule in each view or each feature's model.** Four places to keep it and none to test it. A new screen would start without it.
- **Browsing a locked deck in Reference with the active deck's screens.** Groups, search and the recent cards would each need a second form with holes in it, for four cards.
- **Leaving Reference out, and showing previews only in Decks.** FR-REF-8 says otherwise.
- **A `description` field in the manifest.** Better copy for a shop, but it changes the pack contract, its schema and the deck tool, and the first deck for sale does not exist yet.
- **The price in the manifest.** It would be wrong in every other currency, and on the day it changed.
- **Closing an open entry when its deck is refunded.** The wearer would lose their place in their own journal.

## Consequences

- `DecksFeature` imports `DeckStore`.
- #46 implements `DeckSelling` with StoreKit and adds the outcomes that wait (IAP-6). The page needs a state for each; `DeckOffer` is where they go.
- #47 adds Restore Purchases to the page (IAP-5) and tells the wearer about a refund (IAP-4).
- A Debug build has a price for the premium test deck, "$0.00". Buying it there charges nothing and lasts until the app closes.
- A pack with no `provenance.work` worth reading makes a poor page. The author of the first deck for sale should read it as copy.
