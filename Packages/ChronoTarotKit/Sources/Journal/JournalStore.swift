// MARK: - JournalStore

/// Where saved draws live. Features save and list through this protocol, never
/// through a storage type (ARCH-2).
public protocol JournalStore: Sendable {
  /// Saves `entry`.
  func append(_ entry: JournalEntry) async throws(JournalError)

  /// Every saved entry, oldest first: in order of `drawnAt`, and entries
  /// drawn at the same instant in order of `id`, so the order never depends
  /// on how the store happens to hold them.
  func entries() async throws(JournalError) -> [JournalEntry]
}

public extension JournalEntry {
  /// Whether `self` comes before `other` in the journal's order: oldest
  /// first, and at the same instant, by `id` (``JournalStore/entries()``).
  func precedes(_ other: JournalEntry) -> Bool {
    (drawnAt, id) < (other.drawnAt, other.id)
  }
}
