import DeckLibrary
import DrawService
import Foundation
import Journal
import TestSupport
@testable import DrawFeature

/// Draw models over the real draw service, seeded with 7 and stamped with a
/// fixed `now`, for the tests of the model and its screen.
@MainActor
enum DrawModels {
  /// The instant every draw is stamped with.
  nonisolated static let now = Date(timeIntervalSince1970: 1_800_000_000)

  /// A model that draws from the 78-card fixture pack and saves to `journal`.
  static func fixture(journal: any JournalStore = InMemoryJournalStore()) throws -> DrawModel {
    try over(FixtureDeckSource.fixtures("fixture-deck"), journal: journal)
  }

  /// A model whose decks come from `source`, which saves to `journal`.
  static func over(_ source: any DeckSource, journal: any JournalStore = InMemoryJournalStore()) -> DrawModel {
    DrawModel(service: LibraryDrawService(
      library: DeckLibrary(source: source),
      journal: journal,
      generator: SeededGenerator(seed: 7),
    ) { now })
  }

  /// A model with no deck to draw from: the source holds no pack.
  static func failing(journal: any JournalStore = InMemoryJournalStore()) -> DrawModel {
    over(FixtureDeckSource(packs: []), journal: journal)
  }
}
