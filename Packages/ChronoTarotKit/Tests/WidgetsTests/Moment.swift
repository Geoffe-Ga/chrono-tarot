import Foundation
import Testing

/// A wall-clock time on a calendar day, turned into a date by a test's calendar.
struct Moment: CustomTestStringConvertible {
  // MARK: Lifecycle

  init(_ year: Int, _ month: Int, _ day: Int, hour: Int = 0, minute: Int = 0) {
    self.components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
  }

  // MARK: Internal

  let components: DateComponents

  var testDescription: String {
    let day = [components.year, components.month, components.day].map { String($0 ?? 0) }.joined(separator: "-")
    let time = [components.hour, components.minute].map { String($0 ?? 0) }.joined(separator: ":")
    return "\(day) \(time)"
  }

  func date(in calendar: Calendar) throws -> Date {
    try #require(calendar.date(from: components), "\(testDescription) is not a date in \(calendar.timeZone)")
  }
}
