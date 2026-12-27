import Foundation
import Testing
@testable import TarotCore

struct MoonPhaseTests {
  // MARK: Internal

  @Test
  func `the eight phases run in order from new moon to waning crescent`() {
    #expect(MoonPhase.allCases == [
      .newMoon, .waxingCrescent, .firstQuarter, .waxingGibbous,
      .fullMoon, .waningGibbous, .lastQuarter, .waningCrescent,
    ])
  }

  @Test(arguments: [
    (MoonPhase.newMoon, "newMoon", "moonphase.new.moon"),
    (.waxingCrescent, "waxingCrescent", "moonphase.waxing.crescent"),
    (.firstQuarter, "firstQuarter", "moonphase.first.quarter"),
    (.waxingGibbous, "waxingGibbous", "moonphase.waxing.gibbous"),
    (.fullMoon, "fullMoon", "moonphase.full.moon"),
    (.waningGibbous, "waningGibbous", "moonphase.waning.gibbous"),
    (.lastQuarter, "lastQuarter", "moonphase.last.quarter"),
    (.waningCrescent, "waningCrescent", "moonphase.waning.crescent"),
  ])
  func `each phase has a stable identifier and an SF Symbol`(
    phase: MoonPhase,
    identifier: String,
    symbolName: String,
  ) {
    #expect(phase.rawValue == identifier)
    #expect(MoonPhase(rawValue: identifier) == phase)
    #expect(phase.symbolName == symbolName)
  }

  @Test(arguments: Almanac.phases)
  func `the almanac's phase is named on its UTC day or the day either side`(row: AlmanacPhase) throws {
    let instant = try row.instant()
    let days = [-1, 0, 1].map { instant.addingTimeInterval(Double($0) * Self.day) }
    #expect(days.contains { MoonPhase.on($0, in: .utc) == row.phase })
  }

  @Test(arguments: Almanac.phases.filter(\.isClearOfMidnight))
  func `away from midnight, the almanac's phase is named on exactly its UTC day`(row: AlmanacPhase) throws {
    let instant = try row.instant()
    #expect(MoonPhase.on(instant, in: .utc) == row.phase)
    #expect(MoonPhase.on(instant.addingTimeInterval(-Self.day), in: .utc) != row.phase)
    #expect(MoonPhase.on(instant.addingTimeInterval(Self.day), in: .utc) != row.phase)
  }

  @Test(arguments: Almanac.phases)
  func `the computed phase angle at the almanac's instant is within the stated tolerance`(row: AlmanacPhase) throws {
    let angle = try MoonPhase.elongation(at: row.instant())
    let target = try Double(#require(MoonPhase.principal.firstIndex(of: row.phase))) * 90
    let error = (angle - target + 540).truncatingRemainder(dividingBy: 360) - 180
    #expect(abs(error) <= Self.toleranceDegrees, "off by \(error / Self.degreesPerDay * 24) hours")
  }

  /// The almanac cannot catch a slip in a constant that moves a phase by
  /// minutes, less than the model's own error. These angles were worked in
  /// Python, not with this code, from the formula `elongation(at:)` documents:
  /// Meeus, *Astronomical Algorithms*, 2nd ed., eq. 47.2 to 47.4 to their
  /// linear terms, and the three periodic terms.
  @Test(arguments: [
    (2000, 1, 1, 12, 303.642257268),
    (1992, 4, 12, 0, 111.464324940),
    (2045, 7, 1, 0, 198.346225342),
  ])
  func `the phase angle is the documented formula's`(
    year: Int,
    month: Int,
    day: Int,
    hour: Int,
    expected: Double,
  ) throws {
    let instant = try AlmanacPhase(year, month, day, hour, 0, .newMoon).instant()
    #expect(abs(MoonPhase.elongation(at: instant) - expected) < 1e-6)
  }

  /// Hour by hour through a lunation, so the angle passes from the last
  /// degree of one turn to the first of the next.
  @Test
  func `the phase angle runs from 0 up to but not including 360`() throws {
    let start = try AlmanacPhase(2024, 1, 1, 0, 0, .newMoon).instant()
    let angles = (0 ..< 30 * 24).map { MoonPhase.elongation(at: start.addingTimeInterval(Double($0) * 3600)) }
    #expect(angles.allSatisfy { $0 >= 0 && $0 < 360 })
    #expect(angles.contains { $0 < 1 })
    #expect(angles.contains { $0 > 359 })
  }

  @Test(arguments: Almanac.halfwayDays)
  func `halfway between two almanac phases, the phase between them is named`(
    earlier: AlmanacPhase,
    later: AlmanacPhase,
  ) throws {
    let expected = try MoonPhase.allCases[#require(MoonPhase.allCases.firstIndex(of: earlier.phase)) + 1]
    let start = try earlier.instant()
    let halfway = try start.addingTimeInterval(later.instant().timeIntervalSince(start) / 2)
    #expect(MoonPhase.on(halfway, in: .utc) == expected)
  }

  @Test
  func `any moment of a day names that day's phase`() throws {
    let midnight = try AlmanacPhase(2024, 1, 25, 0, 0, .fullMoon).instant()
    #expect(MoonPhase.on(midnight, in: .utc) == .fullMoon)
    #expect(MoonPhase.on(midnight.addingTimeInterval(Self.day - 1), in: .utc) == .fullMoon)
    #expect(MoonPhase.on(midnight.addingTimeInterval(Self.day), in: .utc) == .waningGibbous)
  }

  @Test
  func `the day is the calendar's local day`() throws {
    // USNO: full moon 2024-01-25 17:54 UT, which is 2024-01-26 06:54 at
    // UTC+13. At 05:00 UT on the 25th it is already 18:00 on the 25th at
    // UTC+13, a local day that ends before the full moon.
    var farEast = Calendar(identifier: .gregorian)
    farEast.timeZone = try #require(TimeZone(secondsFromGMT: 13 * 3600))
    let moment = try AlmanacPhase(2024, 1, 25, 5, 0, .fullMoon).instant()
    #expect(MoonPhase.on(moment, in: .utc) == .fullMoon)
    #expect(MoonPhase.on(moment, in: farEast) == .waxingGibbous)
    #expect(MoonPhase.on(moment.addingTimeInterval(Self.day), in: farEast) == .fullMoon)
  }

  @Test(arguments: Almanac.clockChangeDays)
  func `a phase on a day the clocks change is named on that local day`(row: AlmanacPhase) throws {
    var newYork = Calendar(identifier: .gregorian)
    newYork.timeZone = try #require(TimeZone(identifier: "America/New_York"))
    let instant = try row.instant()
    let dayLength = try #require(newYork.dateInterval(of: .day, for: instant)).duration
    #expect(dayLength != Self.day, "not a clock-change day in New York")
    #expect(MoonPhase.on(instant, in: newYork) == row.phase)
    #expect(MoonPhase.on(instant.addingTimeInterval(-Self.day), in: newYork) != row.phase)
    #expect(MoonPhase.on(instant.addingTimeInterval(Self.day), in: newYork) != row.phase)
  }

  // MARK: Private

  private static let day: TimeInterval = 86400

  /// The moon's mean daily gain in elongation on the sun: 360 degrees a
  /// synodic month of 29.530588853 days.
  private static let degreesPerDay = 360 / 29.530588853

  /// Two hours of elongation. Against every USNO phase from 1995 to 2045
  /// (2,524 of them) the worst error measured was 1.12 hours; the
  /// requirement is one day.
  private static let toleranceDegrees = degreesPerDay * 2 / 24
}
