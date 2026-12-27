/// What the Decks list reads and changes in the deck library: the catalog,
/// which deck is active (FR-DECK-1, FR-DECK-2, docs/adr/0030), and what a
/// deck shows before it is bought (FR-DECK-3, docs/adr/0035).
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

  /// What the deck with identifier `id` shows anyone, owned or not: its
  /// preview cards and no other.
  ///
  /// - Throws: ``DeckLibraryError/deckNotFound(_:)`` if no pack has it, or
  ///   why the packs could not be loaded.
  func preview(ofDeck id: String) async throws(DeckLibraryError) -> DeckPreview

  /// Makes the deck with identifier `id` the active one, from now on and
  /// after a relaunch.
  ///
  /// - Throws: ``DeckLibraryError/deckNotOwned(_:)`` if the wearer does not
  ///   own it (IAP-8), ``DeckLibraryError/deckNotFound(_:)`` if no pack has
  ///   it, or why the packs could not be loaded. Nothing changes then.
  func choose(deck id: String) async throws(DeckLibraryError)
}
