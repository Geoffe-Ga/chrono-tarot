import Foundation
import Journal
import TestSupport

/// A journal in memory that records each page read from it, and can fail or
/// hold its next check of which entries it holds, once, so a test can see
/// what a wrapper reads and what the root does while a note is being read.
actor ScriptedJournalStore: JournalStore {
  // MARK: Internal

  /// A page read: its offset and its limit.
  struct PageRead: Equatable {
    let offset: Int
    let limit: Int
  }

  /// Each page asked for, in order.
  private(set) var pageReads: [PageRead] = []

  /// Whether a check of which entries it holds is being held.
  var isHoldingHeld: Bool {
    gate.isHeld
  }

  func append(_ entry: JournalEntry) async throws(JournalError) {
    try await inner.append(entry)
  }

  func entries() async -> [JournalEntry] {
    await inner.entries()
  }

  func page(newestFirstFrom offset: Int, limit: Int) async -> [JournalEntry] {
    pageReads.append(PageRead(offset: offset, limit: limit))
    return await inner.page(newestFirstFrom: offset, limit: limit)
  }

  func setNote(_ note: String?, forEntry id: UUID) async throws(JournalError) -> JournalEntry {
    try await inner.setNote(note, forEntry: id)
  }

  func delete(_ ids: Set<UUID>) async {
    await inner.delete(ids)
  }

  func deleteAll() async {
    await inner.deleteAll()
  }

  func count() async -> Int {
    await inner.count()
  }

  /// Which of `ids` it holds, unless set to fail. A held check answers with
  /// what it held when it was asked, as a slow read would.
  func holding(_ ids: Set<UUID>) async throws(JournalError) -> [JournalEntry] {
    if failsNextHolding {
      failsNextHolding = false
      throw .unavailable
    }
    let answer = await inner.holding(ids)
    if holdsNextHolding {
      holdsNextHolding = false
      await gate.hold(pastCancellation: holdsPastCancellation)
    }
    return answer
  }

  func dailyCards(drawnIn dates: Range<Date>) async -> [JournalEntry] {
    await inner.dailyCards(drawnIn: dates)
  }

  /// Makes the next check of which entries it holds fail as unavailable.
  func failNextHolding() {
    failsNextHolding = true
  }

  /// Holds the next check of which entries it holds. With
  /// `pastCancellation` it stays held when its task is cancelled, as in a
  /// store that ignores cancellation: make that check through a `Call`.
  func holdNextHolding(pastCancellation: Bool = false) {
    holdsNextHolding = true
    holdsPastCancellation = pastCancellation
  }

  /// Lets the held check answer.
  func releaseHolding() {
    gate.release()
  }

  // MARK: Private

  private let inner = InMemoryJournalStore()
  private var failsNextHolding = false
  private var holdsNextHolding = false
  private var holdsPastCancellation = false
  private let gate = Gate()
}
