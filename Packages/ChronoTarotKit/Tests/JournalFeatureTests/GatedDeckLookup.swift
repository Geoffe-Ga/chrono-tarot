import DeckLibrary
import Foundation
import TarotCore

/// A deck lookup that holds its answer to `deck(id:)` until the test
/// releases it, then answers from a library, so a test can close or replace
/// entry detail while its art is still being found.
actor GatedDeckLookup: DeckLookup {
  // MARK: Lifecycle

  init(library: DeckLibrary) {
    self.library = library
  }

  // MARK: Internal

  /// Whether a request for a deck is being held.
  var isHeld: Bool {
    gate != nil
  }

  func deck(id: String) async throws(DeckLibraryError) -> ResolvedDeck {
    await withCheckedContinuation { gate = $0 }
    return try await library.deck(id: id)
  }

  func images(inDeck id: String) async throws(DeckLibraryError) -> DeckImages {
    try await library.images(inDeck: id)
  }

  func imageURL(
    _ image: CardImage,
    at position: CardPosition,
    inDeck id: String,
  ) async throws(DeckLibraryError) -> URL {
    try await library.imageURL(image, at: position, inDeck: id)
  }

  /// Lets the held request answer.
  func release() {
    gate?.resume()
    gate = nil
  }

  // MARK: Private

  private let library: DeckLibrary
  private var gate: CheckedContinuation<Void, Never>?
}
