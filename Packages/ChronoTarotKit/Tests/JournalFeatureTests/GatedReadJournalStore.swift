import Foundation
import Journal
import TestSupport

/// A journal that can hold a page read until the test releases it, and then
/// answers it from a list the test chose, as a store that does not order its
/// reads could answer late with what it held earlier. It lets a test start
/// a newer load, or cancel the held one, while the held read is outstanding.
/// It can also fail its next page read, its next check of which entries it
/// holds, or its next write, once, and hold a check the same way.
actor GatedReadJournalStore: JournalStore {
  // MARK: Internal

  /// How many pages have been asked for.
  private(set) var pageReads = 0

  /// How many checks of which entries it holds have been asked for.
  private(set) var holdingReads = 0

  /// How many full reads have been asked for.
  private(set) var fullReads = 0

  /// How many times every id has been asked for.
  private(set) var idReads = 0

  /// The ids of each delete that worked, in the order they ran.
  private(set) var deletes: [Set<UUID>] = []

  /// Whether a page read or a delete is being held.
  var isHeld: Bool {
    gate.isHeld
  }

  /// Whether a check of which entries it holds is being held.
  var isHoldingHeld: Bool {
    holdingGate.isHeld
  }

  /// Whether a read of every id is being held.
  var isIDsHeld: Bool {
    idsGate.isHeld
  }

  /// Whether a read of either kind, or a delete, is being held.
  var isReading: Bool {
    isHeld || isHoldingHeld
  }

  func append(_ entry: JournalEntry) {
    saved.append(entry)
  }

  func entries() -> [JournalEntry] {
    fullReads += 1
    return sorted
  }

  /// Which of `ids` it holds. A held check answers from the held list
  /// instead, and a check set to fail fails.
  func holding(_ ids: Set<UUID>) async throws(JournalError) -> [JournalEntry] {
    holdingReads += 1
    if failsNextHolding {
      failsNextHolding = false
      throw .unavailable
    }
    guard holdsNextHolding else {
      return sorted.filter { ids.contains($0.id) }
    }

    holdsNextHolding = false
    let answer = heldHolding.sorted { $0.precedes($1) }.filter { ids.contains($0.id) }
    await holdingGate.hold()
    return answer
  }

  /// The id of every entry it holds, unless set to fail. A held read answers
  /// with what it held when it was asked, as a slow read would.
  func ids() async throws(JournalError) -> Set<UUID> {
    idReads += 1
    if !holdsNextIDs {
      try failIDsIfDue()
    }
    let answer = Set(saved.map(\.id))
    if holdsNextIDs {
      holdsNextIDs = false
      await idsGate.hold()
      try failIDsIfDue()
    }
    return answer
  }

  /// Makes the next read of every id fail as unavailable.
  func failNextIDs() {
    failsNextIDs = true
  }

  /// Holds the next read of every id, which once released answers, or fails as
  /// unavailable if `failing`.
  func holdNextIDs(failing: Bool = false) {
    holdsNextIDs = true
    failsNextIDs = failing
  }

  /// Lets the held read of every id answer.
  func releaseIDs() {
    idsGate.release()
  }

  func dailyCards(drawnIn dates: Range<Date>) -> [JournalEntry] {
    sorted.dailyCards(drawnIn: dates)
  }

  /// Holds the next check of which entries it holds, which then answers
  /// from `answer`.
  func holdNextHolding(answering answer: [JournalEntry]) {
    holdsNextHolding = true
    heldHolding = answer
  }

  /// Lets the held check answer.
  func releaseHolding() {
    holdingGate.release()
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
    await gate.hold()
    return answer.newestFirstPage(from: offset, limit: limit)
  }

  /// Holds the next page read, which then answers from `answer`.
  func holdNextRead(answering answer: [JournalEntry]) {
    holdsNextRead = true
    heldAnswer = answer
  }

  /// Sets the note as the journal's stores do, unless set to fail.
  func setNote(_ note: String?, forEntry id: UUID) throws(JournalError) -> JournalEntry {
    try failIfDue()
    guard let index = saved.firstIndex(where: { $0.id == id }) else {
      throw .missing
    }

    saved[index] = saved[index].withNote(note)
    return saved[index]
  }

  /// Loses the entries with `ids`, unless set to fail, once released if set
  /// to be held.
  func delete(_ ids: Set<UUID>) async throws(JournalError) {
    try failIfDue()
    if holdsNextDelete {
      holdsNextDelete = false
      await gate.hold()
    }
    deletes.append(ids)
    saved.removeAll { ids.contains($0.id) }
  }

  /// Loses every entry, unless set to fail.
  func deleteAll() throws(JournalError) {
    try failIfDue()
    saved.removeAll()
  }

  /// How many entries it holds, unless set to fail.
  func count() throws(JournalError) -> Int {
    try failIfDue()
    return saved.count
  }

  /// Loses the entry with `id` behind the model's back, as a delete from
  /// elsewhere would.
  func remove(_ id: UUID) {
    saved.removeAll { $0.id == id }
  }

  /// Makes the next check of which entries it holds fail as unavailable.
  func failNextHolding() {
    failsNextHolding = true
  }

  /// Makes the next page read fail as unavailable.
  func failNextRead() {
    failsNextRead = true
  }

  /// Makes the next `count` notes, deletes or counts fail as unavailable.
  func failNextWrite(_ count: Int = 1) {
    writesToFail = count
  }

  /// Lets the next `count` notes, deletes or counts work, and makes the one
  /// after them fail as unavailable.
  func failWrite(after count: Int) {
    writesBeforeFailure = count
    writesToFail = 1
  }

  /// Holds the next delete before it loses anything.
  func holdNextDelete() {
    holdsNextDelete = true
  }

  /// Lets the held read or delete go on.
  func release() {
    gate.release()
  }

  // MARK: Private

  private var saved: [JournalEntry] = []
  private var holdsNextRead = false
  private var failsNextRead = false
  private var failsNextHolding = false
  private var holdsNextHolding = false
  private var writesToFail = 0
  private var writesBeforeFailure = 0
  private var holdsNextDelete = false
  private var failsNextIDs = false
  private var holdsNextIDs = false
  private let idsGate = Gate()
  private var heldHolding: [JournalEntry] = []
  private let holdingGate = Gate()
  private var heldAnswer: [JournalEntry] = []
  private let gate = Gate()

  /// What it holds, oldest first.
  private var sorted: [JournalEntry] {
    saved.sorted { $0.precedes($1) }
  }

  private func failIDsIfDue() throws(JournalError) {
    if failsNextIDs {
      failsNextIDs = false
      throw .unavailable
    }
  }

  private func failIfDue() throws(JournalError) {
    if writesBeforeFailure > 0 {
      writesBeforeFailure -= 1
    } else if writesToFail > 0 {
      writesToFail -= 1
      throw .unavailable
    }
  }
}
