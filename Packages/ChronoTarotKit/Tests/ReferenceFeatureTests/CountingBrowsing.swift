import DeckLibrary
import Foundation
import TarotCore
import TestSupport
@testable import ReferenceFeature

/// Browsing that counts the requests for the active deck, and passes them to
/// a library.
actor CountingBrowsing: DeckBrowsing {
  // MARK: Lifecycle

  init(library: DeckLibrary) {
    self.library = library
  }

  // MARK: Internal

  /// How many times the active deck was asked for.
  private(set) var requests = 0

  func activeDeck() async throws(DeckLibraryError) -> ResolvedDeck {
    requests += 1
    return try await library.activeDeck()
  }

  func images(inDeck id: String) async throws(DeckLibraryError) -> DeckImages {
    try await library.images(inDeck: id)
  }

  // MARK: Private

  private let library: DeckLibrary
}
