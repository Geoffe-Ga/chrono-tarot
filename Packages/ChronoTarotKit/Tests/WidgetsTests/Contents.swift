import Foundation
import Journal
import TarotCore
import Testing
import TestSupport
@testable import Widgets

/// What the widget may have to show, made as the timeline makes it.
enum Contents {
  /// The Moon, drawn in GMT at noon on a day of December 2026: by default the
  /// 22nd, two days before a full moon.
  static func card(_ orientation: Orientation = .upright, on day: Int = 22) throws -> CardOfTheDayEntry
    .Card
  {
    let calendar = try Zones.calendar(in: "GMT")
    let entry = try JournalEntry.fixture(
      orientation: orientation,
      cardTitle: "The Moon",
      drawnAt: Zones.date("2026-12-\(day)T12:00:00Z"),
      kind: .daily,
    )
    return try #require(CardOfTheDayEntry.Card(entry, calendar: calendar))
  }

  static func entry(_ content: CardOfTheDayEntry.Content) -> CardOfTheDayEntry {
    CardOfTheDayEntry(date: Date(timeIntervalSinceReferenceDate: 0), content: content)
  }
}
