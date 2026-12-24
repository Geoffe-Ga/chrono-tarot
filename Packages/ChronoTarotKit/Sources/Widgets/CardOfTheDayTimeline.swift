public import Foundation
public import WidgetKit

/// What the card-of-the-day widget shows, and when WidgetKit asks again.
///
/// The extension's timeline provider hands it the moment and the wearer's
/// calendar, and it decides everything else, so the decisions are tested
/// without WidgetKit's context (docs/adr/0028). Until #54 saves a card of
/// the day, every entry is the invitation to draw (FR-DAY-3). The card of
/// the day changes at local midnight (FR-DAY-2), so that is when the
/// timeline asks to be reloaded.
public struct CardOfTheDayTimeline: Sendable {
  // MARK: Lifecycle

  /// A timeline that reads days on `calendar`, the wearer's, in the zone
  /// they are in.
  public init(calendar: Calendar) {
    self.calendar = calendar
  }

  // MARK: Public

  /// The widget's kind: the name WidgetKit reloads its timelines by. It is
  /// stored with every widget a wearer has placed, so it never changes.
  public static let kind = "CardOfTheDay"

  /// The entry to show at `now`.
  public func entry(at now: Date) -> CardOfTheDayEntry {
    CardOfTheDayEntry(date: now, content: .invitation)
  }

  /// The timeline from `now`: the entry for now, reloaded at the start of
  /// the next local day.
  public func timeline(at now: Date) -> Timeline<CardOfTheDayEntry> {
    Timeline(entries: [entry(at: now)], policy: .after(nextDay(after: now)))
  }

  // MARK: Internal

  /// The start of the local day after the one `now` falls on.
  ///
  /// A day is 23 to 25 hours long, so 36 hours after the start of today is
  /// always within tomorrow; the start of that day is the next midnight,
  /// found without an optional the calendar might not answer.
  func nextDay(after now: Date) -> Date {
    let today = calendar.startOfDay(for: now)
    return calendar.startOfDay(for: today.addingTimeInterval(Self.withinTomorrow))
  }

  // MARK: Private

  /// 36 hours, in seconds: past the end of the longest day, short of the
  /// end of the next.
  private static let withinTomorrow: TimeInterval = 36 * 60 * 60

  private let calendar: Calendar
}
