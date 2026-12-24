import Foundation
import SwiftData
import Testing
@testable import Journal

/// Data protection on the store (NFR-8, docs/adr/0027): the directory the
/// store is opened in and every file of it carry the store's protection
/// class, whatever class they carried before; and a store that cannot be
/// opened keeps the class it had, as it keeps every byte (NFR-9).
///
/// Only the Mac's file system records a class given to a file, so the tests
/// that read a class back are built for macOS alone: the watchOS simulator
/// reads back no class it was given, so there they could observe nothing.
/// The Mac reads a file given none, or `.none`, as
/// `.completeUntilFirstUserAuthentication`, the store's own class, so each
/// of them first gives the files `.complete`, a class the store never uses,
/// and a store that left them alone would fail. On every platform, a pin of
/// the store's source checks that it protects the directory and each file.
struct JournalFileProtectionTests {
  // MARK: Internal

  @Test
  func `the protection is the one that lets the App Group read the journal once the watch is unlocked`() {
    #expect(SwiftDataJournalStore.fileProtection == .completeUntilFirstUserAuthentication)
  }

  /// What no simulator can observe is pinned in the source, whole lines
  /// only: the directory is protected before the store opens, each file of
  /// the store after, and protecting gives the store's class.
  @Test
  func `the store protects its directory and each of its files with its class`() throws {
    let lines = try Self.storeSourceLines()
    let required = [
      "try protect(directory)",
      "for file in storeFiles(in: directory)",
      "try protect(file)",
      "[.protectionKey: fileProtection],",
    ]
    let missing = required.filter { !lines.contains($0) }
    #expect(missing.isEmpty, "SwiftDataJournalStore.swift has no line \(missing)")
    let directory = lines.firstIndex(of: "try protect(directory)") ?? -1
    let opening = lines.firstIndex { $0.hasPrefix("let store = try SwiftDataJournalStore(opening:") } ?? -1
    let files = lines.firstIndex(of: "try protect(file)") ?? -1
    let ordered = directory >= 0 && directory < opening && opening < files
    #expect(ordered, "the directory before the store opens, its files after")
  }

  #if os(macOS)

  @Test
  func `a new store protects its directory and every file it makes`() async throws {
    try await Entries.inDirectory { directory in
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      try Self.give(Self.other, to: directory)
      let store = try SwiftDataJournalStore.onDisk(in: directory)
      try await store.append(Entries.entry(1))
      #expect(try Self.protection(of: directory) == SwiftDataJournalStore.fileProtection)
      let files = Self.existing(SwiftDataJournalStore.storeFiles(in: directory))
      #expect(files.map(\.lastPathComponent).contains(SwiftDataJournalStore.fileName))
      for file in files {
        #expect(try Self.protection(of: file) == SwiftDataJournalStore.fileProtection, "\(file.lastPathComponent)")
      }
    }
  }

  /// A store whose files carry another class, as one written by an earlier
  /// build might, is given the store's class when it is next opened.
  @Test
  func `a store whose files carry another protection is given the store's when it is opened`() async throws {
    try await Entries.inDirectory { directory in
      try Self.write(Entries.entry(1), in: directory)
      let files = Self.existing(SwiftDataJournalStore.storeFiles(in: directory))
      for file in files {
        try Self.give(Self.other, to: file)
        #expect(try Self.protection(of: file) == Self.other, "the file starts with another class")
      }
      _ = try SwiftDataJournalStore.onDisk(in: directory)
      for file in files {
        #expect(try Self.protection(of: file) == SwiftDataJournalStore.fileProtection, "\(file.lastPathComponent)")
      }
    }
  }

  /// A store that cannot be opened is not touched at all: not its bytes,
  /// and not its protection.
  @Test
  func `a store that cannot be opened keeps the protection it had`() async throws {
    try await Entries.inDirectory { directory in
      try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
      let file = directory.appending(path: SwiftDataJournalStore.fileName)
      try Data("Not a journal.".utf8).write(to: file)
      try Self.give(Self.other, to: file)
      #expect(throws: JournalError.unopenable) {
        try SwiftDataJournalStore.onDisk(in: directory)
      }
      #expect(try Self.protection(of: file) == Self.other)
    }
  }

  #endif

  // MARK: Private

  #if os(macOS)
  /// A class the store never gives, which the Mac records as given.
  private static let other = FileProtectionType.complete

  /// The data protection class the file system records for `url`, or
  /// `nil` if it records none.
  private static func protection(of url: URL) throws -> FileProtectionType? {
    try FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))[.protectionKey]
      as? FileProtectionType
  }

  /// Gives the file or directory at `url` the class `protection`.
  private static func give(_ protection: FileProtectionType, to url: URL) throws {
    try FileManager.default.setAttributes([.protectionKey: protection], ofItemAtPath: url.path(percentEncoded: false))
  }

  /// Those of `files` that exist.
  private static func existing(_ files: [URL]) -> [URL] {
    files.filter { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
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
  #endif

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
}
