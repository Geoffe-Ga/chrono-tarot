import Foundation
import WidgetKit
import Widgets

/// A provider WidgetKit would ask for entries; the configuration only holds it.
struct StubProvider: TimelineProvider {
  static let entry = CardOfTheDayEntry(date: Date(timeIntervalSinceReferenceDate: 0), content: .invitation)

  func placeholder(in _: Context) -> CardOfTheDayEntry {
    Self.entry
  }

  func getSnapshot(in _: Context, completion: @Sendable (CardOfTheDayEntry) -> Void) {
    completion(Self.entry)
  }

  func getTimeline(in _: Context, completion: @Sendable (Timeline<CardOfTheDayEntry>) -> Void) {
    completion(Timeline(entries: [Self.entry], policy: .never))
  }
}
