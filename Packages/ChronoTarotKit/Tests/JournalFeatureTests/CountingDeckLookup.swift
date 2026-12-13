import DeckLibrary
import Foundation
import TarotCore

/// A deck lookup that counts each request by deck id, and passes it to a
/// library, so a test can tell how often the Journal asks for a deck.
actor CountingDeckLookup: DeckLookup {
  // MARK: Lifecycle

  init(library: DeckLibrary) {
    self.library = library
  }

  // MARK: Internal

  /// How many times each deck was asked for, by id.
  private(set) var deckRequests: [String: Int] = [:]

  /// How many times each deck's images were asked for, by id.
  private(set) var imageRequests: [String: Int] = [:]

  /// How many single images were asked for.
  private(set) var imageURLRequests = 0

  func deck(id: String) async throws(DeckLibraryError) -> ResolvedDeck {
    deckRequests[id, default: 0] += 1
    return try await library.deck(id: id)
  }

  func images(inDeck id: String) async throws(DeckLibraryError) -> DeckImages {
    imageRequests[id, default: 0] += 1
    return try await library.images(inDeck: id)
  }

  func imageURL(
    _ image: CardImage,
    at position: CardPosition,
    inDeck id: String,
  ) async throws(DeckLibraryError) -> URL {
    imageURLRequests += 1
    return try await library.imageURL(image, at: position, inDeck: id)
  }

  // MARK: Private

  private let library: DeckLibrary
}
