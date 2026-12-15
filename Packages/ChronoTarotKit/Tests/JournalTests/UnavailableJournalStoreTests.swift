import Testing
@testable import Journal

struct UnavailableJournalStoreTests {
  @Test
  func `every write fails as unavailable`() async {
    let store: any JournalStore = UnavailableJournalStore()
    await #expect(throws: JournalError.unavailable) {
      try await store.append(Entries.entry(1))
    }
  }

  @Test
  func `every read fails as unavailable`() async {
    let store: any JournalStore = UnavailableJournalStore()
    await #expect(throws: JournalError.unavailable) {
      try await store.entries()
    }
  }

  @Test
  func `every note, delete, count and holding read fails as unavailable`() async {
    let store: any JournalStore = UnavailableJournalStore()
    await #expect(throws: JournalError.unavailable) {
      try await store.setNote("A note.", forEntry: Entries.id(1))
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.delete([Entries.id(1)])
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.deleteAll()
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.count()
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.holding([Entries.id(1)])
    }
  }

  @Test
  func `every page read fails as unavailable`() async {
    let store: any JournalStore = UnavailableJournalStore()
    await #expect(throws: JournalError.unavailable) {
      try await store.page(newestFirstFrom: 0, limit: 50)
    }
  }
}
