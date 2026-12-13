import Foundation
import Journal

/// A journal that can hold a page read until the test releases it, and then
/// answers it from a list the test chose, as a store that does not order its
/// reads could answer late with what it held earlier. It lets a test start
/// a newer load, or cancel the held one, while the held read is outstanding.
/// It can also fail its next page read, or its next full read, once, and
/// lose an entry, as a delete would.
actor GatedReadJournalStore: JournalStore {
  // MARK: Internal

  /// How many pages have been asked for.
  private(set) var pageReads = 0

  /// Whether a read is being held.
  var isHeld: Bool {
    gate != nil
  }

  /// Whether a full read is being held.
  var isEntriesHeld: Bool {
    entriesGate != nil
  }

  func append(_ entry: JournalEntry) {
    saved.append(entry)
  }

  func entries() async throws(JournalError) -> [JournalEntry] {
    if failsNextEntries {
      failsNextEntries = false
      throw .unavailable
    }
    guard holdsNextEntries else {
      return sorted
    }

    holdsNextEntries = false
    let answer = heldEntries.sorted { $0.precedes($1) }
    await withCheckedContinuation { entriesGate = $0 }
    return answer
  }

  /// Holds the next full read, which then answers `answer`.
  func holdNextEntries(answering answer: [JournalEntry]) {
    holdsNextEntries = true
    heldEntries = answer
  }

  /// Lets the held full read answer.
  func releaseEntries() {
    entriesGate?.resume()
    entriesGate = nil
  }

  /// A page of what it holds, newest first. A held page is cut from the
  /// held answer instead, and a page set to fail fails.
  func page(newestFirstFrom offset: Int, limit: Int) async throws(JournalError) -> [JournalEntry] {
    pageReads += 1
    if failsNextRead {
      failsNextRead = false
      throw .unavailable
    }
    guard holdsNextRead else {
      return sorted.newestFirstPage(from: offset, limit: limit)
    }

    holdsNextRead = false
    let answer = heldAnswer.sorted { $0.precedes($1) }
    await withCheckedContinuation { gate = $0 }
    return answer.newestFirstPage(from: offset, limit: limit)
  }

  /// Holds the next page read, which then answers from `answer`.
  func holdNextRead(answering answer: [JournalEntry]) {
    holdsNextRead = true
    heldAnswer = answer
  }

  /// Loses the entry with `id`, as a delete would.
  func remove(_ id: UUID) {
    saved.removeAll { $0.id == id }
  }

  /// Makes the next full read fail as unavailable.
  func failNextEntries() {
    failsNextEntries = true
  }

  /// Makes the next page read fail as unavailable.
  func failNextRead() {
    failsNextRead = true
  }

  /// Lets the held read answer.
  func release() {
    gate?.resume()
    gate = nil
  }

  // MARK: Private

  private var saved: [JournalEntry] = []
  private var holdsNextRead = false
  private var failsNextRead = false
  private var failsNextEntries = false
  private var holdsNextEntries = false
  private var heldEntries: [JournalEntry] = []
  private var entriesGate: CheckedContinuation<Void, Never>?
  private var heldAnswer: [JournalEntry] = []
  private var gate: CheckedContinuation<Void, Never>?

  /// What it holds, oldest first.
  private var sorted: [JournalEntry] {
    saved.sorted { $0.precedes($1) }
  }
}
