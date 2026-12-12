import Foundation
import TarotCore
import Testing
@testable import Journal

struct InMemoryJournalStoreTests {
  @Test
  func `a new store has no entries`() async throws {
    let store: any JournalStore = InMemoryJournalStore()
    #expect(try await store.entries().isEmpty)
  }

  @Test
  func `entries come back in the order they were drawn`() async throws {
    let store: any JournalStore = InMemoryJournalStore()
    let first = Entries.entry(1, drawnAt: Date(timeIntervalSince1970: 0))
    let second = Entries.entry(2, drawnAt: Date(timeIntervalSince1970: 60))
    try await store.append(first)
    try await store.append(second)
    #expect(try await store.entries() == [first, second])
  }

  /// The same order the SwiftData store keeps, so a test on this store
  /// holds for the app's.
  @Test
  func `entries come back oldest first, and at the same instant in order of id`() async throws {
    let store: any JournalStore = InMemoryJournalStore()
    let late = Entries.entry(1, drawnAt: Date(timeIntervalSince1970: 60))
    let earlyNine = Entries.entry(9, drawnAt: Date(timeIntervalSince1970: 0))
    let earlyTwo = Entries.entry(2, drawnAt: Date(timeIntervalSince1970: 0))
    for entry in [late, earlyNine, earlyTwo] {
      try await store.append(entry)
    }
    #expect(try await store.entries() == [earlyTwo, earlyNine, late])
  }
}
