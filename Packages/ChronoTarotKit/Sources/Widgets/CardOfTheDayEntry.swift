public import Foundation
import Journal
public import TarotCore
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
    /// draw it (FR-DAY-3).
    case invitation

    /// Today's card.
    case card(Card)

    /// The journal could not be read, so whether today has a card is not
    /// known. The widget claims neither (docs/adr/0032).
    case unknown
  }

  /// What the widget shows of a card of the day: words the journal saved,
  /// and never its note, its meaning or its art (NFR-8, docs/adr/0033).
  public struct Card: Equatable, Sendable {
    // MARK: Lifecycle

    /// The card `entry` saved, or `nil` for an ordinary draw, which is no
    /// card of the day. `calendar` gives the zone if the entry's is unknown.
    init?(_ entry: JournalEntry, calendar: Calendar) {
      guard let phase = entry.moonPhase(in: calendar) else {
        return nil
      }

      self.entryID = entry.id
      self.name = entry.cardTitle
      self.orientation = entry.orientation
      self.deckName = entry.deckName
      self.moonPhase = phase
    }

    // MARK: Public

    /// The journal entry it is saved as, which a tap opens.
    public let entryID: UUID

    /// Its name, as it was when drawn (FR-JRN-10).
    public let name: String

    /// Which way up it was drawn.
    public let orientation: Orientation

    /// Its deck's name when it was drawn.
    public let deckName: String

    /// The moon's phase on the day it was drawn: its stamp (FR-DAY-4).
    public let moonPhase: MoonPhase
  }

  /// When WidgetKit shows the entry.
  public let date: Date

  /// What the entry shows.
  public let content: Content

  /// What a tap on it opens.
  public var link: CardOfTheDayLink {
    switch content {
    case let .card(card): .card(card.entryID)
    case .invitation,
         .unknown: .draw
    }
  }
}
