public import DeckLibrary
public import Journal

/// Why the card of the day could not be drawn (ARCH-9).
public enum DailyDrawError: Error, Hashable {
  /// The active deck could not be loaded, for this reason.
  case deckUnavailable(DeckLibraryError)

  /// The journal could not be read, so whether today already has a card is
  /// not known, and drawing might make a second one.
  case journalUnreadable(JournalError)
}
