public import TarotCore

/// What a feature that only shows decks reads from the deck library: the
/// active deck and where its images are (docs/adr/0021).
///
/// It reads and never writes. It has no draw and no journal, so a feature
/// that holds one can show every card without being able to record a
/// reading (FR-REF-7). ``DeckLibrary`` conforms, and the composition root
/// hands its one library to every feature that browses (ARCH-5).
public protocol DeckBrowsing: Sendable {
  /// The deck the app shows and draws from.
  ///
  /// - Throws: why there is none: no free deck, or why the packs could not
  ///   be loaded.
  func activeDeck() async throws(DeckLibraryError) -> ResolvedDeck

  /// Where the images of the deck with identifier `id` are.
  ///
  /// - Throws: ``DeckLibraryError/deckNotFound(_:)`` if no pack has the
  ///   deck, or why the packs could not be loaded.
  func images(inDeck id: String) async throws(DeckLibraryError) -> DeckImages
}
