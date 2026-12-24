import Foundation
import SwiftData
import Testing
@testable import Journal

/// Data protection on the store (NFR-8, docs/adr/0027): the directory the
/// store is opened in is protected before the store is, and every file of
/// the store after it opens, each with the store's class; a store that
/// cannot be opened has no file protected, as it has no byte changed
/// (NFR-9); and a protection that fails is a store that does not open.
///
/// The tests reach the one side effect through `onDisk(in:protect:)` and
/// record what the store asks for. They never read a class back from the
/// file system: the watchOS simulator records none, and not every Mac takes
/// every class. A pin of the source checks the one thing a recorder cannot
/// see, that the app's own `protect` gives the class through the file
/// system.
struct JournalFileProtectionTests {
  // MARK: Internal

  /// Where the file system refuses a protection.
  enum Refusal: CaseIterable {
    case directory
    case storeFile

    // MARK: Internal

    func target(in directory: URL) -> URL {
      switch self {
      case .directory: directory
      case .storeFile: directory.appending(path: SwiftDataJournalStore.fileName, directoryHint: .notDirectory)
      }
    }
  }

  @Test
  func `the protection is the one that lets the App Group read the journal once the watch is unlocked`() {
    #expect(SwiftDataJournalStore.fileProtection == .completeUntilFirstUserAuthentication)
  }

  @Test
  func `a new store protects its directory before the store file exists, then each file of the store`() async throws {
    try await Entries.inDirectory { directory in
      let recorder = Recorder(directory: directory)
      let store = try SwiftDataJournalStore.onDisk(in: directory, protect: recorder.protect)
      try await store.append(Entries.entry(1))
      let files = Self.existing(SwiftDataJournalStore.storeFiles(in: directory))
      #expect(files.map(\.lastPathComponent).contains(SwiftDataJournalStore.fileName))
      #expect(recorder.calls.map(\.url) == [directory] + files)
      #expect(recorder.calls.first?.storeExisted == false, "the directory is protected before the store is made")
      let filesAfterStore = recorder.calls.dropFirst().map(\.storeExisted)
      #expect(!filesAfterStore.contains(false), "each file is protected once the store exists")
      #expect(recorder.calls.allSatisfy { $0.protection == SwiftDataJournalStore.fileProtection })
    }
  }

  /// A store written before, as one by an earlier build might be, is
  /// protected again, file by file, when it is next opened.
  @Test
  func `a store that exists is protected again, file by file, when it is opened`() async throws {
    try await Entries.inDirectory { directory in
      try Self.write(Entries.entry(1), in: directory)
      let recorder = Recorder(directory: directory)
      let store = try SwiftDataJournalStore.onDisk(in: directory, protect: recorder.protect)
      let count = try await store.count()
      #expect(count == 1)
      let files = Self.existing(SwiftDataJournalStore.storeFiles(in: directory))
      #expect(recorder.calls.map(\.url) == [directory] + files)
      #expect(recorder.calls.allSatisfy { $0.protection == SwiftDataJournalStore.fileProtection })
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
      let recorder = Recorder(directory: directory)
      #expect(throws: JournalError.unopenable) {
        try SwiftDataJournalStore.onDisk(in: directory, protect: recorder.protect)
      }
      #expect(recorder.calls.map(\.url) == [directory])
      let after = try Entries.fingerprint(of: directory)
      #expect(after == before)
    }
  }

  /// A protection the file system refuses, for the directory or for a file
  /// of the store, is a store that does not open, and its bytes are left
  /// as they were (NFR-8, NFR-9).
  @Test(arguments: Refusal.allCases)
  func `a protection that fails is a store that cannot be opened, with every byte kept`(
    _ refusal: Refusal,
  ) async throws {
    try await Entries.inDirectory { directory in
      try JournalV1Fixture.copy(to: directory)
      let store = directory.appending(path: SwiftDataJournalStore.fileName)
      let before = try Data(contentsOf: store)
      var asked: [URL] = []
      #expect(throws: JournalError.unopenable) {
        try SwiftDataJournalStore.onDisk(in: directory) { url, _ in
          asked.append(url)
          if url == refusal.target(in: directory) {
            throw CocoaError(.fileWriteNoPermission)
          }
        }
      }
      #expect(asked.last == refusal.target(in: directory), "nothing is asked for after the refusal")
      let after = try Data(contentsOf: store)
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

  /// Records each protection the store asks for: what, with which class,
  /// and whether the store's file existed when it asked.
  private final class Recorder {
    // MARK: Lifecycle

    init(directory: URL) {
      self.directory = directory
    }

    // MARK: Internal

    struct Call {
      let url: URL
      let protection: FileProtectionType
      let storeExisted: Bool
    }

    private(set) var calls: [Call] = []

    func protect(_ url: URL, _ protection: FileProtectionType) {
      let store = directory.appending(path: SwiftDataJournalStore.fileName)
      let existed = FileManager.default.fileExists(atPath: store.path(percentEncoded: false))
      calls.append(Call(url: url, protection: protection, storeExisted: existed))
    }

    // MARK: Private

    private let directory: URL
  }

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
