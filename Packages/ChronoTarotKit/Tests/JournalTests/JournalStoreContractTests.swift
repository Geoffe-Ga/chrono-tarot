import Foundation
import TarotCore
import Testing
@testable import Journal

/// What every ``JournalStore`` promises, run against each store the app and
/// the tests use, so the two never disagree.
struct JournalStoreContractTests {
  /// The stores the contract is checked against.
  enum Kind: CaseIterable {
    case inMemory
    case swiftData

    // MARK: Internal

    /// A new, empty store of this kind.
    func make() throws -> any JournalStore {
      switch self {
      case .inMemory: InMemoryJournalStore()
      case .swiftData: try SwiftDataJournalStore.inMemory()
      }
    }

    /// A new store of this kind holding `entries`, saved in bulk: the
    /// SwiftData store in one save, not one per entry.
    func make(holding entries: [JournalEntry]) async throws -> any JournalStore {
      switch self {
      case .inMemory:
        let store = InMemoryJournalStore()
        for entry in entries {
          try await store.append(entry)
        }
        return store

      case .swiftData:
        let store = try SwiftDataJournalStore.inMemory()
        try await store.insertInBulk(entries)
        return store
      }
    }
  }

  /// A journal never loses an entry silently: a second entry with an id
  /// already saved is refused, and the first stays exactly as it was.
  @Test(arguments: Kind.allCases)
  func `an entry with an id already saved is refused, and the saved entry is kept`(kind: Kind) async throws {
    let store = try kind.make()
    let first = Entries.entry(1, note: "The first.")
    let second = Entries.entry(1, position: CardPosition.allCases[3], orientation: .reversed, note: "Not this.")
    try await store.append(first)
    await #expect(throws: JournalError.duplicate) {
      try await store.append(second)
    }
    #expect(try await store.entries() == [first])
  }

  @Test(arguments: Kind.allCases)
  func `entries with different ids are all kept, oldest first`(kind: Kind) async throws {
    let store = try kind.make()
    let late = Entries.entry(1, drawnAt: Date(timeIntervalSince1970: 60))
    let early = Entries.entry(2, drawnAt: Date(timeIntervalSince1970: 0))
    try await store.append(late)
    try await store.append(early)
    #expect(try await store.entries() == [early, late])
  }

  /// Pages read newest first, one after another, give back the whole
  /// journal in exactly the reverse of ``JournalStore/entries()``: no entry
  /// skipped and none twice. Entries drawn at the same instant whose ids
  /// differ in their first byte check that the SwiftData store orders ids
  /// as Swift's `UUID <` does, which a last-byte difference cannot tell
  /// (docs/SPEC.md 8.6).
  @Test(arguments: Kind.allCases)
  func `consecutive pages are the journal newest first, with no gap and no repeat`(kind: Kind) async throws {
    let store = try kind.make()
    let instant = Date(timeIntervalSince1970: 500)
    let entries = [
      Entries.entry(1, drawnAt: Date(timeIntervalSince1970: 100)),
      Entries.entry(2, id: Entries.id(high: 0x80, low: 0x01), drawnAt: instant),
      Entries.entry(3, id: Entries.id(high: 0x7F, low: 0xFF), drawnAt: instant),
      Entries.entry(4, id: Entries.id(high: 0xFF, low: 0x00), drawnAt: instant),
      Entries.entry(5, id: Entries.id(high: 0x01, low: 0x02), drawnAt: instant),
      Entries.entry(6, drawnAt: Date(timeIntervalSince1970: 900)),
      Entries.entry(7, drawnAt: Date(timeIntervalSince1970: 0)),
    ]
    for entry in entries {
      try await store.append(entry)
    }
    var paged: [JournalEntry] = []
    for offset in stride(from: 0, to: entries.count, by: 3) {
      let page = try await store.page(newestFirstFrom: offset, limit: 3)
      #expect(page.count <= 3)
      paged += page
    }
    #expect(paged == entries.sorted { $1.precedes($0) })
    #expect(try await paged == Array(store.entries().reversed()))
    #expect(paged.map(\.id).prefix(5) == [
      Entries.id(6),
      Entries.id(high: 0xFF, low: 0x00),
      Entries.id(high: 0x80, low: 0x01),
      Entries.id(high: 0x7F, low: 0xFF),
      Entries.id(high: 0x01, low: 0x02),
    ])
  }

  @Test(arguments: Kind.allCases)
  func `a page past the end, or of no entries, is empty and does not fail`(kind: Kind) async throws {
    let store = try kind.make()
    try await store.append(Entries.entry(1))
    #expect(try await store.page(newestFirstFrom: 1, limit: 10).isEmpty)
    #expect(try await store.page(newestFirstFrom: 5, limit: 10).isEmpty)
    #expect(try await store.page(newestFirstFrom: 0, limit: 0).isEmpty)
    #expect(try await store.page(newestFirstFrom: 0, limit: -1).isEmpty)
    #expect(
      try await store.page(newestFirstFrom: -3, limit: 10) == [Entries.entry(1)],
      "an offset before the start reads from the start",
    )
  }

  /// FR-JRN-2: 5,000 entries, read a page at a time. Every page holds at
  /// most its limit, and together they are every entry once, newest first.
  @Test(arguments: Kind.allCases)
  func `five thousand entries page through in full, never more than a page at a time`(kind: Kind) async throws {
    let entries = Entries.many(5000)
    let store = try await kind.make(holding: entries)
    let limit = 50
    var paged: [JournalEntry] = []
    for offset in stride(from: 0, through: entries.count, by: limit) {
      let page = try await store.page(newestFirstFrom: offset, limit: limit)
      #expect(page.count <= limit)
      paged += page
    }
    #expect(paged.count == 5000)
    #expect(Set(paged.map(\.id)).count == 5000)
    #expect(paged == entries.sorted { $1.precedes($0) })
  }
}
