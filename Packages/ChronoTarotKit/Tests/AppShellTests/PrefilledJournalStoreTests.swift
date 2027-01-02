#if DEBUG
import Foundation
import Journal
import Testing
import TestSupport
@testable import AppShell

/// The Debug-only journal the reversed-entry hook launches on: fixed entries
/// listed with what the store it wraps holds, in the journal's order (QE-8).
struct PrefilledJournalStoreTests {
  // MARK: Internal

  @Test
  func `the fixed entries and the saved ones list together, oldest first`() async throws {
    let older = JournalEntry.fixture(id: SequentialIDs.id(1), drawnAt: Date(timeIntervalSince1970: 10))
    let newer = JournalEntry.fixture(id: SequentialIDs.id(2), drawnAt: Date(timeIntervalSince1970: 30))
    let between = JournalEntry.fixture(id: SequentialIDs.id(3), drawnAt: Date(timeIntervalSince1970: 20))
    let store = PrefilledJournalStore(wrapping: InMemoryJournalStore(), entries: [newer, older])
    try await store.append(between)
    #expect(try await store.entries() == [older, between, newer])
  }

  @Test
  func `entries drawn at the same instant list in order of id, wherever they are held`() async throws {
    let instant = Date(timeIntervalSince1970: 10)
    let low = JournalEntry.fixture(id: SequentialIDs.id(1), drawnAt: instant)
    let high = JournalEntry.fixture(id: SequentialIDs.id(2), drawnAt: instant)
    let store = PrefilledJournalStore(wrapping: InMemoryJournalStore(), entries: [high])
    try await store.append(low)
    #expect(try await store.entries() == [low, high])
  }

  @Test
  func `a fixed entry's id is refused and nothing reaches the wrapped store`() async throws {
    let fixed = JournalEntry.fixture(id: SequentialIDs.id(1))
    let inner = InMemoryJournalStore()
    let store = PrefilledJournalStore(wrapping: inner, entries: [fixed])
    await #expect(throws: JournalError.duplicate) {
      try await store.append(JournalEntry.fixture(id: SequentialIDs.id(1), cardTitle: "The Magician"))
    }
    #expect(await inner.entries().isEmpty)
    #expect(try await store.entries() == [fixed])
  }

  /// Pages read one after another merge the fixed entries into the saved
  /// ones in the journal's order, newest first: the exact reverse of
  /// `entries()`, with no entry skipped or repeated where a page boundary
  /// falls between a fixed entry and a saved one.
  @Test(arguments: [1, 2, 3, 7])
  func `pages merge the fixed entries with the saved ones, newest first, across every boundary`(
    limit: Int,
  ) async throws {
    let fixed = [10, 40, 60].map { Self.entry($0) }
    let saved = [20, 30, 50].map { Self.entry($0) }
    let store = PrefilledJournalStore(wrapping: InMemoryJournalStore(), entries: fixed)
    for entry in saved {
      try await store.append(entry)
    }
    var paged: [JournalEntry] = []
    for offset in stride(from: 0, to: 7, by: limit) {
      let page = try await store.page(newestFirstFrom: offset, limit: limit)
      #expect(page.count <= limit)
      paged += page
    }
    #expect(paged.map(\.drawnAt.timeIntervalSince1970) == [60, 50, 40, 30, 20, 10])
    #expect(try await paged == Array(store.entries().reversed()))
  }

  @Test
  func `a page past the end, or of no entries, is empty`() async throws {
    let store = PrefilledJournalStore(wrapping: InMemoryJournalStore(), entries: [Self.entry(10)])
    try await store.append(Self.entry(20))
    #expect(try await store.page(newestFirstFrom: 2, limit: 5).isEmpty)
    #expect(try await store.page(newestFirstFrom: 0, limit: 0).isEmpty)
    #expect(try await store.page(newestFirstFrom: -1, limit: 1) == [Self.entry(20)])
  }

  /// A page deep in a long journal reads a page of the wrapped store, not
  /// everything before it: at most one entry more for each fixed one, so a
  /// scroll to the end stays cheap (re: #183).
  @Test
  func `a deep page reads only its own entries from the wrapped store`() async throws {
    let inner = ScriptedJournalStore()
    let fixed = [5, 995].map { Self.entry($0) }
    let store = PrefilledJournalStore(wrapping: inner, entries: fixed)
    for seconds in stride(from: 10, through: 990, by: 10) {
      try await store.append(Self.entry(seconds))
    }
    var paged: [JournalEntry] = []
    for offset in stride(from: 0, to: 101, by: 10) {
      paged += try await store.page(newestFirstFrom: offset, limit: 10)
    }
    #expect(try await paged == Array(store.entries().reversed()), "no entry is skipped or repeated")
    #expect(await inner.pageReads.count == 11)
    #expect(await inner.pageReads.allSatisfy { $0.limit <= 12 })
  }

  /// An offset or a limit near the largest `Int` is a page past the end, or
  /// of everything, not a trap (re: #183).
  @Test
  func `the largest offset and limit do not overflow`() async throws {
    let store = PrefilledJournalStore(wrapping: InMemoryJournalStore(), entries: [Self.entry(10)])
    try await store.append(Self.entry(20))
    #expect(try await store.page(newestFirstFrom: .max, limit: 50).isEmpty)
    #expect(try await store.page(newestFirstFrom: .max, limit: .max).isEmpty)
    #expect(try await store.page(newestFirstFrom: 1, limit: .max) == [Self.entry(10)])
  }

  @Test
  func `the wrapped store's errors pass through on a page read`() async {
    let store = PrefilledJournalStore(wrapping: UnavailableJournalStore(), entries: [Self.entry(10)])
    await #expect(throws: JournalError.unopenable) {
      try await store.page(newestFirstFrom: 0, limit: 50)
    }
  }

  @Test
  func `the wrapped store's errors pass through, on reading and on saving`() async {
    let store = PrefilledJournalStore(
      wrapping: UnavailableJournalStore(),
      entries: [JournalEntry.fixture(id: SequentialIDs.id(1))],
    )
    await #expect(throws: JournalError.unopenable) {
      try await store.entries()
    }
    await #expect(throws: JournalError.unopenable) {
      try await store.append(JournalEntry.fixture(id: SequentialIDs.id(2)))
    }
  }

  /// A fixed entry takes a note and can be deleted, as a saved one can, so
  /// a UI test can edit and delete the entry it opened.
  @Test
  func `fixed and saved entries both take notes, count, are held and delete`() async throws {
    let fixed = Self.entry(10)
    let saved = Self.entry(20)
    let inner = InMemoryJournalStore()
    let store = PrefilledJournalStore(wrapping: inner, entries: [fixed])
    try await store.append(saved)
    #expect(try await store.setNote("Fixed.", forEntry: fixed.id) == fixed.withNote("Fixed."))
    #expect(try await store.setNote("Saved.", forEntry: saved.id) == saved.withNote("Saved."))
    #expect(await inner.entries() == [saved.withNote("Saved.")], "the fixed entry's note never reaches the store")
    #expect(try await store.count() == 2)
    #expect(try await store.ids() == [fixed.id, saved.id])
    #expect(try await store.holding([saved.id, fixed.id]) == [fixed.withNote("Fixed."), saved.withNote("Saved.")])
    try await store.delete([fixed.id])
    #expect(try await store.entries() == [saved.withNote("Saved.")])
    try await store.deleteAll()
    #expect(try await store.count() == 0)
  }

  /// The cards of the day come from both, in the journal's order.
  @Test
  func `the cards of the day are the fixed entries' and the saved ones'`() async throws {
    let day = Date(timeIntervalSince1970: 0) ..< Date(timeIntervalSince1970: 100)
    let daily = [10, 20].map { second in
      JournalEntry.fixture(
        id: SequentialIDs.id(UInt64(second)),
        drawnAt: Date(timeIntervalSince1970: Double(second)),
        kind: .daily,
      )
    }
    let store = PrefilledJournalStore(wrapping: InMemoryJournalStore(), entries: [daily[1], Self.entry(30)])
    try await store.append(daily[0])
    #expect(try await store.dailyCards(drawnIn: day) == daily)
  }

  /// Delete all takes the fixed entries too, not only what the wrapped
  /// store saved.
  @Test
  func `delete all empties the fixed entries and the saved ones`() async throws {
    let store = PrefilledJournalStore(wrapping: InMemoryJournalStore(), entries: [Self.entry(10), Self.entry(30)])
    try await store.append(Self.entry(20))
    try await store.deleteAll()
    #expect(try await store.entries().isEmpty)
    #expect(try await store.count() == 0)
    #expect(try await store.holding([Self.entry(10).id, Self.entry(30).id]).isEmpty)
  }

  /// A delete the wrapped store refuses deletes no fixed entry either, and
  /// its errors pass through every new operation.
  @Test
  func `a delete the wrapped store refuses keeps the fixed entries`() async throws {
    let fixed = Self.entry(10)
    let store = PrefilledJournalStore(wrapping: RecoveringJournalStore(failures: 5), entries: [fixed])
    await #expect(throws: JournalError.unavailable) {
      try await store.delete([fixed.id])
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.deleteAll()
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.setNote("A note.", forEntry: Self.entry(20).id)
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.count()
    }
    await #expect(throws: JournalError.unavailable, "never the fixed entries alone, as if they were all") {
      try await store.ids()
    }
    #expect(try await store.holding([fixed.id]) == [fixed], "the fixed entry is still held")
  }

  // MARK: Private

  /// The entry drawn `seconds` after 1970, numbered by that second.
  private static func entry(_ seconds: Int) -> JournalEntry {
    JournalEntry.fixture(id: SequentialIDs.id(UInt64(seconds)), drawnAt: Date(timeIntervalSince1970: Double(seconds)))
  }
}
#endif
