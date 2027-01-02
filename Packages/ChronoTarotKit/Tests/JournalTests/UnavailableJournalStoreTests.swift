import Foundation
import Testing
@testable import Journal

struct UnavailableJournalStoreTests {
  @Test
  func `every write fails as unopenable`() async {
    let store: any JournalStore = UnavailableJournalStore()
    await #expect(throws: JournalError.unopenable) {
      try await store.append(Entries.entry(1))
    }
  }

  @Test
  func `every read fails as unopenable`() async {
    let store: any JournalStore = UnavailableJournalStore()
    await #expect(throws: JournalError.unopenable) {
      try await store.entries()
    }
  }

  @Test
  func `every note, delete, count, ids and holding read fails as unopenable`() async {
    let store: any JournalStore = UnavailableJournalStore()
    await #expect(throws: JournalError.unopenable) {
      try await store.setNote("A note.", forEntry: Entries.id(1))
    }
    await #expect(throws: JournalError.unopenable) {
      try await store.delete([Entries.id(1)])
    }
    await #expect(throws: JournalError.unopenable) {
      try await store.deleteAll()
    }
    await #expect(throws: JournalError.unopenable) {
      try await store.count()
    }
    await #expect(throws: JournalError.unopenable) {
      try await store.ids()
    }
    await #expect(throws: JournalError.unopenable) {
      try await store.holding([Entries.id(1)])
    }
    await #expect(throws: JournalError.unopenable) {
      try await store.dailyCards(drawnIn: .distantPast ..< .distantFuture)
    }
  }

  @Test
  func `every page read fails as unopenable`() async {
    let store: any JournalStore = UnavailableJournalStore()
    await #expect(throws: JournalError.unopenable) {
      try await store.page(newestFirstFrom: 0, limit: 50)
    }
  }
}
