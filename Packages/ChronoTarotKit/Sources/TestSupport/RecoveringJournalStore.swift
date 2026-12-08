public import Journal

/// A journal whose first reads or writes fail and whose later ones succeed,
/// for testing that a feature clears a failure once the journal recovers
/// (ARCH-9, FR-DRAW-4).
///
/// Reads and writes share one count: with `failures: 1`, whichever call comes
/// first fails, and every call after it works on an in-memory list.
public actor RecoveringJournalStore: JournalStore {
  // MARK: Lifecycle

  /// Creates a journal that fails its first `failures` calls.
  public init(failures: Int) {
    self.failures = failures
  }

  // MARK: Public

  public func append(_ entry: JournalEntry) throws(JournalError) {
    try failIfDue()
    saved.append(entry)
  }

  public func entries() throws(JournalError) -> [JournalEntry] {
    try failIfDue()
    return saved
  }

  // MARK: Private

  private let failures: Int
  private var calls = 0
  private var saved: [JournalEntry] = []

  private func failIfDue() throws(JournalError) {
    calls += 1
    if calls <= failures {
      throw .unavailable
    }
  }
}
