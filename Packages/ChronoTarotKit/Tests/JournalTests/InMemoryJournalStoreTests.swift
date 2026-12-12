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
  func `entries come back in the order they were appended`() async throws {
    let store: any JournalStore = InMemoryJournalStore()
    let first = try JournalEntry(
      id: #require(UUID(uuidString: "00000000-0000-0000-0000-000000000001")),
      position: CardPosition.allCases[0],
      orientation: .upright,
      cardTitle: "The Fool",
      drawnAt: Date(timeIntervalSince1970: 0),
    )
    let second = try JournalEntry(
      id: #require(UUID(uuidString: "00000000-0000-0000-0000-000000000002")),
      position: CardPosition.allCases[1],
      orientation: .upright,
      cardTitle: "The Magician",
      drawnAt: Date(timeIntervalSince1970: 60),
    )
    try await store.append(first)
    try await store.append(second)
    #expect(try await store.entries() == [first, second])
  }
}
