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

  /// The entry's label laid out by `format`, whose three placeholders take
  /// `spokenTitle`, the card's orientation and the deck's name as it was
  /// when drawn, in that order (A11Y-1, owner ruling 3 on #29).
  func accessibilityLabel(format: String, spokenTitle: String) -> String {
    String(format: format, spokenTitle, JournalCopy.orientation(orientation).string, deckName)
  }

  /// The card's name as VoiceOver reads it, given the entry's `deck`: the
  /// deck's spoken name for the card when the entry saved the name the deck
  /// shows for it now, so an untitled card saved as its numeral is read by
  /// its position's name (docs/SPEC.md 8.5); otherwise the name the entry
  /// saved, as it was when drawn (FR-JRN-10).
  func spokenTitle(in deck: ResolvedDeck) -> String {
    let card = deck.card(position)
    return card.name == cardTitle ? card.spokenName : cardTitle
  }
}
