import Foundation
import Journal
import TarotCore

/// How the Journal reads an entry, in its row and in its detail alike.
extension JournalEntry {
  /// The note, without the blank space around it, or `nil` if the entry has
  /// none or only blank space.
  var trimmedNote: String? {
    guard let note = note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty else {
      return nil
    }

    return note
  }

  /// The format of the entry's label: a card of the day, stamped `stamp`,
  /// says that it is one, and names its moon phase (FR-DAY-4).
  static func labelCopy(stamp: MoonPhase?) -> JournalCopy {
    stamp == nil ? .entryLabel : .dailyEntryLabel
  }

  /// The entry's label laid out by `format`, whose placeholders take
  /// `spokenTitle`, the card's orientation, the deck's name as it was when
  /// drawn and, for a card of the day, the name of `stamp`, in that order
  /// (A11Y-1, owner ruling 3 on #29).
  func accessibilityLabel(format: String, spokenTitle: String, stamp: MoonPhase?) -> String {
    String(
      format: format,
      spokenTitle,
      JournalCopy.orientation(orientation).string,
      deckName,
      stamp.map { JournalCopy.moonPhase($0).string } ?? "",
    )
  }
}
