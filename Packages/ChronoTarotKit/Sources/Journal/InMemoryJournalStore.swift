/// A journal held in memory, gone when the app quits.
///
/// The app uses it until the SwiftData store arrives in Epic 5, and tests use
/// it for good (QE-7).
public actor InMemoryJournalStore: JournalStore {
  // MARK: Lifecycle

  /// Creates an empty journal.
  public init() {
    // Every stored property starts at its declared value.
  }

  // MARK: Public

  public func append(_ entry: JournalEntry) {
    saved.append(entry)
  }

  public func entries() -> [JournalEntry] {
    saved
  }

  // MARK: Private

  private var saved: [JournalEntry] = []
}
