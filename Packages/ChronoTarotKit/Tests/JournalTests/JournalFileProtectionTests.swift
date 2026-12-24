import Foundation
import SwiftData
import Testing
@testable import Journal

// MARK: - JournalFileProtectionTests

/// Data protection on the store (NFR-8, docs/adr/0027): the directory the
/// store is opened in is protected before the store is, and every file of
/// the store after it opens, each with the store's class; a store that
/// cannot be opened has no file protected, as it has no byte changed
/// (NFR-9). `JournalProtectionRefusalTests` covers a protection that fails.
///
/// The tests reach the one side effect through `onDisk(in:protect:)` and
/// record what the store asks for. They never read a class back from the
/// file system: the watchOS simulator records none, and not every Mac takes
/// every class. A pin of the source checks the one thing a recorder cannot
/// see, that the app's own `protect` gives the class through the file
/// system.
struct JournalFileProtectionTests {
  // MARK: Internal

  @Test
  func `the protection is the one that lets the App Group read the journal once the watch is unlocked`() {
    #expect(SwiftDataJournalStore.fileProtection == .completeUntilFirstUserAuthentication)
  }

  @Test
  func `a new store protects its directory before the store file exists, then each file of the store`() async throws {
    try await Entries.inDirectory { directory in
      var calls: [ProtectionCall] = []
      let store = try SwiftDataJournalStore.onDisk(in: directory) { url, protection in
        calls.append(ProtectionCall(url, protection, in: directory))
      }
      try await store.append(Entries.entry(1))
      let files = Self.existing(SwiftDataJournalStore.storeFiles(in: directory))
      #expect(files.map(\.lastPathComponent).contains(SwiftDataJournalStore.fileName))
      #expect(calls.map(\.url) == [directory] + files)
      #expect(calls.first?.storeExisted == false, "the directory is protected before the store is made")
      let filesAfterStore = calls.dropFirst().map(\.storeExisted)
      #expect(!filesAfterStore.contains(false), "each file is protected once the store exists")
      #expect(calls.allSatisfy { $0.protection == SwiftDataJournalStore.fileProtection })
    }
  }

  /// A store written before, as one by an earlier build might be, is
  /// protected again, file by file, when it is next opened.
  @Test
  func `a store that exists is protected again, file by file, when it is opened`() async throws {
    try await Entries.inDirectory { directory in
      try Self.write(Entries.entry(1), in: directory)
      var calls: [ProtectionCall] = []
      let store = try SwiftDataJournalStore.onDisk(in: directory) { url, protection in
        calls.append(ProtectionCall(url, protection, in: directory))
      }
      let count = try await store.count()
      #expect(count == 1)
      let files = Self.existing(SwiftDataJournalStore.storeFiles(in: directory))
      #expect(calls.map(\.url) == [directory] + files)
      #expect(calls.allSatisfy { $0.protection == SwiftDataJournalStore.fileProtection })
    }
  }

  /// A store that cannot be opened is not touched at all: not its bytes,
  /// and not its protection. Only its directory, protected before the
  /// store is opened, is asked for.
  @Test
  func `a store that cannot be opened has no file protected`() async throws {
    try await Entries.inDirectory { directory in
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      try Data("Not a journal.".utf8).write(to: directory.appending(path: SwiftDataJournalStore.fileName))
      let before = try Entries.fingerprint(of: directory)
      var calls: [ProtectionCall] = []
      #expect(throws: JournalError.unopenable) {
        try SwiftDataJournalStore.onDisk(in: directory) { url, protection in
          calls.append(ProtectionCall(url, protection, in: directory))
        }
      }
      #expect(calls.map(\.url) == [directory])
      let after = try Entries.fingerprint(of: directory)
      #expect(after == before)
    }
  }

  /// What no recorder can see is pinned in the source, whole lines only:
  /// the app's `onDisk(in:)` passes the file system's `protect`, and that
  /// gives the class it is handed as the file's protection key.
  @Test
  func `the app's protection is given through the file system`() throws {
    let lines = try Self.storeSourceLines()
    let required = [
      "try onDisk(in: directory, protect: giveProtection)",
      "private static func giveProtection(to url: URL, _ protection: FileProtectionType) throws {",
      "try FileManager.default.setAttributes(",
      "[.protectionKey: protection],",
    ]
    let missing = required.filter { !lines.contains($0) }
    #expect(missing.isEmpty, "SwiftDataJournalStore.swift has no line \(missing)")
  }

  // MARK: Private

  /// Those of `files` that exist.
  private static func existing(_ files: [URL]) -> [URL] {
    files.filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
  }

  /// The lines of the store's source, each trimmed of the spaces around it,
  /// found from this file's path, as `Repository.sourceLines` finds them
  /// for the targets that link TestSupport, which this one does not.
  private static func storeSourceLines() throws -> [String] {
    let source = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent() // JournalTests
      .deletingLastPathComponent() // Tests
      .deletingLastPathComponent() // ChronoTarotKit
      .appending(path: "Sources/Journal/SwiftDataJournalStore.swift")
    return try String(contentsOf: source, encoding: .utf8)
      .split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
      .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
  }

  /// Writes `entry` into a store in `directory` through SwiftData alone,
  /// with no protection given, and closes it.
  private static func write(_ entry: JournalEntry, in directory: URL) throws {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let container = try ModelContainer(
      for: SwiftDataJournalStore.schema,
      configurations: [ModelConfiguration(
        schema: SwiftDataJournalStore.schema,
        url: directory.appending(path: SwiftDataJournalStore.fileName),
        cloudKitDatabase: .none,
      )],
    )
    let context = ModelContext(container)
    context.insert(JournalRecord.row(for: entry))
    try context.save()
  }
}

// MARK: - ProtectionCall
