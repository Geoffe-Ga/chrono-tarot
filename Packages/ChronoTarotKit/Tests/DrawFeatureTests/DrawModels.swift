import DeckLibrary
import DrawService
import Foundation
import Journal
import TestSupport
@testable import DrawFeature

/// Draw models over the real draw service, seeded with 7, stamped with a
/// fixed `now`, and on a clock that answers at once, for the tests of the
/// model and its screens.
@MainActor
enum DrawModels {
  /// The instant every draw is stamped with.
  nonisolated static let now = Date(timeIntervalSince1970: 1_800_000_000)

  /// A model that draws from the 78-card fixture pack, saves to `journal`,
  /// announces into `log`, and waits out the reveal on `clock`.
  static func fixture(
    journal: any JournalStore = InMemoryJournalStore(),
    log: AnnouncementLog = AnnouncementLog(),
    clock: any Clock<Duration> = ImmediateClock(),
  ) throws -> DrawModel {
    try over(FixtureDeckSource.fixtures("fixture-deck"), journal: journal, log: log, clock: clock)
  }

  /// A model whose decks come from `source`, which saves to `journal`,
  /// announces into `log`, and waits out the reveal on `clock`.
  static func over(
    _ source: any DeckSource,
    journal: any JournalStore = InMemoryJournalStore(),
    log: AnnouncementLog = AnnouncementLog(),
    clock: any Clock<Duration> = ImmediateClock(),
  ) -> DrawModel {
    DrawModel(service: service(over: source, journal: journal), clock: clock, announce: log.record)
  }

  /// The real draw service over `source` and `journal`, seeded with 7.
  static func service(
    over source: any DeckSource,
    journal: any JournalStore = InMemoryJournalStore(),
  ) -> LibraryDrawService {
    LibraryDrawService(
      library: DeckLibrary(source: source),
      journal: journal,
      generator: SeededGenerator(seed: 7),
    ) { now }
  }

  /// A model with no deck to draw from: the source holds no pack.
  static func failing(
    journal: any JournalStore = InMemoryJournalStore(),
    log: AnnouncementLog = AnnouncementLog(),
  ) -> DrawModel {
    over(FixtureDeckSource(packs: []), journal: journal, log: log)
  }
}
