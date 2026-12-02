/// Whether the last drawn card reached the journal (FR-DRAW-4).
public enum SaveStatus: Equatable, Sendable {
  /// Nothing has been drawn yet.
  case notDrawn
  /// The card is revealed and is being saved.
  case saving
  /// The card is in the journal.
  case saved
  /// The card is revealed but could not be saved, and the wearer is told.
  case notSaved
}
