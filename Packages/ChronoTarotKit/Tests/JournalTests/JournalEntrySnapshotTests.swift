import Foundation
import TarotCore
import Testing
@testable import Journal

/// What a saved entry says about itself: its zone, its moon phase and, for a
/// card of the day, when it is today's.
struct JournalEntrySnapshotTests {
  // MARK: Internal

  /// USNO: full moon 2026-12-24 01:28 UT, which is the evening of the 23rd
  /// in New York. A card drawn there at noon on the 23rd was drawn on the
  /// day of the full moon, though the wearer reads it in Paris, where that
  /// day was the 24th.
  @Test
  func `a card of the day is stamped with the phase of its day where it was drawn`() throws {
    let noon = try Date("2026-12-23T12:00:00-05:00", strategy: .iso8601)
    let paris = try Self.calendar(in: "Europe/Paris")
    #expect(Self.entry(drawnAt: noon, zone: "America/New_York", kind: .daily).moonPhase(in: paris) == .fullMoon)
    #expect(Self.entry(drawnAt: noon, zone: "Europe/Paris", kind: .daily).moonPhase(in: paris) == .waxingGibbous)
  }

  @Test
  func `an ordinary draw carries no stamp`() throws {
    let entry = Self.entry(drawnAt: Date(timeIntervalSince1970: 0), zone: "GMT", kind: .ordinary)
    #expect(try entry.moonPhase(in: Self.calendar(in: "GMT")) == nil)
  }

  @Test
  func `a zone this version does not know is read as the wearer's`() throws {
    let tokyo = try Self.calendar(in: "Asia/Tokyo")
    let unknown = Self.entry(drawnAt: Date(timeIntervalSince1970: 0), zone: "Mars/Olympus", kind: .daily)
    #expect(unknown.drawnZone(orIn: tokyo) == tokyo.timeZone)
    #expect(unknown.dailyPeriod(in: tokyo).start == Date(timeIntervalSince1970: -9 * 3600))
    let known = Self.entry(drawnAt: Date(timeIntervalSince1970: 0), zone: "GMT", kind: .daily)
    #expect(known.drawnZone(orIn: tokyo).secondsFromGMT() == 0)
    #expect(known.dailyPeriod(in: tokyo).end == Date(timeIntervalSince1970: 86400))
  }

  /// Draw's service and the widget both choose with this (docs/adr/0032).
  @Test
  func `today's card is the newest daily one whose day has not ended`() throws {
    let noon = try Date("2026-12-24T12:00:00Z", strategy: .iso8601)
    let calendar = try Self.calendar(in: "GMT")
    let yesterday = Self.entry(drawnAt: noon.addingTimeInterval(-86400), zone: "GMT", kind: .daily)
    let first = Self.entry(drawnAt: noon.addingTimeInterval(-7200), zone: "GMT", kind: .daily)
    let second = Self.entry(drawnAt: noon.addingTimeInterval(-3600), zone: "GMT", kind: .daily)
    let ordinary = Self.entry(drawnAt: noon, zone: "GMT", kind: .ordinary)
    #expect([yesterday, first, second, ordinary].cardOfTheDay(at: noon, in: calendar) == second)
    #expect([yesterday, ordinary].cardOfTheDay(at: noon, in: calendar) == nil)
  }

  // MARK: Private

  private static func calendar(in zone: String) throws -> Calendar {
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = try #require(TimeZone(identifier: zone))
    return gregorian
  }

  private static func entry(drawnAt: Date, zone: String, kind: JournalEntry.Kind) -> JournalEntry {
    JournalEntry(
      id: Entries.id(1),
      position: CardPosition.allCases[0],
      orientation: .upright,
      drawnAt: drawnAt,
      timeZoneID: zone,
      deckID: "fixture-deck",
      deckName: "Fixture Deck",
      cardTitle: "The Fool",
      meaning: "A beginning.",
      kind: kind,
      note: nil,
    )
  }
}
