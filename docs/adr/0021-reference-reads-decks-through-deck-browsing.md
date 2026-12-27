# ADR-0021: Reference reads decks through DeckLibrary's read-only DeckBrowsing protocol

| | |
| --- | --- |
| **Status** | Accepted; the owner may revise it. Extended by ADR-0035, which adds the decks the wearer does not own |
| **Date** | 2026-12-11 |
| **Decided by** | The implementer of #32, recorded for the owner |

## Context

Issue #32 builds the Reference area: the active deck's groups, a group's cards, and a card's detail (FR-REF-1 to FR-REF-3). Reference has to read the same deck that Draw draws from, without being able to record a reading (FR-REF-7).

Three facts constrain how it does that.

1. **Features import only service protocols.** Section 9.2 lets a feature import `TarotCore`, `DesignSystem` and service protocols, and ARCH-2 says features depend on protocols. `Package.swift` lists each feature's service edges in its `services` table, and `ReferenceFeature` had none. `DeckLibrary` is a concrete actor.
2. **Draw's protocol writes.** `CardDrawing` (DrawService) offers `activeDeck()`, but also `draw()`, which saves to the journal. Handing Reference a `CardDrawing` would give it a path that writes.
3. **"Active deck" had two homes.** Section 9.2 makes `DeckLibrary` the owner of "the active deck", but the library had no such API. The only definition was `LibraryDrawService.activeDeck()`, which returned the library's default deck. A second copy for Reference would leave deck selection (#43) two places to change.

## Decision

- `DeckLibrary` defines a `DeckBrowsing` protocol with two reads: `activeDeck()` and `images(inDeck:)`, which returns a `DeckImages` value that finds any card's image or thumbnail without another trip to the library. `DeckLibrary` conforms. The protocol has no draw and no journal.
- `DeckLibrary.activeDeck()` is the one definition of the active deck. It is the default deck until deck selection arrives (#43). `LibraryDrawService.activeDeck()` now reads it too.
- `Package.swift` gives `ReferenceFeature` one service edge, `["DeckLibrary"]`. `ReferenceModel` takes only `any DeckBrowsing`.
- The composition root builds one `DeckLibrary` and hands it to both the draw service and Reference, so every pack is still read once per launch (section 2.3).

## Options considered

- **`DeckBrowsing` in DeckLibrary (chosen).** It follows ADR-0012: the service's module owns its protocol. The code lands in `DeckLibrary`, which the coverage gate holds to 95%. There is one definition of "active", and the real library over fixture packs is the test double.
- **A protocol owned by ReferenceFeature, with an adapter in AppShell.** It needs no new edge. But the adapter's logic, the error mapping and the choice of deck, would sit in AppShell, which the coverage gate does not measure, and "active" would be defined twice.
- **Reference reads through DrawService's `CardDrawing`.** It needs no new protocol, but gives Reference a path that writes the journal, against FR-REF-7.

## Consequences

- The edge lets `ReferenceFeature` see DeckLibrary's concrete types too, such as `DeckLibrary` and `BundleDeckSource`, as the `Journal` edge does for JournalFeature (ADR-0012). Only the composition root builds them.
- FR-REF-7 is held by the module graph: `ReferenceFeature` cannot import `Journal` or `DrawService`. An AppShell test also checks that browsing Reference leaves the journal empty.
- Deck selection (#43) changes `DeckLibrary.activeDeck()` alone, and Draw and Reference follow.
- Later Reference work that needs another service, such as recents in `Settings` (#35), adds its own edge to the same `services` entry and its own ADR.
