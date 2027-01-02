import Foundation
import Journal
import Testing
import TestSupport

/// The steered journal keeps what it is given as the journal's stores do,
/// and refuses or holds saves only when told to.
@Suite(.timeLimit(.minutes(1)))
struct SteeredJournalStoreTests {
  // MARK: Internal

  @Test
  func `it reads, notes and deletes as the journal's stores do`() async throws {
    let store: any JournalStore = SteeredJournalStore(holding: [Self.second])
    try await store.append(Self.first)
    #expect(try await store.entries() == [Self.first, Self.second])
    #expect(try await store.page(newestFirstFrom: 0, limit: 1) == [Self.second])
    #expect(try await store.holding([Self.first.id]) == [Self.first])
    #expect(try await store.dailyCards(drawnIn: .distantPast ..< .distantFuture) == [Self.second])
    #expect(try await store.setNote(" Kept. ", forEntry: Self.first.id) == Self.first.withNote("Kept."))
    await #expect(throws: JournalError.missing) {
      try await store.setNote("Lost.", forEntry: SequentialIDs.id(9))
    }
    try await store.delete([Self.first.id])
    #expect(try await store.count() == 1)
    #expect(try await store.ids().count == 1)
    try await store.deleteAll()
    #expect(try await store.count() == 0)
  }

  @Test
  func `it refuses saves while told to, and still reads`() async throws {
    let store = SteeredJournalStore(holding: [Self.first])
    await store.refuseSaves(true)
    await #expect(throws: JournalError.unavailable) {
      try await store.append(Self.second)
    }
    #expect(await store.entries() == [Self.first])
    await store.refuseSaves(false)
    try await store.append(Self.second)
    #expect(await store.count() == 2)
    #expect(await store.saves == 2)
  }

  @Test
  func `a held save ends when it is released, or when its task is cancelled`() async throws {
    let store = SteeredJournalStore()
    await store.holdSaves()
    try await withThrowingTaskGroup { group in
      group.addTask { try await store.append(Self.first) }
      try await waitUntil("the save is asked for") { await store.saves == 1 }
      #expect(await store.count() == 0, "held")
      group.cancelAll()
      try await group.waitForAll()
    }
    #expect(await store.count() == 1, "a cancelled save stops waiting")
    async let held: Void = store.append(Self.second)
    try await waitUntil("the second save is asked for") { await store.saves == 2 }
    #expect(await store.count() == 1, "held")
    await store.release()
    try await held
    #expect(await store.count() == 2)
  }

  // MARK: Private

  private static let first = JournalEntry.fixture(id: SequentialIDs.id(1), drawnAt: Date(timeIntervalSince1970: 0))
  private static let second = JournalEntry.fixture(
    id: SequentialIDs.id(2),
    drawnAt: Date(timeIntervalSince1970: 60),
    kind: .daily,
  )
}
