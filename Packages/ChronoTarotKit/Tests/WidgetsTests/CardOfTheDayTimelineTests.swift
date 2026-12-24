import Foundation
import Testing
import WidgetKit
@testable import Widgets

/// The card-of-the-day widget's timeline, on stub data: until #54 saves a
/// daily card, every entry invites the wearer to draw (FR-DAY-3), and the
/// timeline asks to be reloaded at the next local midnight, when the card of
/// the day changes (FR-DAY-2). The calendar and every date are fixed (QE-7).
struct CardOfTheDayTimelineTests {
  // MARK: Internal

  @Test
  func `the widget's kind is the fixed name its timeline is reloaded by`() {
    #expect(CardOfTheDayTimeline.kind == "CardOfTheDay")
  }

  @Test
  func `an entry is dated the moment it is asked for, and invites the wearer to draw`() throws {
    let now = try Self.date(Moment(2026, 12, 15, hour: 15, minute: 30))
    let entry = CardOfTheDayTimeline(calendar: Self.calendar).entry(at: now)
    #expect(entry == CardOfTheDayEntry(date: now, content: .invitation))
  }

  @Test
  func `the timeline is one invitation now, reloaded at the next local midnight`() throws {
    let now = try Self.date(Moment(2026, 12, 15, hour: 15, minute: 30))
    let timeline = CardOfTheDayTimeline(calendar: Self.calendar).timeline(at: now)
    #expect(timeline.entries == [CardOfTheDayEntry(date: now, content: .invitation)])
    #expect(try timeline.policy == .after(Self.date(Moment(2026, 12, 16))))
  }

  @Test(arguments: [
    // An ordinary day, a minute before and at its midnight.
    (Moment(2026, 12, 15, hour: 23, minute: 59), Moment(2026, 12, 16)),
    (Moment(2026, 12, 15), Moment(2026, 12, 16)),
    // The day the clocks go forward, 23 hours long, and the day they go
    // back, 25 hours long, late and early.
    (Moment(2026, 3, 8, hour: 23, minute: 30), Moment(2026, 3, 9)),
    (Moment(2026, 11, 1, hour: 0, minute: 10), Moment(2026, 11, 2)),
    (Moment(2026, 11, 1, hour: 23, minute: 50), Moment(2026, 11, 2)),
    // The last day of a year.
    (Moment(2026, 12, 31, hour: 12, minute: 0), Moment(2027, 1, 1)),
  ])
  func `the reload is the start of the next local day, however long today is`(
    now: Moment,
    midnight: Moment,
  ) throws {
    let timeline = CardOfTheDayTimeline(calendar: Self.calendar)
    #expect(try timeline.nextDay(after: Self.date(now)) == Self.date(midnight))
  }

  @Test
  func `the reload follows the calendar's time zone`() throws {
    var tokyo = Calendar(identifier: .gregorian)
    tokyo.timeZone = try #require(TimeZone(identifier: "Asia/Tokyo"))
    let now = try Self.date(Moment(2026, 12, 15, hour: 15, minute: 30))
    // 15:30 in Los Angeles is 08:30 the next morning in Tokyo.
    let midnight = try Moment(2026, 12, 17).date(in: tokyo)
    #expect(CardOfTheDayTimeline(calendar: tokyo).nextDay(after: now) == midnight)
  }

  // MARK: Private

  /// A Gregorian calendar in a zone that changes its clocks, so a test can
  /// stand on a 23- or a 25-hour day.
  private static let calendar: Calendar = {
    var losAngeles = Calendar(identifier: .gregorian)
    losAngeles.timeZone = TimeZone(identifier: "America/Los_Angeles") ?? losAngeles.timeZone
    return losAngeles
  }()

  private static func date(_ moment: Moment) throws -> Date {
    try moment.date(in: calendar)
  }
}
