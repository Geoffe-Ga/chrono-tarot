import Foundation
import SwiftData
import TarotCore
import Testing
@testable import Journal

// MARK: - SwiftDataJournalStoreTests

/// The journal the app keeps (docs/SPEC.md 8.6, DATA-4). Most tests use a
/// store in memory (QE-7); the ones about a relaunch, the file and a store
/// that cannot be opened use a directory of their own.
struct SwiftDataJournalStoreTests {
  @Test
  func `a new store has no entries`() async throws {
    let store: any JournalStore = try SwiftDataJournalStore.inMemory()
    #expect(try await store.entries().isEmpty)
  }

  /// Every field of 8.6 comes back as it was saved: the snapshot of the
  /// deck's name, the card's title and meaning, the zone, the kind and the
  /// note (FR-JRN-10).
  @Test(arguments: [
    Entries.entry(1),
    Entries.entry(2, position: CardPosition.allCases[0], orientation: .reversed, kind: .daily, note: "A good day."),
    Entries.entry(3, position: CardPosition.allCases[77], kind: .ordinary, note: ""),
  ])
  func `an entry round-trips with every field of its snapshot`(entry: JournalEntry) async throws {
    let store = try SwiftDataJournalStore.inMemory()
    try await store.append(entry)
    let saved = try #require(try await store.entries().first)
    #expect(saved == entry)
    #expect(saved.deckName == "Fixture Deck")
    #expect(saved.timeZoneID == "Pacific/Auckland")
    #expect(saved.meaning == entry.meaning)
    #expect(saved.kind == entry.kind)
    #expect(saved.note == entry.note)
  }

  @Test
  func `entries come back oldest first, whatever order they were saved in`() async throws {
    let store = try SwiftDataJournalStore.inMemory()
    let newest = Entries.entry(1, drawnAt: Date(timeIntervalSince1970: 300))
    let oldest = Entries.entry(2, drawnAt: Date(timeIntervalSince1970: 100))
    let middle = Entries.entry(3, drawnAt: Date(timeIntervalSince1970: 200))
    for entry in [newest, oldest, middle] {
      try await store.append(entry)
    }
    #expect(try await store.entries() == [oldest, middle, newest])
  }

  @Test
  func `entries drawn at the same instant come back in order of id`() async throws {
    let store = try SwiftDataJournalStore.inMemory()
    let entries = [Entries.entry(9), Entries.entry(2), Entries.entry(5)]
    for entry in entries {
      try await store.append(entry)
    }
    #expect(try await store.entries().map(\.id) == [Entries.id(2), Entries.id(5), Entries.id(9)])
  }

  /// FR-JRN-2: a page fetches only its own rows, so reading the newest page
  /// of a long journal maps a page of rows, not the whole journal.
  @Test(arguments: [(0, 50), (4950, 50), (7, 1)])
  func `a page's fetch asks the store for that page's rows alone, newest first`(offset: Int, limit: Int) {
    let descriptor = SwiftDataJournalStore.pageDescriptor(offset: offset, limit: limit)
    #expect(descriptor.fetchOffset == offset)
    #expect(descriptor.fetchLimit == limit)
    #expect(descriptor.sortBy == [
      SortDescriptor(\JournalSchema.Entry.drawnAt, order: .reverse),
      SortDescriptor(\JournalSchema.Entry.id, order: .reverse),
    ])
  }

  /// FR-JRN-2, end to end: reading a page maps that page's rows and no
  /// others, so a page of a 120-entry journal costs twenty rows, not 120.
  @Test(arguments: [(0, 20), (100, 50), (119, 5)])
  func `reading a page maps only that page's rows`(offset: Int, limit: Int) async throws {
    let store = try SwiftDataJournalStore.inMemory()
    for entry in Entries.many(120) {
      try await store.append(entry)
    }
    let before = await store.rowsMapped

    let page = try await store.page(newestFirstFrom: offset, limit: limit)

    #expect(page.count == min(limit, 120 - offset))
    #expect(await store.rowsMapped - before == page.count)
  }

  @Test
  func `a page of a row this version cannot read is reported as unreadable`() async throws {
    let store = try SwiftDataJournalStore.inMemory()
    try await store.insertRaw(Entries.StoredNames(cardID: "major.99", orientation: "upright", kind: "ordinary"))
    await #expect(throws: JournalError.unreadable) {
      try await store.page(newestFirstFrom: 0, limit: 10)
    }
  }

  @Test
  func `two stores in memory share nothing`() async throws {
    let first = try SwiftDataJournalStore.inMemory()
    let second = try SwiftDataJournalStore.inMemory()
    try await first.append(Entries.entry(1))
    #expect(try await second.entries().isEmpty)
    #expect(try await first.entries().count == 1)
  }

  /// What the Journal lists after a relaunch: a second store opened on the
  /// same directory reads what the first one saved.
  @Test
  func `a store opened again on the same directory reads what was saved, as a relaunch would`() async throws {
    try await Entries.inDirectory { directory in
      let saved = [Entries.entry(1), Entries.entry(2, orientation: .reversed, kind: .daily, note: "Kept.")]
      do {
        let store = try SwiftDataJournalStore.onDisk(in: directory)
        for entry in saved {
          try await store.append(entry)
        }
      }
      let relaunched = try SwiftDataJournalStore.onDisk(in: directory)
      #expect(try await relaunched.entries() == saved)
    }
  }

  @Test
  func `a store on disk makes its directory and keeps its file there`() async throws {
    try await Entries.inDirectory { directory in
      let nested = directory.appending(path: "Library/Application Support", directoryHint: .isDirectory)
      let store = try SwiftDataJournalStore.onDisk(in: nested)
      try await store.append(Entries.entry(1))
      let file = nested.appending(path: SwiftDataJournalStore.fileName)
      #expect(FileManager.default.fileExists(atPath: file.path(percentEncoded: false)))
      #expect(SwiftDataJournalStore.fileName == "Journal.store")
    }
  }

  /// NFR-9: a store that cannot be opened is reported, and its file is left
  /// exactly as it was, never deleted or reset.
  @Test
  func `a store that cannot be opened is reported as unopenable and its file is left untouched`() async throws {
    try await Entries.inDirectory { directory in
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let file = directory.appending(path: SwiftDataJournalStore.fileName)
      let garbage = Data("This is not a journal, and it is the wearer's file.".utf8)
      try garbage.write(to: file)
      let before = try Entries.fingerprint(of: directory)
      // Every launch tries the file again, and none of them changes it.
      for _ in 1 ... 2 {
        #expect(throws: JournalError.unopenable) {
          try SwiftDataJournalStore.onDisk(in: directory)
        }
      }
      #expect(try Data(contentsOf: file) == garbage)
      // The same files, each with the same size and SHA-256: none was
      // rewritten, and nothing, such as a fresh store, was made beside them.
      #expect(try Entries.fingerprint(of: directory) == before)
    }
  }

  @Test
  func `a directory that cannot be made is reported as unopenable`() async throws {
    try await Entries.inDirectory { directory in
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let blocker = directory.appending(path: "file")
      try Data("a file, not a directory".utf8).write(to: blocker)
      #expect(throws: JournalError.unopenable) {
        try SwiftDataJournalStore.onDisk(in: blocker.appending(path: "journal", directoryHint: .isDirectory))
      }
    }
  }

  /// A save that fails is reported and leaves nothing pending, so a later
  /// read does not show the entry as if it had been saved.
  @Test
  func `a save that fails is reported as unavailable and leaves no entry behind`() async throws {
    try await Entries.inDirectory { directory in
      let kept = Entries.entry(1)
      try await SwiftDataJournalStore.onDisk(in: directory).append(kept)
      // The same file, opened read-only, so every save fails.
      let store = try SwiftDataJournalStore(opening: ModelConfiguration(
        schema: SwiftDataJournalStore.schema,
        url: directory.appending(path: SwiftDataJournalStore.fileName),
        allowsSave: false,
        cloudKitDatabase: .none,
      ))
      await #expect(throws: JournalError.unavailable) {
        try await store.append(Entries.entry(2))
      }
      #expect(try await store.entries() == [kept], "the entry that failed to save is not read back")
      #expect(try await SwiftDataJournalStore.onDisk(in: directory).entries() == [kept], "nor written later")
    }
  }

  /// A row this version cannot read is reported, not skipped and not
  /// deleted (NFR-9).
  @Test(arguments: [
    Entries.StoredNames(cardID: "major.99", orientation: "upright", kind: "ordinary"),
    Entries.StoredNames(cardID: "major.0", orientation: "sideways", kind: "ordinary"),
    Entries.StoredNames(cardID: "major.0", orientation: "upright", kind: "weekly"),
  ])
  func `a stored row naming an unknown card, orientation or kind is reported as unreadable`(
    names: Entries.StoredNames,
  ) async throws {
    let store = try SwiftDataJournalStore.inMemory()
    try await store.insertRaw(names)
    await #expect(throws: JournalError.unreadable) {
      try await store.entries()
    }
    #expect(try await store.rowCount() == 1, "the row stays where it is")
  }
}

extension SwiftDataJournalStore {
  /// Saves a row directly, bypassing ``JournalRecord``, as a newer or
  /// damaged version might have written it.
  func insertRaw(_ names: Entries.StoredNames) throws {
    modelContext.insert(JournalSchema.Entry(
      id: Entries.id(1),
      drawnAt: Date(timeIntervalSince1970: 0),
      timeZoneID: "UTC",
      deckID: "fixture-deck",
      cardID: names.cardID,
      orientation: names.orientation,
      deckName: "Fixture Deck",
      cardTitle: "The Fool",
      meaning: "Beginnings.",
      kind: names.kind,
      note: nil,
    ))
    try modelContext.save()
  }

  /// Saves `entries` in one save, as a long-used journal would hold them,
  /// so a test can fill the store without a save per entry.
  func insertInBulk(_ entries: [JournalEntry]) throws {
    for entry in entries {
      modelContext.insert(JournalRecord.row(for: entry))
    }
    try modelContext.save()
  }

  /// How many rows the store holds, read without converting them.
  func rowCount() throws -> Int {
    try modelContext.fetchCount(FetchDescriptor<JournalSchema.Entry>())
  }
}
