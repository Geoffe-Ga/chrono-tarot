import Foundation
import TarotCore
import Testing
@testable import Journal

/// What every ``JournalStore`` promises about changing the journal: notes,
/// deletes, the count, and which entries it holds, run against each store
/// the app and the tests use (FR-JRN-4 to FR-JRN-7).
struct JournalStoreWriteContractTests {
  typealias Kind = JournalStoreContractTests.Kind

  // MARK: Notes (FR-JRN-4)

  /// A note is set, replaced and cleared through the store, and each call
  /// returns the entry as it is now saved.
  @Test(arguments: Kind.allCases)
  func `a note is set, replaced and cleared, and each change is read back`(kind: Kind) async throws {
    let entry = Entries.entry(1)
    let store = try await kind.make(holding: [entry])
    // Read first, so a store that answers reads from what it read before
    // would show the old note.
    #expect(try await store.entries() == [entry])
    let set = try await store.setNote("First thoughts.", forEntry: entry.id)
    #expect(set == entry.withNote("First thoughts."))
    #expect(try await store.entries() == [set])
    let replaced = try await store.setNote("Second thoughts.", forEntry: entry.id)
    #expect(try await store.entries().map(\.note) == ["Second thoughts."])
    #expect(replaced.note == "Second thoughts.")
    let cleared = try await store.setNote(nil, forEntry: entry.id)
    #expect(cleared == entry)
    #expect(try await store.entries() == [entry])
    #expect(try await store.page(newestFirstFrom: 0, limit: 1) == [entry])
  }

  /// The store cleans every note it keeps, so the 500-character limit holds
  /// for every caller (docs/SPEC.md 8.6).
  @Test(arguments: Kind.allCases)
  func `the note kept is the cleaned one, at most 500 characters, and a blank note is none`(kind: Kind) async throws {
    let entry = Entries.entry(1, note: "Was here.")
    let store = try await kind.make(holding: [entry])
    let saved = try await store.setNote("  hi\u{0007}\n\n\n\nthere  ", forEntry: entry.id)
    #expect(saved.note == "hi\n\nthere")
    let long = try await store.setNote(String(repeating: "a", count: 600), forEntry: entry.id)
    #expect(long.note?.count == 500)
    #expect(try await store.entries().first?.note?.count == 500)
    let blank = try await store.setNote(" \n\t ", forEntry: entry.id)
    #expect(blank.note == nil)
    #expect(try await store.entries().first?.note == nil)
  }

  /// A note for an entry the journal does not hold, such as one deleted
  /// while its editor was open, is refused, and nothing is written.
  @Test(arguments: Kind.allCases)
  func `a note for an entry the journal does not hold is refused as missing`(kind: Kind) async throws {
    let held = Entries.entry(1, note: "Kept.")
    let store = try await kind.make(holding: [held])
    await #expect(throws: JournalError.missing) {
      try await store.setNote("Lost.", forEntry: Entries.id(9))
    }
    #expect(try await store.entries() == [held])
  }

  /// Changing a note changes nothing else: every other field of the entry,
  /// every other entry, and the journal's order stay as they were.
  @Test(arguments: Kind.allCases)
  func `a note changes only its own entry's note`(kind: Kind) async throws {
    let entries = [
      Entries.entry(1, drawnAt: Date(timeIntervalSince1970: 0), note: "One."),
      Entries.entry(2, orientation: .reversed, drawnAt: Date(timeIntervalSince1970: 60), kind: .daily),
      Entries.entry(3, drawnAt: Date(timeIntervalSince1970: 120), note: "Three."),
    ]
    let store = try await kind.make(holding: entries)
    _ = try await store.setNote("Two.", forEntry: entries[1].id)
    #expect(try await store.entries() == [entries[0], entries[1].withNote("Two."), entries[2]])
    #expect(try await store.count() == 3)
  }

  // MARK: Deletes (FR-JRN-5 to FR-JRN-7)

  /// Deleting by id removes exactly the entries named, all at once, and the
  /// rest stay in the journal's order (FR-JRN-5, FR-JRN-6).
  @Test(arguments: Kind.allCases)
  func `deleting some entries removes exactly those and keeps the rest in order`(kind: Kind) async throws {
    let entries = (1 ... 4).map { Entries.entry(UInt8($0), drawnAt: Date(timeIntervalSince1970: Double($0) * 60)) }
    let store = try await kind.make(holding: entries)
    #expect(try await store.entries() == entries)
    try await store.delete([entries[1].id, entries[3].id])
    #expect(try await store.entries() == [entries[0], entries[2]])
    #expect(try await store.count() == 2)
  }

  /// An id the journal does not hold is ignored, and an empty set deletes
  /// nothing; neither throws.
  @Test(arguments: Kind.allCases)
  func `deleting ids the journal does not hold, or none, changes nothing`(kind: Kind) async throws {
    let entries = [
      Entries.entry(1, drawnAt: Date(timeIntervalSince1970: 0)),
      Entries.entry(2, drawnAt: Date(timeIntervalSince1970: 60)),
    ]
    let store = try await kind.make(holding: entries)
    try await store.delete([Entries.id(9)])
    try await store.delete([])
    #expect(try await store.entries() == entries)
    try await store.delete([entries[0].id, Entries.id(9)])
    #expect(try await store.entries() == [entries[1]])
  }

  /// Deleting all leaves the journal empty, and it still takes new entries.
  @Test(arguments: Kind.allCases)
  func `deleting all empties the journal, and a later save works`(kind: Kind) async throws {
    let store = try await kind.make(holding: Entries.many(120))
    #expect(try await store.count() == 120)
    try await store.deleteAll()
    #expect(try await store.entries().isEmpty)
    #expect(try await store.count() == 0)
    try await store.deleteAll()
    try await store.append(Entries.entry(1))
    #expect(try await store.entries() == [Entries.entry(1)])
  }

  /// A deleted entry takes no note, as an editor left open on it would try.
  @Test(arguments: Kind.allCases)
  func `a deleted entry's note is refused as missing`(kind: Kind) async throws {
    let entry = Entries.entry(1)
    let store = try await kind.make(holding: [entry])
    try await store.delete([entry.id])
    await #expect(throws: JournalError.missing) {
      try await store.setNote("Too late.", forEntry: entry.id)
    }
    #expect(try await store.entries().isEmpty)
  }

  // MARK: Counting and holding

  @Test(arguments: Kind.allCases)
  func `the count is every entry the journal holds`(kind: Kind) async throws {
    let store = try kind.make()
    #expect(try await store.count() == 0)
    for entry in Entries.many(7) {
      try await store.append(entry)
    }
    #expect(try await store.count() == 7)
  }

  /// The ids Select All chooses are every entry's, and keep up with what is
  /// saved and deleted (re: #279).
  @Test(arguments: Kind.allCases)
  func `ids answers the id of every entry the journal holds now`(kind: Kind) async throws {
    let entries = Entries.many(120)
    let store = try await kind.make(holding: entries)
    #expect(try await store.ids() == Set(entries.map(\.id)))
    let later = Entries.entry(9)
    try await store.append(later)
    try await store.delete([entries[0].id])
    #expect(try await store.ids() == Set(entries.dropFirst().map(\.id) + [later.id]))
    try await store.deleteAll()
    #expect(try await store.ids().isEmpty)
  }

  /// Select All in a journal of 5,000, then Delete: every id in one delete,
  /// which leaves the one entry saved meanwhile (FR-JRN-2, re: #279).
  @Test(arguments: Kind.allCases)
  func `five thousand ids are read and deleted at once, and an entry saved between stays`(kind: Kind) async throws {
    let entries = Entries.many(5000)
    let store = try await kind.make(holding: entries)
    let chosen = try await store.ids()
    #expect(chosen.count == 5000)
    let later = Entries.entry(9)
    try await store.append(later)
    try await store.delete(chosen)
    #expect(try await store.entries() == [later])
  }

  /// Which of some ids the journal still holds, as saved now, oldest first,
  /// read without the rest of the journal (re: #182).
  @Test(arguments: Kind.allCases)
  func `holding answers the entries among some ids, as saved now, oldest first`(kind: Kind) async throws {
    let entries = (1 ... 3).map { Entries.entry(UInt8($0), drawnAt: Date(timeIntervalSince1970: Double($0) * 60)) }
    let store = try await kind.make(holding: entries)
    #expect(try await store.holding([entries[2].id]) == [entries[2]])
    _ = try await store.setNote("Changed.", forEntry: entries[2].id)
    let held = try await store.holding([entries[2].id, entries[0].id, Entries.id(9)])
    #expect(held == [entries[0], entries[2].withNote("Changed.")])
    #expect(try await store.holding([]).isEmpty)
  }

  /// The cards of the day drawn in a span: never an ordinary draw, never one
  /// at the span's end or outside it, oldest first (FR-DAY-1).
  @Test(arguments: Kind.allCases)
  func `dailyCards answers the cards of the day drawn in a span, and nothing else`(kind: Kind) async throws {
    let day = 86400.0
    let daily = [3.0, 1, 2, 0].map { place in
      Entries.entry(UInt8(place) + 1, drawnAt: Date(timeIntervalSince1970: place * day), kind: .daily)
    }
    let ordinary = Entries.entry(9, drawnAt: Date(timeIntervalSince1970: 1.5 * day))
    let store = try await kind.make(holding: daily + [ordinary])
    let span = Date(timeIntervalSince1970: day) ..< Date(timeIntervalSince1970: 3 * day)
    #expect(try await store.dailyCards(drawnIn: span) == [daily[1], daily[2]])
    try await store.delete([daily[1].id])
    #expect(try await store.dailyCards(drawnIn: span) == [daily[2]], "a deleted card is gone")
  }
}
