import Foundation
import Journal
import TarotCore
import Testing
@testable import TestSupport

struct TestSupportTests {
  @Test
  func `the same seed gives the same sequence`() {
    var first = SeededGenerator(seed: 7)
    var second = SeededGenerator(seed: 7)
    let firstValues = (0 ..< 4).map { _ in first.next() }
    let secondValues = (0 ..< 4).map { _ in second.next() }
    #expect(firstValues == secondValues)
  }

  @Test
  func `different seeds give different sequences`() {
    var first = SeededGenerator(seed: 7)
    var second = SeededGenerator(seed: 8)
    #expect(first.next() != second.next())
  }

  @Test
  func `seed zero gives the published SplitMix64 sequence`() {
    var generator = SeededGenerator(seed: 0)
    let values = (0 ..< 3).map { _ in generator.next() }
    #expect(values == [0xE220_A839_7B1D_CDAF, 0x6E78_9E6A_A1B9_65F4, 0x06C4_5D18_8009_454F])
  }

  @Test
  func `sequential ids count from one, in order, and never repeat`() {
    let ids = SequentialIDs()
    let issued = (0 ..< 3).map { _ in ids.next() }
    #expect(issued == [SequentialIDs.id(1), SequentialIDs.id(2), SequentialIDs.id(3)])
    #expect(Set(issued).count == 3)
    #expect(SequentialIDs.id(258).uuidString == "00000000-0000-0000-0000-000000000102")
  }

  @Test
  func `a fixture entry is an ordinary draw of the Fool from the fixture deck, with no note`() {
    let entry = JournalEntry.fixture()
    #expect(entry.id == SequentialIDs.id(1))
    #expect(entry.position == CardPosition.allCases[0])
    #expect(entry.orientation == .upright)
    #expect(entry.cardTitle == "The Fool")
    #expect(entry.drawnAt == Date(timeIntervalSince1970: 0))
    #expect(entry.deckName == "Fixture Deck")
    #expect(entry.deckID == "fixture-deck")
    #expect(entry.timeZoneID == "GMT")
    #expect(entry.meaning == "The meaning of The Fool.")
    #expect(entry.kind == .ordinary)
    #expect(entry.note == nil)
  }

  @Test
  func `a fixture entry takes the zone, deck and note a test names`() {
    let entry = JournalEntry.fixture(timeZoneID: "Asia/Tokyo", deckID: "another-deck", note: "A note.")
    #expect(entry.timeZoneID == "Asia/Tokyo")
    #expect(entry.deckID == "another-deck")
    #expect(entry.note == "A note.")
    #expect(entry.deckName == "Fixture Deck", "the fields not named keep their fixed values")
  }

  @Test
  func `the failing journal fails every write`() async {
    let store: any JournalStore = FailingJournalStore()
    let entry = JournalEntry.fixture()
    await #expect(throws: JournalError.unavailable) {
      try await store.append(entry)
    }
  }

  @Test
  func `the failing journal fails every read`() async {
    let store: any JournalStore = FailingJournalStore()
    await #expect(throws: JournalError.unavailable) {
      try await store.entries()
    }
  }

  @Test
  func `the recovering journal fails its first calls, then keeps what it is given`() async throws {
    let store: any JournalStore = RecoveringJournalStore(failures: 2)
    let entry = JournalEntry.fixture()
    await #expect(throws: JournalError.unavailable) {
      try await store.entries()
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.append(entry)
    }
    try await store.append(entry)
    #expect(try await store.entries() == [entry])
  }

  @Test
  func `the failing journal fails every page read`() async {
    let store: any JournalStore = FailingJournalStore()
    await #expect(throws: JournalError.unavailable) {
      try await store.page(newestFirstFrom: 0, limit: 50)
    }
  }

  @Test
  func `the recovering journal counts page reads toward its failures, then pages newest first`() async throws {
    let store: any JournalStore = RecoveringJournalStore(failures: 1)
    await #expect(throws: JournalError.unavailable) {
      try await store.page(newestFirstFrom: 0, limit: 50)
    }
    let older = JournalEntry.fixture(id: SequentialIDs.id(1), drawnAt: Date(timeIntervalSince1970: 0))
    let newer = JournalEntry.fixture(id: SequentialIDs.id(2), drawnAt: Date(timeIntervalSince1970: 60))
    try await store.append(older)
    try await store.append(newer)
    #expect(try await store.page(newestFirstFrom: 0, limit: 1) == [newer])
    #expect(try await store.page(newestFirstFrom: 1, limit: 50) == [older])
  }

  @Test
  func `the failing journal fails every note, delete, count and holding read`() async {
    let store: any JournalStore = FailingJournalStore()
    await #expect(throws: JournalError.unavailable) {
      try await store.setNote("A note.", forEntry: SequentialIDs.id(1))
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.delete([SequentialIDs.id(1)])
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.deleteAll()
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.count()
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.ids()
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.holding([SequentialIDs.id(1)])
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.dailyCards(drawnIn: .distantPast ..< .distantFuture)
    }
  }

  @Test
  func `the recovering journal answers the cards of the day oldest first, once its failures are spent`() async throws {
    let store: any JournalStore = RecoveringJournalStore(failures: 1)
    await #expect(throws: JournalError.unavailable) {
      try await store.dailyCards(drawnIn: .distantPast ..< .distantFuture)
    }
    let daily = JournalEntry.fixture(id: SequentialIDs.id(4), drawnAt: Date(timeIntervalSince1970: 90), kind: .daily)
    let earlier = JournalEntry.fixture(id: SequentialIDs.id(5), drawnAt: Date(timeIntervalSince1970: 60), kind: .daily)
    try await store.append(daily)
    try await store.append(earlier)
    #expect(try await store.dailyCards(drawnIn: .distantPast ..< .distantFuture) == [earlier, daily], "oldest first")
  }

  /// Reading every id counts toward the failures too.
  @Test
  func `the recovering journal answers every id, once its failures are spent`() async throws {
    let store: any JournalStore = RecoveringJournalStore(failures: 1)
    await #expect(throws: JournalError.unavailable) {
      try await store.ids()
    }
    try await store.append(JournalEntry.fixture(id: SequentialIDs.id(1)))
    try await store.append(JournalEntry.fixture(id: SequentialIDs.id(2)))
    #expect(try await store.ids() == [SequentialIDs.id(1), SequentialIDs.id(2)])
  }

  /// Notes, deletes, counts and holding reads share the one failure count
  /// with every other call, then behave as the journal's stores do.
  @Test
  func `the recovering journal counts notes and deletes toward its failures, then keeps them`() async throws {
    let store: any JournalStore = RecoveringJournalStore(failures: 5)
    let first = JournalEntry.fixture(id: SequentialIDs.id(1), drawnAt: Date(timeIntervalSince1970: 0))
    let second = JournalEntry.fixture(id: SequentialIDs.id(2), drawnAt: Date(timeIntervalSince1970: 60))
    await #expect(throws: JournalError.unavailable) {
      try await store.setNote("A note.", forEntry: first.id)
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.delete([first.id])
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.deleteAll()
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.count()
    }
    await #expect(throws: JournalError.unavailable) {
      try await store.holding([first.id])
    }
    try await store.append(first)
    try await store.append(second)
    #expect(try await store.setNote("  Kept.  ", forEntry: first.id) == first.withNote("Kept."))
    await #expect(throws: JournalError.missing) {
      try await store.setNote("Lost.", forEntry: SequentialIDs.id(9))
    }
    #expect(try await store.holding([first.id, SequentialIDs.id(9)]) == [first.withNote("Kept.")])
    let between = JournalEntry.fixture(id: SequentialIDs.id(3), drawnAt: Date(timeIntervalSince1970: 30))
    try await store.append(between)
    #expect(
      try await store.holding([second.id, between.id]) == [between, second],
      "held entries come oldest first, whatever order they were saved in",
    )
    try await store.delete([between.id])
    #expect(try await store.count() == 2)
    try await store.delete([first.id])
    #expect(try await store.entries() == [second])
    try await store.deleteAll()
    #expect(try await store.count() == 0)
  }
}
