import DeckLibrary
import Foundation
import TarotCore
import TestSupport
@testable import ReferenceFeature

/// A source whose first read fails, and whose later reads serve the fixture
/// deck: a deck that a Retry recovers.
actor FailFirstDeckSource: DeckSource {
  // MARK: Lifecycle

  init() throws(DeckLibraryError) {
    self.inner = try FixtureDeckSource.fixtures("fixture-deck")
  }

  // MARK: Internal

  /// How many times the packs were read.
  private(set) var reads = 0

  func packs() throws(DeckLibraryError) -> [DeckPack] {
    reads += 1
    guard reads > 1 else {
      throw .noFreeDeck
    }

    return inner.packs()
  }

  // MARK: Private

  private let inner: FixtureDeckSource
}
