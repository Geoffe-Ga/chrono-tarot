/// Whether the last drawn card reached the journal (FR-DRAW-4).
///
/// The draw service saves a card before it returns it, so a card is never on
/// show while its save is still running, and there is no "saving" state.
public enum SaveStatus: Equatable, Sendable {
  /// Nothing has been drawn yet.
  case notDrawn
  /// The card is in the journal.
  case saved
  /// The card is revealed but could not be saved, and the wearer is told.
  case notSaved
}
