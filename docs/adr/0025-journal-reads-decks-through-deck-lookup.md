# ADR-0025: The Journal reads decks through DeckLibrary's read-only DeckLookup protocol

| | |
| --- | --- |
| **Status** | Accepted; the owner may revise it |
| **Date** | 2026-12-12 |
| **Decided by** | The implementer of #38, recorded for the owner |

## Context

Issue #38 gives each Journal row its card's thumbnail (FR-JRN-1), and #39 will give entry detail the card's art and, when the art is missing, a placeholder in the deck's colours (FR-JRN-3, FR-JRN-10). Both read decks, and three facts constrain how.

1. **JournalFeature could reach no deck.** Section 9.2 lets a feature import `TarotCore`, `DesignSystem` and service protocols. `Package.swift`'s `services` table gave `JournalFeature` one edge, `Journal`, so `DeckLibrary`, which finds a deck's images, was out of its reach.
2. **An entry names its own deck.** A journal entry records the id of the deck it was drawn from (8.6), which need not be the active deck. `DeckBrowsing` (ADR-0021) reads only the active deck and a deck's images; it cannot give a deck's aspect ratio or colours by id.
3. **A list must not ask once per row.** The Journal lists up to 5,000 entries (FR-JRN-2). A lookup per row is a trip to the library's actor per row.

## Decision

- `DeckLibrary` defines a `DeckLookup` protocol with three reads: `deck(id:)`, which returns the resolved deck, whose manifest carries the deck's name, theme and aspect ratio; `images(inDeck:)`, which returns a `DeckImages` value that finds every card's image and thumbnail without another trip; and `imageURL(_:at:inDeck:)`, for one card. `DeckLibrary` conforms with the methods it already had. The protocol has no draw, no journal and no active deck.
- `Package.swift` gives `JournalFeature` a second service edge, `["Journal", "DeckLibrary"]`. `JournalModel` takes only `any DeckLookup`.
- The composition root hands its one `DeckLibrary` to the Journal as well, so every pack is still read once per launch (section 2.3).
- The Journal reads decks only while its page is on screen (`CompositionRoot.reloadJournal()`), as Reference does (`pageChanged()`). The Journal is reloaded at launch and on every page change and save. Without this rule, launch would read decks for a page nobody has opened, and the read would compete with Draw's read of the active deck. The problem was found through the UI tests' failing first deck read (QE-8), which the Journal's lookup used up before Draw could.
- The Journal's model looks each deck up once per load, through `deck(id:)` and `images(inDeck:)`, and keeps the result for that load's pages. A deck it cannot find gives its rows a placeholder; it is not a journal failure (FR-JRN-10).
- #39 reads entry detail's art and the deck's colours through the same protocol, with `imageURL(_:at:inDeck:)` and `deck(id:)`, and adds no edge.

## Options considered

- **`DeckLookup` in DeckLibrary, with a new edge (chosen).** It follows ADR-0012 and ADR-0021: the service's module owns its protocol, and the edge is listed in the `services` table, where it is visible. The library conforms with no new code, so the real library over fixture packs is the test double, and nothing sits outside the coverage gate.
- **A protocol owned by JournalFeature, with an adapter in AppShell.** It needs no new edge (dependency inversion). But the protocol cannot use DeckLibrary's types (`DeckImages`, `CardImage`, `DeckLibraryError`), so AppShell would need an adapter that maps errors and builds thumbnail URLs. AppShell is not measured by the coverage gate (QE-9), so that logic would go untested by the gate, which is why ADR-0021 turned down the same option for Reference.
- **A closure from AppShell, `(deckID, position) -> thumbnail`.** No edge and no protocol, but it hides a service dependency outside the `services` table, asks once per row, and #39 would have to invent the protocol anyway.
- **Reuse `DeckBrowsing`.** It has no lookup of a deck by id, and adding one would give Reference a read it does not need.

## Consequences

- The edge lets `JournalFeature` see DeckLibrary's concrete types too, such as `DeckLibrary` itself, as the `Journal` edge does for `SwiftDataJournalStore` (ADR-0012). Only the composition root builds them.
- The Journal cannot draw: `JournalFeature` still cannot import `DrawService`, and `DeckLookup` has no draw.
- Deck selection (#43) does not touch the Journal: an entry's deck is the one it names, not the active deck.
- Section 9.2's feature row cites this ADR beside ADR-0021.
