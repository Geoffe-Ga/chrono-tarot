import DeckLibrary
import TestSupport
@testable import DecksFeature

extension DecksModel {
  /// A model over `library` with nothing for sale, for the tests that are
  /// not about buying.
  convenience init(library: any DeckChoosing) {
    self.init(library: library, store: FreeDeckEntitlementProvider())
  }
}
