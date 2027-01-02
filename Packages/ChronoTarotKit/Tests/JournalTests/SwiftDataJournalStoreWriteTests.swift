import Foundation
import SwiftData
import Testing
@testable import Journal

/// The SwiftData store's notes and deletes: each in a context of its own,
/// all or none, kept across a relaunch, and holding reads only the rows
/// asked about (docs/adr/0024, re: #182).
struct SwiftDataJournalStoreWriteTests {
  /// A note, a delete or a delete-all whose save fails is reported and
  /// leaves nothing pending: a later read shows the journal as it was, and
  /// no later save writes the change by surprise (docs/adr/0024).
  @Test
  func `a note or delete whose save fails is reported as unavailable and changes nothing`() async throws {
    try await Entries.inDirectory { directory in
      let kept = [
        Entries.entry(1, drawnAt: Date(timeIntervalSince1970: 0), note: "Old."),
        Entries.entry(2, drawnAt: Date(timeIntervalSince1970: 60)),
      ]
      let writable = try SwiftDataJournalStore.onDisk(in: directory)
      for entry in kept {
        try await writable.append(entry)
      }
      let store = try SwiftDataJournalStore(opening: ModelConfiguration(
        schema: SwiftDataJournalStore.schema,
        url: directory.appending(path: SwiftDataJournalStore.fileName),
        allowsSave: false,
        cloudKitDatabase: .none,
      ))
      await #expect(throws: JournalError.unavailable) {
        _ = try await store.setNote("New.", forEntry: kept[0].id)
      }
      await #expect(throws: JournalError.unavailable) {
        try await store.delete([kept[1].id])
      }
      await #expect(throws: JournalError.unavailable) {
        try await store.deleteAll()
      }
      #expect(try await store.entries() == kept, "nothing that failed to save is read back")
      #expect(try await store.count() == 2)
      try await writable.append(Entries.entry(3, drawnAt: Date(timeIntervalSince1970: 120)))
      #expect(
        try await SwiftDataJournalStore.onDisk(in: directory).entries().prefix(2) == kept[...],
        "nor written later",
      )
    }
  }

  /// Notes and deletes reach the file: a store opened again on it, as a
  /// relaunch would, reads them, and nothing else changed (NFR-9).
  @Test
  func `notes and deletes persist across a relaunch`() async throws {
    try await Entries.inDirectory { directory in
      let entries = (1 ... 3).map { Entries.entry(UInt8($0), drawnAt: Date(timeIntervalSince1970: Double($0) * 60)) }
      do {
        let store = try SwiftDataJournalStore.onDisk(in: directory)
        try await store.insertInBulk(entries)
        _ = try await store.setNote("Remembered.", forEntry: entries[0].id)
        try await store.delete([entries[1].id])
      }
      let relaunched = try SwiftDataJournalStore.onDisk(in: directory)
      #expect(try await relaunched.entries() == [entries[0].withNote("Remembered."), entries[2]])
      try await relaunched.deleteAll()
      #expect(try await SwiftDataJournalStore.onDisk(in: directory).entries().isEmpty)
    }
  }

  /// A row this version does not know does not stop Select All, since its id
  /// is read without making an entry of it (re: #279).
  @Test
  func `ids answers for a row this version cannot read`() async throws {
    let store = try SwiftDataJournalStore.inMemory()
    try await store.insertRaw(Entries.StoredNames(cardID: "major.99", orientation: "upright", kind: "ordinary"))
    #expect(try await store.ids() == [Entries.id(1)])
  }

  /// Holding reads only the rows asked about, never the whole journal
  /// (re: #182).
  @Test
  func `holding maps only the rows asked about`() async throws {
    let store = try SwiftDataJournalStore.inMemory()
    let entries = Entries.many(200)
    try await store.insertInBulk(entries)
    let before = await store.rowsMapped
    let held = try await store.holding([entries[3].id, entries[150].id])
    #expect(Set(held.map(\.id)) == [entries[3].id, entries[150].id])
    #expect(await store.rowsMapped - before == 2)
  }
}
