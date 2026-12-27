import Foundation
import TarotCore
import Testing
@testable import Journal

/// The widget extension's read of the shared journal (docs/adr/0033): it sees
/// what the app saved, and never makes, migrates or changes a store.
struct JournalReaderTests {
  // MARK: Internal

  /// A file in the journal's place that this version cannot open.
  enum Unopenable: CaseIterable {
    case newer
    case unplanned
    case damaged

    // MARK: Internal

    func write(at url: URL) throws {
      switch self {
      case .newer: try NewerSchema.writeStore(at: url)
      case .unplanned: try UnplannedSchema.writeStore(at: url)
      case .damaged: try Data("not a journal".utf8).write(to: url)
      }
    }
  }

  @Test
  func `the reader answers the cards of the day the app saved, while the app has the journal open`() async throws {
    try await Entries.inDirectory { directory in
      let store = try SwiftDataJournalStore.onDisk(in: directory)
      let reader = JournalReader(directory: directory)
      #expect(try reader.dailyCards(drawnIn: Self.allTime).isEmpty)
      let daily = Entries.entry(1, orientation: .reversed, kind: .daily, note: "Mine.")
      try await store.append(Entries.entry(2))
      try await store.append(daily)
      #expect(try reader.dailyCards(drawnIn: Self.allTime) == [daily], "only the daily card, once it is saved")
      #expect(try reader.dailyCards(drawnIn: daily.drawnAt.addingTimeInterval(1) ..< .distantFuture).isEmpty)
      try await store.delete([daily.id])
      #expect(try reader.dailyCards(drawnIn: Self.allTime).isEmpty, "a card deleted since is gone")
    }
  }

  /// The app may have been closed with its log not yet written into the
  /// store, and no other process keeps the log's index alive.
  @Test
  func `the reader sees entries still in the write-ahead log of a store no one has open`() async throws {
    try await Entries.inDirectory { live in
      try await Entries.inDirectory { left in
        let store = try SwiftDataJournalStore.onDisk(in: live)
        let daily = Entries.entry(1, kind: .daily)
        try await store.append(daily)
        try FileManager.default.createDirectory(at: left, withIntermediateDirectories: true)
        for file in SwiftDataJournalStore.storeFiles(in: live).prefix(2) {
          try FileManager.default.copyItem(at: file, to: left.appending(path: file.lastPathComponent))
        }
        #expect(try JournalReader(directory: left).dailyCards(drawnIn: Self.allTime) == [daily])
      }
    }
  }

  /// The app has quit, so only the files it left are there to read.
  @Test
  func `reading a journal the app has closed changes no byte of it`() async throws {
    try await Entries.inDirectory { directory in
      let daily = Entries.entry(1, kind: .daily)
      try await Self.save(daily, in: directory)
      let before = try Self.stored(in: directory)
      #expect(try JournalReader(directory: directory).dailyCards(drawnIn: Self.allTime) == [daily])
      #expect(try Self.stored(in: directory) == before)
    }
  }

  /// SQLite cannot open a store of this kind read-only without its log
  /// beside it, and making the log would be a write. The app always leaves
  /// the log there, and makes a missing one at its next launch; until then
  /// the reader says it does not know, and changes nothing.
  @Test
  func `a journal whose write-ahead log is missing is unopenable, not empty, and left as it is`() async throws {
    try await Entries.inDirectory { directory in
      try JournalV1Fixture.copy(to: directory)
      let before = try Entries.fingerprint(of: directory)
      #expect(throws: JournalError.unopenable) {
        try JournalReader(directory: directory).dailyCards(drawnIn: Self.allTime)
      }
      #expect(try Self.stored(in: directory) == before)
    }
  }

  @Test
  func `a journal never made holds no card, and the reader does not make it`() async throws {
    try await Entries.inDirectory { directory in
      #expect(try JournalReader(directory: directory).dailyCards(drawnIn: Self.allTime).isEmpty)
      #expect(!FileManager.default.fileExists(atPath: directory.path(percentEncoded: false)))
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      #expect(try JournalReader(directory: directory).dailyCards(drawnIn: Self.allTime).isEmpty)
      #expect(try FileManager.default.contentsOfDirectory(atPath: directory.path(percentEncoded: false)).isEmpty)
    }
  }

  @Test
  func `with no App Group container the reader fails rather than say there is no card`() {
    #expect(throws: JournalError.unopenable) {
      try JournalReader(directory: nil).dailyCards(drawnIn: Self.allTime)
    }
  }

  /// A file in the way of the journal's directory: whether a journal exists
  /// cannot be told, so it is not said to be missing.
  @Test
  func `a journal that cannot be looked for is not a journal with no card`() async throws {
    try await Entries.inDirectory { directory in
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let blocked = directory.appending(path: "blocked")
      try Data().write(to: blocked)
      #expect(throws: JournalError.unopenable) {
        try JournalReader(directory: blocked).dailyCards(drawnIn: Self.allTime)
      }
    }
  }

  @Test(arguments: Unopenable.allCases)
  func `a journal of another schema, or no journal at all, is unopenable and left as it is`(
    kind: Unopenable,
  ) async throws {
    try await Entries.inDirectory { directory in
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      try kind.write(at: directory.appending(path: SwiftDataJournalStore.fileName))
      let before = try Self.stored(in: directory)
      #expect(throws: JournalError.unopenable) {
        try JournalReader(directory: directory).dailyCards(drawnIn: Self.allTime)
      }
      #expect(try Self.stored(in: directory) == before)
    }
  }

  @Test
  func `a daily card this version cannot read is reported, not left out`() async throws {
    try await Entries.inDirectory { directory in
      let store = try SwiftDataJournalStore.onDisk(in: directory)
      try await store.insertRaw(Entries.StoredNames(cardID: "major.99", orientation: "upright", kind: "daily"))
      #expect(throws: JournalError.unreadable) {
        try JournalReader(directory: directory).dailyCards(drawnIn: Self.allTime)
      }
    }
  }

  @Test
  func `the app and the widget open the store in one place`() {
    let container = URL(filePath: "/container", directoryHint: .isDirectory)
    let directory = JournalLocation.directory(inContainer: container)
    #expect(directory.path(percentEncoded: false) == "/container/Library/Application Support/")
    #expect(JournalLocation.appGroup == "group.com.creekmasons.ChronoTarot")
  }

  // MARK: Private

  private static let allTime = Date.distantPast ..< Date.distantFuture

  /// Saves `entry` as the app would, and closes the store.
  private static func save(_ entry: JournalEntry, in directory: URL) async throws {
    let store = try SwiftDataJournalStore.onDisk(in: directory)
    try await store.append(entry)
  }

  /// The fingerprint of `directory`, less the empty write-ahead log SQLite
  /// makes beside a store whoever opens it.
  private static func stored(in directory: URL) throws -> [String: String] {
    try Entries.fingerprint(of: directory).filter { !($0.key.hasSuffix("-wal") && $0.value.hasPrefix("0 ")) }
  }
}
