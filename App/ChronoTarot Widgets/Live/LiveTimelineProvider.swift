import Foundation
import Journal
import RelevanceKit
import WidgetKit
import Widgets

/// The real world for the card-of-the-day widget, read here and nowhere else
/// (ARCH-6): the moment WidgetKit asks, the wearer's calendar, which follows
/// their time zone as they travel, and the journal in the App Group, which
/// this extension can only read (docs/adr/0033). `CardOfTheDayTimeline`
/// decides the rest, and its tests fix all three (docs/adr/0028).
struct LiveTimelineProvider: TimelineProvider {
  // MARK: Internal

  func placeholder(in _: Context) -> CardOfTheDayEntry {
    CardOfTheDayTimeline.placeholder(at: Date.now)
  }

  func getSnapshot(in _: Context, completion: @Sendable (CardOfTheDayEntry) -> Void) {
    completion(timeline.entry(at: Date.now))
  }

  func getTimeline(in _: Context, completion: @Sendable (Timeline<CardOfTheDayEntry>) -> Void) {
    completion(timeline.timeline(at: Date.now))
  }

  /// When the Smart Stack may bring the widget forward. Dates need no
  /// permission from the wearer, as places, workouts and sleep would.
  func relevance() -> WidgetRelevance<Void> {
    WidgetRelevance(timeline.invitingMornings(from: Date.now).map { morning in
      WidgetRelevanceAttribute(context: .date(interval: morning, kind: .default))
    })
  }

  // MARK: Private

  /// The journal's directory in the App Group, or `nil` if this build has no
  /// App Group container.
  private static var journalDirectory: URL? {
    FileManager.default
      .containerURL(forSecurityApplicationGroupIdentifier: JournalLocation.appGroup)
      .map(JournalLocation.directory(inContainer:))
  }

  private let timeline = CardOfTheDayTimeline(
    calendar: .autoupdatingCurrent,
    dailyCards: JournalReader(directory: journalDirectory).dailyCards,
  )
}
