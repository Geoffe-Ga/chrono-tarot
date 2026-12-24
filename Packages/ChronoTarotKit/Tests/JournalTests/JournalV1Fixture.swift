import Foundation
import TarotCore
import Testing
@testable import Journal

/// The journal that version 1 of the schema wrote, kept as a file in
/// `Fixtures/JournalV1/`, and the entries it holds (DATA-4,
/// docs/journal-migrations.md).
///
/// The file is never written again: it stands for a store a wearer already
/// has, so a later schema must open it as it is. The entries are spelled out
/// here field by field, not built by a helper, so a change to a helper
/// cannot change what the file is checked against.
enum JournalV1Fixture {
  // MARK: Internal

  /// The entries the fixture holds, oldest first: one of each orientation
  /// and kind, one with a note and one without, in two zones.
  static let entries: [JournalEntry] = [
    JournalEntry(
      id: UUID(uuid: (0x01, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x01)),
      position: position("major.17"),
      orientation: .upright,
      drawnAt: Date(timeIntervalSince1970: 1_800_000_000),
      timeZoneID: "Pacific/Auckland",
      deckID: "fixture-deck",
      deckName: "Fixture Deck",
      cardTitle: "The Star",
      meaning: "Hope, renewal and calm after the storm.",
      kind: .ordinary,
      note: nil,
    ),
    JournalEntry(
      id: UUID(uuid: (0x02, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0x02)),
      position: position("cups.14"),
      orientation: .reversed,
      drawnAt: Date(timeIntervalSince1970: 1_800_086_400),
      timeZoneID: "Europe/London",
      deckID: "fixture-deck",
      deckName: "Fixture Deck",
      cardTitle: "King of Cups",
      meaning: "Moods held too tightly.",
      kind: .daily,
      note: "Kept from version 1.\nTwo lines.",
    ),
  ]

  /// The directory that holds the fixture's store file.
  static var directory: URL {
    get throws {
      try #require(Bundle.module.resourceURL).appending(path: "Fixtures/JournalV1", directoryHint: .isDirectory)
    }
  }

  /// A copy of the fixture in `destination`, which is made, so a test can
  /// open it without ever writing to the fixture itself.
  static func copy(to destination: URL) throws {
    let manager = FileManager.default
    try manager.createDirectory(at: destination, withIntermediateDirectories: true)
    for name in try manager.contentsOfDirectory(atPath: directory.path(percentEncoded: false)) {
      try manager.copyItem(at: directory.appending(path: name), to: destination.appending(path: name))
    }
  }

  // MARK: Private

  /// The position `identifier` names; the identifiers here all name one.
  private static func position(_ identifier: String) -> CardPosition {
    CardPosition(rawValue: identifier) ?? CardPosition.allCases[0]
  }
}
