/// Where saved draws live. Features save and list through this protocol, never
/// through a storage type (ARCH-2).
public protocol JournalStore: Sendable {
  /// Saves `entry` after every entry saved before it.
  func append(_ entry: JournalEntry) async throws(JournalError)

  /// Every saved entry, oldest first.
  func entries() async throws(JournalError) -> [JournalEntry]
}
