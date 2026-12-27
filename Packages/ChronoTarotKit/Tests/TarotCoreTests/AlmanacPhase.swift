import Foundation
import Testing
@testable import TarotCore

// MARK: - AlmanacPhase

/// One principal phase as the almanac gives it, in UT to the minute.
struct AlmanacPhase: CustomTestStringConvertible {
  // MARK: Lifecycle

  init(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int, _ phase: MoonPhase) {
    self.year = year
    self.month = month
    self.day = day
    self.hour = hour
    self.minute = minute
    self.phase = phase
  }

  // MARK: Internal

  let year: Int
  let month: Int
  let day: Int
  let hour: Int
  let minute: Int
  let phase: MoonPhase

  var testDescription: String {
    "\(phase.rawValue) \(year)-\(month)-\(day) \(hour):\(minute) UT"
  }

  /// More than two hours from either UTC midnight, so a model error inside
  /// the tolerance cannot move the phase to the next or previous day.
  var isClearOfMidnight: Bool {
    let minutes = hour * 60 + minute
    return minutes > 120 && minutes < 22 * 60
  }

  func instant() throws -> Date {
    let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
    return try #require(Calendar.utc.date(from: components))
  }
}

extension Calendar {
  /// The Gregorian calendar in UTC, the almanac's time scale to within a
  /// minute (UT1 and UTC differ by under a second).
  static let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
  }()
}
