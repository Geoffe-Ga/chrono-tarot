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

  @Test
  func `the wrapped store's errors pass through on a page read`() async {
    let store = PrefilledJournalStore(wrapping: UnavailableJournalStore(), entries: [Self.entry(10)])
    await #expect(throws: JournalError.unavailable) {
      try await store.page(newestFirstFrom: 0, limit: 50)
    }
  }

  @Test
  func `the wrapped store's errors pass through, on reading and on saving`() async {
    let store = PrefilledJournalStore(
      wrapping: UnavailableJournalStore(),
      entries: [JournalEntry.fixture(id: SequentialIDs.id(1))],
    )
    await #expect(throws: JournalError.unavailable) {
      try await store.entries()
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.append(JournalEntry.fixture(id: SequentialIDs.id(2)))
    }
  }

  // MARK: Private

  /// The entry drawn `seconds` after 1970, numbered by that second.
  private static func entry(_ seconds: Int) -> JournalEntry {
    JournalEntry.fixture(id: SequentialIDs.id(UInt64(seconds)), drawnAt: Date(timeIntervalSince1970: Double(seconds)))
  }
}
#endif
