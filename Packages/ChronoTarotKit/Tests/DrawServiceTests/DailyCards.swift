import DeckLibrary
import Foundation
import Journal
import Settings
import TestSupport
@testable import DrawService

/// The dates, places and draw services the card of the day's tests share.
enum DailyCards {
  // MARK: Internal

  /// Where the wearer of these tests lives, and where they fly.
  static let newYork = calendar(in: "America/New_York")
  static let paris = calendar(in: "Europe/Paris")

  /// 21:00 on 24 December 2026 in New York, 03:00 on the 25th in Paris.
  static let evening = Date(timeIntervalSince1970: 1_798_164_000)

  /// The instant `text` names, in ISO 8601 with its offset.
  static func instant(_ text: String) throws -> Date {
    try Date(text, strategy: .iso8601)
  }

  /// The service over the 78-card fixture pack.
  static func service(
    journal: any JournalStore,
    settings: any SettingsStore = InMemorySettingsStore(),
  ) throws -> LibraryDrawService {
    try service(over: FixtureDeckSource.fixtures("fixture-deck"), journal: journal, settings: settings)
  }

  /// The service over `decks`. Its own `now` and zone, which stamp ordinary
  /// draws, are another day and place, so a daily card that took them would
  /// show it.
  static func service(
    over decks: any DeckSource,
    journal: any JournalStore,
    settings: any SettingsStore = InMemorySettingsStore(),
  ) -> LibraryDrawService {
    LibraryDrawService(
      library: DeckLibrary(source: decks),
      journal: journal,
      generator: SeededGenerator(seed: 7),
      settings: settings,
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
    )
  }

  /// Asks `service` for the card of the day, in a call the test can stop
  /// waiting for: a request ignores cancellation while it waits its turn, so
  /// a turn never freed would otherwise hang the run (#228).
  static func request(from service: LibraryDrawService, now: Date, calendar: Calendar) -> Call<DailyCard> {
    Call { try await service.drawCardOfTheDay(now: now, calendar: calendar) }
  }

  /// The card of the day `service` draws or finds, or why it has none.
  static func draw(from service: LibraryDrawService, now: Date, calendar: Calendar) async throws -> DailyCard {
    try await request(from: service, now: now, calendar: calendar).value("the card of the day is drawn")
  }

  // MARK: Private

  private static func calendar(in zone: String) -> Calendar {
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = TimeZone(identifier: zone) ?? .gmt
    return gregorian
  }
}
