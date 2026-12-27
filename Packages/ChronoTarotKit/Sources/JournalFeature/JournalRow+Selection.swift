extension JournalRow {
  /// Whether a row is chosen for deleting, or the Journal is not choosing
  /// (FR-JRN-6).
  enum Selection: Equatable {
    /// The Journal is not choosing, so the row shows no checkmark.
    case notChoosing

    /// The row is chosen.
    case chosen

    /// The Journal is choosing, and the row is not chosen.
    case notChosen

    // MARK: Lifecycle

    /// The row's state while the Journal `isSelecting`, given whether it
    /// `isSelected`.
    init(isSelecting: Bool, isSelected: Bool) {
      self = isSelecting ? (isSelected ? .chosen : .notChosen) : .notChoosing
    }
  }
}
