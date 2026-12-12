import Foundation
import TarotCore

/// How an entry's typed fields are written in the stored row, and read back.
///
/// The stored form is names, not Swift encodings, so renaming a Swift case
/// never changes what is on disk: a case's stored name is fixed here.
enum JournalRecord {
  /// The stored name of `orientation`.
  static func name(of orientation: Orientation) -> String {
    switch orientation {
    case .upright: "upright"
    case .reversed: "reversed"
    }
  }

  /// The stored name of `kind`.
  static func name(of kind: JournalEntry.Kind) -> String {
    switch kind {
    case .ordinary: "ordinary"
    case .daily: "daily"
    }
  }

  /// The row that stores `entry`.
  static func row(for entry: JournalEntry) -> JournalSchema.Entry {
    JournalSchema.Entry(
      id: entry.id,
      drawnAt: entry.drawnAt,
      timeZoneID: entry.timeZoneID,
      deckID: entry.deckID,
      cardID: entry.position.rawValue,
      orientation: name(of: entry.orientation),
      deckName: entry.deckName,
      cardTitle: entry.cardTitle,
      meaning: entry.meaning,
      kind: name(of: entry.kind),
      note: entry.note,
    )
  }

  /// The entry `row` stores.
  ///
  /// - Throws: ``JournalError/unreadable`` if the row names a card,
  ///   orientation or kind this version does not know.
  static func entry(from row: JournalSchema.Entry) throws(JournalError) -> JournalEntry {
    guard
      let position = CardPosition(rawValue: row.cardID),
      let orientation = Orientation.allCases.first(where: { name(of: $0) == row.orientation }),
      let kind = JournalEntry.Kind.allCases.first(where: { name(of: $0) == row.kind })
    else {
      throw .unreadable
    }

    return JournalEntry(
      id: row.id,
      position: position,
      orientation: orientation,
      drawnAt: row.drawnAt,
      timeZoneID: row.timeZoneID,
      deckID: row.deckID,
      deckName: row.deckName,
      cardTitle: row.cardTitle,
      meaning: row.meaning,
      kind: kind,
      note: row.note,
    )
  }
}
