public import Foundation
public import WidgetKit

/// One moment of the card-of-the-day widget's timeline (docs/SPEC.md 7.5,
/// FR-SYS-4): when it shows, and what.
public struct CardOfTheDayEntry: TimelineEntry, Equatable, Sendable {
  // MARK: Lifecycle

  /// An entry that shows `content` from `date` on.
  public init(date: Date, content: Content) {
    self.date = date
    self.content = content
  }

  // MARK: Public

  /// What the widget shows.
  public enum Content: Equatable, Sendable {
    /// Today's card is not drawn yet, so the widget invites the wearer to
    /// draw it (FR-DAY-3). The only content until #54 saves the card of the day.
    case invitation
  }

  /// When WidgetKit shows the entry.
  public let date: Date

  /// What the entry shows.
  public let content: Content
}
