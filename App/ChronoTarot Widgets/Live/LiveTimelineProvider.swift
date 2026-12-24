import Foundation
import WidgetKit
import Widgets

/// The real world for the card-of-the-day widget, read here and nowhere else
/// (ARCH-6): the moment WidgetKit asks, and the wearer's calendar, which
/// follows their time zone as they travel. `CardOfTheDayTimeline` decides the
/// rest, and its tests fix both (docs/adr/0027).
struct LiveTimelineProvider: TimelineProvider {
  // MARK: Internal

  func placeholder(in _: Context) -> CardOfTheDayEntry {
    timeline.entry(at: Date.now)
  }

  func getSnapshot(in _: Context, completion: @Sendable (CardOfTheDayEntry) -> Void) {
    completion(timeline.entry(at: Date.now))
  }

  func getTimeline(in _: Context, completion: @Sendable (Timeline<CardOfTheDayEntry>) -> Void) {
    completion(timeline.timeline(at: Date.now))
  }

  // MARK: Private

  private let timeline = CardOfTheDayTimeline(calendar: .autoupdatingCurrent)
}
