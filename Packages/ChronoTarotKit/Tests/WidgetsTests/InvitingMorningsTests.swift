import Foundation
import Journal
import Testing
import TestSupport
@testable import Widgets

/// The mornings the Smart Stack may bring the widget forward on: from 6:00
/// to 10:00, on days with no card (docs/adr/0033).
struct InvitingMorningsTests {
  // MARK: Internal

  @Test
  func `before the draw this morning and the six after it invite`() throws {
    let mornings = try Self.mornings(from: "2026-12-24T07:00:00-05:00", holding: [])
    #expect(mornings.count == 7)
    #expect(try mornings.first == Self.morning("2026-12-24T06:00:00-05:00", "2026-12-24T10:00:00-05:00"))
    #expect(try mornings.last == Self.morning("2026-12-30T06:00:00-05:00", "2026-12-30T10:00:00-05:00"))
  }

  @Test
  func `once today's card is drawn, or the morning has passed, the next is tomorrow's`() throws {
    let tomorrow = try Self.morning("2026-12-25T06:00:00-05:00", "2026-12-25T10:00:00-05:00")
    let drawn = try JournalEntry.fixture(
      drawnAt: Zones.date("2026-12-24T06:30:00-05:00"),
      timeZoneID: Zones.newYork,
      kind: .daily,
    )
    #expect(try Self.mornings(from: "2026-12-24T07:00:00-05:00", holding: [drawn]).first == tomorrow)
    #expect(try Self.mornings(from: "2026-12-24T10:00:00-05:00", holding: []).first == tomorrow)
  }

  /// Clocks go forward in New York at 02:00 on 8 March 2026.
  @Test
  func `a morning is by the wearer's clock on a day of 23 hours`() throws {
    let mornings = try Self.mornings(from: "2026-03-07T12:00:00-05:00", holding: [])
    #expect(try mornings.first == Self.morning("2026-03-08T06:00:00-04:00", "2026-03-08T10:00:00-04:00"))
  }

  // MARK: Private

  private static func morning(_ start: String, _ end: String) throws -> DateInterval {
    try DateInterval(start: Zones.date(start), end: Zones.date(end))
  }

  private static func mornings(from now: String, holding entries: [JournalEntry]) throws -> [DateInterval] {
    let journal = StubJournal(entries)
    return try CardOfTheDayTimeline(calendar: Zones.calendar(in: Zones.newYork), dailyCards: journal.dailyCards)
      .invitingMornings(from: Zones.date(now))
  }
}
