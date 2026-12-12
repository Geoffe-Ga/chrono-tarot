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
}
