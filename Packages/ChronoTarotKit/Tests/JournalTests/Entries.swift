import Foundation
import TarotCore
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
  /// and fill. It is removed afterwards, and a removal that fails, fails the
  /// test.
  static func inDirectory(_ body: (URL) async throws -> Void) async throws {
    let manager = FileManager.default
    let directory = manager.temporaryDirectory
      .appending(path: "ChronoTarotKit.JournalTests.\(UUID().uuidString)", directoryHint: .isDirectory)
    try await body(directory)
    if manager.fileExists(atPath: directory.path(percentEncoded: false)) {
      try manager.removeItem(at: directory)
    }
  }
}
