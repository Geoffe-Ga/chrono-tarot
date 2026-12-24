import Foundation
import Testing
@testable import Journal

/// A protection the file system refuses, for the store's directory or for a
/// file of the store, is a store that does not open, and its bytes are left
/// as they were (NFR-8, NFR-9, docs/adr/0027). The refusal comes through
/// `onDisk(in:protect:)`, so no file system has to refuse anything.
struct JournalProtectionRefusalTests {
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
}
