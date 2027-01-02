import Foundation
import Journal
import TestSupport

/// A journal in memory that records each page read from it, can fail or hold
/// its next check of which entries it holds, once, and can hold its next read
/// of the cards of the day, once, so a test can see what a wrapper reads and
/// what the root does while a note or today's card is being read.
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

  /// Whether a read of the cards of the day is being held.
  var isDailyReadHeld: Bool {
    dailyGate.isHeld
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

  func ids() async -> Set<UUID> {
    await inner.ids()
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
      if failsHeldHolding {
        failsHeldHolding = false
        throw .unavailable
      }
    }
    return answer
  }

  /// The cards of the day it holds. A held read answers with what it held
  /// when it was asked, as a slow read would.
  func dailyCards(drawnIn dates: Range<Date>) async -> [JournalEntry] {
    let answer = await inner.dailyCards(drawnIn: dates)
    if holdsNextDailyRead {
      holdsNextDailyRead = false
      await dailyGate.hold()
    }
    return answer
  }

  /// Holds the next read of the cards of the day.
  func holdNextDailyRead() {
    holdsNextDailyRead = true
  }

  /// Lets the held read of the cards of the day answer.
  func releaseDailyRead() {
    dailyGate.release()
  }

  /// Makes the next check of which entries it holds fail as unavailable.
  func failNextHolding() {
    failsNextHolding = true
  }

  /// Holds the next check of which entries it holds, which once released
  /// answers, or fails as unavailable if `failing`. With `pastCancellation`
  /// it stays held when its task is cancelled, as in a store that ignores
  /// cancellation: make that check through a `Call`.
  func holdNextHolding(failing: Bool = false, pastCancellation: Bool = false) {
    holdsNextHolding = true
    failsHeldHolding = failing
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
  private var failsHeldHolding = false
  private var holdsPastCancellation = false
  private let gate = Gate()
  private var holdsNextDailyRead = false
  private let dailyGate = Gate()
}
