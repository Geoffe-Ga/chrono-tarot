import Journal

/// A journal that can hold a read until the test releases it, and then
/// answers it with a list the test chose, as a store that does not order its
/// reads could answer late with what it held earlier. It lets a test start
/// a newer load, or cancel the held one, while the held read is outstanding.
actor GatedReadJournalStore: JournalStore {
  // MARK: Internal

  /// How many pages have been asked for.
  private(set) var pageReads = 0

  /// Whether a read is being held.
  var isHeld: Bool {
    gate != nil
  }

  func append(_ entry: JournalEntry) {
    saved.append(entry)
  }

  func entries() async -> [JournalEntry] {
    guard holdsNextRead else {
      return saved
    }

    holdsNextRead = false
    let answer = heldAnswer
    await withCheckedContinuation { gate = $0 }
    return answer
  }

  /// A page of what it holds, newest first. A held page is cut from the
  /// held answer instead.
  func page(newestFirstFrom offset: Int, limit: Int) async -> [JournalEntry] {
    pageReads += 1
    guard holdsNextRead else {
      return saved.sorted { $0.precedes($1) }.newestFirstPage(from: offset, limit: limit)
    }

    holdsNextRead = false
    let answer = heldAnswer
    await withCheckedContinuation { gate = $0 }
    return answer.newestFirstPage(from: offset, limit: limit)
  }

  /// Holds the next read, which then answers `answer`, oldest first.
  func holdNextRead(answering answer: [JournalEntry]) {
    holdsNextRead = true
    heldAnswer = answer
  }

  /// Lets the held read answer.
  func release() {
    gate?.resume()
    gate = nil
  }

  // MARK: Private

  private var saved: [JournalEntry] = []
  private var holdsNextRead = false
  private var heldAnswer: [JournalEntry] = []
  private var gate: CheckedContinuation<Void, Never>?
}
