public import Foundation
public import Journal
public import TarotCore

public extension JournalEntry {
  /// An entry for a test: the given fields, and fixed values for the rest
  /// of docs/SPEC.md 8.6, so a test names only what it is about.
  ///
  /// The fixed values are an ordinary draw unless `kind` says otherwise, in GMT unless `timeZoneID` names
  /// another zone, from the fixture deck unless `deckID` names another, with
  /// no note unless `note` is given, and a meaning that names the card.
  static func fixture(
    id: UUID = SequentialIDs.id(1),
    position: CardPosition = CardPosition.allCases[0],
    orientation: Orientation = .upright,
    cardTitle: String = "The Fool",
    drawnAt: Date = Date(timeIntervalSince1970: 0),
    deckName: String = "Fixture Deck",
    timeZoneID: String = "GMT",
    deckID: String = "fixture-deck",
    meaning: String? = nil,
    kind: Kind = .ordinary,
    note: String? = nil,
  ) -> JournalEntry {
    JournalEntry(
      id: id,
      position: position,
      orientation: orientation,
      drawnAt: drawnAt,
      timeZoneID: timeZoneID,
      deckID: deckID,
      deckName: deckName,
      cardTitle: cardTitle,
      meaning: meaning ?? "The meaning of \(cardTitle).",
      kind: kind,
      note: note,
    )
  }
}
