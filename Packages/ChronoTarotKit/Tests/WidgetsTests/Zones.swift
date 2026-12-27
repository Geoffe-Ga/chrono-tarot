import Foundation
import Testing

/// Gregorian calendars in named zones, for tests that fix where the wearer is.
enum Zones {
  static let newYork = "America/New_York"
  static let losAngeles = "America/Los_Angeles"
  static let paris = "Europe/Paris"

  static func calendar(in zone: String) throws -> Calendar {
    var gregorian = Calendar(identifier: .gregorian)
    gregorian.timeZone = try #require(TimeZone(identifier: zone))
    return gregorian
  }

  /// The instant `text` names, in ISO 8601 with its offset.
  static func date(_ text: String) throws -> Date {
    try Date(text, strategy: .iso8601)
  }
}
