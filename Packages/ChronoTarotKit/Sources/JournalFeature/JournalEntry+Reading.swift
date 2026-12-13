import Foundation
import Journal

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

  /// The entry's label laid out by `format`, whose three placeholders take
  /// the card's name, its orientation and the deck's name as it was when
  /// drawn, in that order (A11Y-1, owner ruling 3 on #29).
  func accessibilityLabel(format: String) -> String {
    String(format: format, cardTitle, JournalCopy.orientation(orientation).string, deckName)
  }
}
