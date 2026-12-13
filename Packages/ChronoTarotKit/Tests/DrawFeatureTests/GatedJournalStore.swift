import Journal

/// A journal that holds its first save until the test releases it, so a test
/// can look at the Draw area while the drawn card is still being saved
/// (FR-DRAW-4).
actor GatedJournalStore: JournalStore {
  // MARK: Internal

  /// Whether the first save is being held.
  var isHeld: Bool {
    gate != nil
  }

  func append(_ entry: JournalEntry) async {
    if saved.isEmpty, !released {
      await withCheckedContinuation { gate = $0 }
    }
    saved.append(entry)
  }

  func entries() -> [JournalEntry] {
    saved
  }

  func page(newestFirstFrom offset: Int, limit: Int) -> [JournalEntry] {
    saved.newestFirstPage(from: offset, limit: limit)
  }

  /// Lets the first save finish.
  func release() {
    released = true
    gate?.resume()
    gate = nil
  }

  // MARK: Private

  private var saved: [JournalEntry] = []
  private var released = false
  private var gate: CheckedContinuation<Void, Never>?
}
