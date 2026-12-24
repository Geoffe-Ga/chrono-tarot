import Foundation
import Testing
@testable import TarotCore

/// When a card of the day stops being today's card (FR-DAY-2, ADR-0032):
/// every date and zone is fixed (QE-7).
struct DailyCardPeriodTests {
  // MARK: Internal

  /// One reading of the clock: when and where, and whether the card drawn
  /// is still today's.
  struct Reading: CustomTestStringConvertible {
    let when: String
    let zone: String
    let isToday: Bool

    var testDescription: String {
      "\(when) read in \(zone)"
    }
  }

  @Test(arguments: [
    Reading(when: "2026-12-24T00:00:00-05:00", zone: "America/New_York", isToday: true),
    Reading(when: "2026-12-24T23:59:59-05:00", zone: "America/New_York", isToday: true),
    Reading(when: "2026-12-25T00:00:00-05:00", zone: "America/New_York", isToday: false),
  ])
  func `at home, a card is today's from midnight to midnight`(reading: Reading) throws {
    try Self.expect(reading, ofCardDrawn: "2026-12-24T21:00:00-05:00", in: "America/New_York")
  }

  /// The issue's example. In Paris it is already the 25th, but the card's
  /// day has not ended: the change of zone alone never replaces the card.
  /// Once the 24th has ended in New York, the wearer has the 25th's.
  @Test(arguments: [
    Reading(when: "2026-12-25T03:05:00+01:00", zone: "Europe/Paris", isToday: true),
    Reading(when: "2026-12-25T05:59:59+01:00", zone: "Europe/Paris", isToday: true),
    Reading(when: "2026-12-25T06:00:00+01:00", zone: "Europe/Paris", isToday: false),
    Reading(when: "2026-12-25T10:30:00+01:00", zone: "Europe/Paris", isToday: false),
  ])
  func `flown east, a card lasts until its day ends where it was drawn`(reading: Reading) throws {
    try Self.expect(reading, ofCardDrawn: "2026-12-24T21:00:00-05:00", in: "America/New_York")
  }

  /// Drawn in Paris on the 25th, then flown to New York, where it is the
  /// 24th again. The card stays through the wearer's whole 25th.
  @Test(arguments: [
    Reading(when: "2026-12-24T21:00:00-05:00", zone: "America/New_York", isToday: true),
    Reading(when: "2026-12-25T00:00:00-05:00", zone: "America/New_York", isToday: true),
    Reading(when: "2026-12-25T23:59:59-05:00", zone: "America/New_York", isToday: true),
    Reading(when: "2026-12-26T00:00:00-05:00", zone: "America/New_York", isToday: false),
  ])
  func `flown west, a card lasts until the wearer's date passes its own`(reading: Reading) throws {
    try Self.expect(reading, ofCardDrawn: "2026-12-25T01:00:00+01:00", in: "Europe/Paris")
  }

  /// Across the date line, both ways, with the widest gap there is.
  @Test
  func `across the date line, a card keeps its own date`() throws {
    let west = Reading(when: "2026-12-25T23:59:59-11:00", zone: "Pacific/Pago_Pago", isToday: true)
    try Self.expect(west, ofCardDrawn: "2026-12-25T08:00:00+14:00", in: "Pacific/Kiritimati")
    let after = Reading(when: "2026-12-26T00:00:00-11:00", zone: "Pacific/Pago_Pago", isToday: false)
    try Self.expect(after, ofCardDrawn: "2026-12-25T08:00:00+14:00", in: "Pacific/Kiritimati")
    let east = Reading(when: "2026-12-26T00:59:59+14:00", zone: "Pacific/Kiritimati", isToday: true)
    try Self.expect(east, ofCardDrawn: "2026-12-24T09:00:00-11:00", in: "Pacific/Pago_Pago")
    let ended = Reading(when: "2026-12-26T01:00:00+14:00", zone: "Pacific/Kiritimati", isToday: false)
    try Self.expect(ended, ofCardDrawn: "2026-12-24T09:00:00-11:00", in: "Pacific/Pago_Pago")
  }

  /// The day clocks go back is 25 hours long and the day they go forward
  /// 23. In Santiago they go forward at midnight, so the 6th starts at 01:00.
  @Test(arguments: [
    ("America/New_York", "2026-11-01T00:30:00-04:00", "2026-11-01T23:59:59-05:00"),
    ("America/New_York", "2026-03-08T00:30:00-05:00", "2026-03-08T23:59:59-04:00"),
    ("America/Santiago", "2026-09-05T12:00:00-04:00", "2026-09-05T23:59:59-04:00"),
    ("America/Santiago", "2026-09-06T12:00:00-03:00", "2026-09-06T23:59:59-03:00"),
  ])
  func `when clocks change, a card lasts to the end of its date and no longer`(
    zone: String,
    drawn: String,
    last: String,
  ) throws {
    let period = try Self.period(drawn: drawn, in: zone, readIn: zone)
    let end = try Self.instant(last)
    #expect(period.contains(end))
    #expect(!period.contains(end.addingTimeInterval(1)))
  }

  /// A watch whose clock ran ahead and was set right. A card dated after
  /// today is not today's, so a wrong clock never locks the wearer out; and
  /// one drawn just before the clock was set back an hour still is.
  @Test(arguments: [
    Reading(when: "2026-12-24T23:59:59-05:00", zone: "America/New_York", isToday: false),
    Reading(when: "2026-12-26T12:00:00-05:00", zone: "America/New_York", isToday: false),
    Reading(when: "2026-12-27T00:00:00-05:00", zone: "America/New_York", isToday: true),
    Reading(when: "2026-12-27T08:00:00-05:00", zone: "America/New_York", isToday: true),
  ])
  func `with the clock set back, a card is today's only from the start of its own date`(reading: Reading) throws {
    try Self.expect(reading, ofCardDrawn: "2026-12-27T09:00:00-05:00", in: "America/New_York")
  }

  /// The same date starts earlier in Paris than in New York. With the clock
  /// set back to 02:00 there, it is the card's own date, so it is today's.
  @Test
  func `with the clock set back in another zone, the card is today's on its own date there`() throws {
    let night = Reading(when: "2026-12-24T02:00:00+01:00", zone: "Europe/Paris", isToday: true)
    try Self.expect(night, ofCardDrawn: "2026-12-24T09:00:00-05:00", in: "America/New_York")
    let eve = Reading(when: "2026-12-23T23:59:59+01:00", zone: "Europe/Paris", isToday: false)
    try Self.expect(eve, ofCardDrawn: "2026-12-24T09:00:00-05:00", in: "America/New_York")
  }

  /// The service reads only the entries drawn within `reach` of now, so no
  /// period may stretch further from its draw, whatever the two zones.
  @Test(arguments: ["2026-12-25T00:00:00Z", "2026-03-08T12:00:00Z", "2026-11-01T05:59:59Z", "2026-12-24T10:00:00Z"])
  func `no period reaches further from its draw than the journal is read`(drawn: String) throws {
    let zones = ["Pacific/Kiritimati", "Etc/GMT+12", "America/New_York", "Europe/Paris", "Asia/Kolkata"]
    let instant = try Self.instant(drawn)
    for here in zones {
      for there in zones {
        let period = try Self.period(drawn: drawn, in: here, readIn: there)
        #expect(period.contains(instant), "\(here), \(there)")
        #expect(instant.timeIntervalSince(period.start) < DailyCardPeriod.reach)
        #expect(period.end.timeIntervalSince(instant) < DailyCardPeriod.reach)
      }
    }
  }

  @Test
  func `the journal is read for draws within reach of now, on either side`() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    let dates = DailyCardPeriod.draws(near: now)
    #expect(now.timeIntervalSince(dates.lowerBound) == DailyCardPeriod.reach)
    #expect(dates.upperBound.timeIntervalSince(now) == DailyCardPeriod.reach)
  }

  // MARK: Private

  private static func expect(_ reading: Reading, ofCardDrawn drawn: String, in zone: String) throws {
    let period = try period(drawn: drawn, in: zone, readIn: reading.zone)
    #expect(try period.contains(instant(reading.when)) == reading.isToday)
  }

  private static func period(drawn: String, in zone: String, readIn current: String) throws -> DailyCardPeriod {
    try DailyCardPeriod(
      drawnAt: instant(drawn),
      in: #require(TimeZone(identifier: zone)),
      readIn: #require(TimeZone(identifier: current)),
    )
  }

  /// The instant an ISO 8601 `text` names.
  private static func instant(_ text: String) throws -> Date {
    try Date(text, strategy: .iso8601)
  }
}
