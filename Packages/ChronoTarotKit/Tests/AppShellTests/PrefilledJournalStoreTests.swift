#if DEBUG
import Foundation
import Journal
import Testing
import TestSupport
@testable import AppShell

/// The Debug-only journal the reversed-entry hook launches on: fixed entries
/// listed with what the store it wraps holds, in the journal's order (QE-8).
struct PrefilledJournalStoreTests {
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
}
#endif
