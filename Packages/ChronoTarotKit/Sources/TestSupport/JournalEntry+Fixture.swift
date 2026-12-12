public import Foundation
public import Journal
public import TarotCore

public extension JournalEntry {
  /// An entry for a test: the given fields, and fixed values for the rest
  /// of docs/SPEC.md 8.6, so a test names only what it is about.
  ///
  /// The fixed values are an ordinary draw with no note, in UTC, from the
  /// fixture deck, with a meaning that names the card.
  static func fixture(
    id: UUID = SequentialIDs.id(1),
    position: CardPosition = CardPosition.allCases[0],
    orientation: Orientation = .upright,
    cardTitle: String = "The Fool",
    drawnAt: Date = Date(timeIntervalSince1970: 0),
    deckName: String = "Fixture Deck",
  ) -> JournalEntry {
    JournalEntry(
      id: id,
      position: position,
      orientation: orientation,
      drawnAt: drawnAt,
      timeZoneID: "GMT",
      deckID: "fixture-deck",
      deckName: deckName,
      cardTitle: cardTitle,
      meaning: "The meaning of \(cardTitle).",
      kind: .ordinary,
      note: nil,
    )
  }
}
