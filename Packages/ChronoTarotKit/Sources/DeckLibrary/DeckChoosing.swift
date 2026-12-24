/// What the Decks list reads and changes in the deck library: the catalog,
/// and which deck is active (FR-DECK-1, FR-DECK-2, docs/adr/0030).
///
/// It has no draw and no journal. ``DeckLibrary`` conforms, and the
/// composition root hands its one library to DecksFeature (ARCH-5), so a deck
/// chosen there is the one Draw, Reference and the intents read next.
public protocol DeckChoosing: Sendable {
  /// Every deck the app has: the decks the wearer owns, then the others, each
  /// part in the source's order. One of them is active.
  ///
  /// - Throws: ``DeckLibraryError/noFreeDeck`` if no pack is free, or why the
  ///   packs could not be loaded.
  func decks() async throws(DeckLibraryError) -> [CatalogDeck]

  /// Makes the deck with identifier `id` the active one, from now on and
  /// after a relaunch.
  ///
  /// - Throws: ``DeckLibraryError/deckNotOwned(_:)`` if the wearer does not
  ///   own it (IAP-8), ``DeckLibraryError/deckNotFound(_:)`` if no pack has
  ///   it, or why the packs could not be loaded. Nothing changes then.
  func choose(deck id: String) async throws(DeckLibraryError)
}
