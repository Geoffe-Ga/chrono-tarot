public import Foundation
public import TarotCore

/// What a feature that shows saved draws reads from the deck library: any
/// deck by its id, and where its images are (docs/adr/0025).
///
/// A journal entry names the deck it was drawn from, which need not be the
/// active deck, so this looks decks up by id. It reads and never writes: it
/// has no draw, no journal and no active deck. The Journal's rows read each
/// deck's thumbnails through it, and entry detail reads a card's art and the
/// deck's colours through the same protocol (#39). ``DeckLibrary``
/// conforms, and the composition root hands its one library to the Journal
/// (ARCH-5).
public protocol DeckLookup: Sendable {
  /// The deck with identifier `id`: its manifest carries its name, theme
  /// and aspect ratio.
  ///
  /// - Throws: ``DeckLibraryError/deckNotFound(_:)`` if no pack has it, or
  ///   why the packs could not be loaded.
  func deck(id: String) async throws(DeckLibraryError) -> ResolvedDeck

  /// Where the images of the deck with identifier `id` are, so a list can
  /// find every row's thumbnail with one trip to the library per deck: its
  /// preview cards' alone if the wearer does not own it now (IAP-8).
  ///
  /// - Throws: ``DeckLibraryError/deckNotFound(_:)`` if no pack has the
  ///   deck, or why the packs could not be loaded.
  func images(inDeck id: String) async throws(DeckLibraryError) -> DeckImages

  /// The file of one card's image or thumbnail in the deck with identifier
  /// `id`.
  ///
  /// - Throws: ``DeckLibraryError/deckNotOwned(_:)`` if the wearer does not
  ///   own the deck now and the card is not one of its preview cards (IAP-8),
  ///   ``DeckLibraryError/deckNotFound(_:)`` if no pack has the deck, or why
  ///   the packs could not be loaded.
  func imageURL(
    _ image: CardImage,
    at position: CardPosition,
    inDeck id: String,
  ) async throws(DeckLibraryError) -> URL
}
