import CryptoKit
import Foundation
import TarotCore
import Testing
@testable import Journal

/// Entries and places on disk for the journal's own tests.
enum Entries {
  /// The names a stored row gives its card, orientation and kind, as this
  /// version or another might have written them.
  struct StoredNames {
    let cardID: String
    let orientation: String
    let kind: String
  }

  /// The id numbered `number`: zero but for its last byte.
  static func id(_ number: UInt8) -> UUID {
    UUID(uuid: (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, number))
  }

  /// An entry with every field of docs/SPEC.md 8.6 filled in, each from
  /// its argument or a fixed value.
  static func entry(
    _ number: UInt8,
    position: CardPosition = CardPosition.allCases[17],
    orientation: Orientation = .upright,
    drawnAt: Date = Date(timeIntervalSince1970: 1_000_000),
    kind: JournalEntry.Kind = .ordinary,
    note: String? = nil,
  ) -> JournalEntry {
    JournalEntry(
      id: id(number),
      position: position,
      orientation: orientation,
      drawnAt: drawnAt,
      timeZoneID: "Pacific/Auckland",
      deckID: "fixture-deck",
      deckName: "Fixture Deck",
      cardTitle: "The Star \(number)",
      meaning: "Hope, renewal \(number).",
      kind: kind,
      note: note,
    )
  }

  /// A new directory of the test's own, not yet made, which `body` may make
  /// and fill. It is removed afterwards, even when `body` throws, and a
  /// removal that fails is recorded as an issue, so it fails the test.
  static func inDirectory(_ body: (URL) async throws -> Void) async throws {
    let manager = FileManager.default
    let directory = manager.temporaryDirectory
      .appending(path: "ChronoTarotKit.JournalTests.\(UUID().uuidString)", directoryHint: .isDirectory)
    defer {
      if manager.fileExists(atPath: directory.path(percentEncoded: false)) {
        #expect(throws: Never.self, "the test's directory should be removed") {
          try manager.removeItem(at: directory)
        }
      }
    }
    try await body(directory)
  }

  /// Every file in `directory` that holds data, by name, with its size and
  /// SHA-256, so a test can tell that no data in it changed.
  ///
  /// SQLite's `-shm` file is left out: it is the shared-memory index of
  /// the write-ahead log, which SQLite rewrites whenever anyone opens the
  /// database, and holds no entry. The store file and its `-wal` are kept.
  static func fingerprint(of directory: URL) throws -> [String: String] {
    let manager = FileManager.default
    var prints: [String: String] = [:]
    let names = try manager.contentsOfDirectory(atPath: directory.path(percentEncoded: false))
    for name in names where !name.hasSuffix("-shm") {
      let data = try Data(contentsOf: directory.appending(path: name))
      let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
      prints[name] = "\(data.count) \(hash)"
    }
    return prints
  }
}
