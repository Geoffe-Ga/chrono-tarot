import Foundation
import SwiftData

/// The journal's first schema (docs/SPEC.md 8.6, DATA-4): one model holding
/// every field of 8.6 from the first release.
///
/// Nothing outside the Journal module sees it (ARCH-2). The store turns each
/// row into a ``JournalEntry`` and back.
///
/// A released schema is never edited. A change adds `JournalSchemaV2` beside
/// it, appends it to ``JournalMigrationPlan/schemas`` with a stage from this
/// version, and adds a migration test to `JournalMigrationTests` (DATA-4).
enum JournalSchemaV1: VersionedSchema {
  /// One saved draw, as stored.
  ///
  /// Every field is a plain value: the orientation, the kind and the card
  /// are stored as their names (``JournalRecord``), so the stored form never
  /// depends on how a Swift type encodes itself.
  @Model
  final class Entry {
    // MARK: Lifecycle

    init(
      id: UUID,
      drawnAt: Date,
      timeZoneID: String,
      deckID: String,
      cardID: String,
      orientation: String,
      deckName: String,
      cardTitle: String,
      meaning: String,
      kind: String,
      note: String?,
    ) {
      self.id = id
      self.drawnAt = drawnAt
      self.timeZoneID = timeZoneID
      self.deckID = deckID
      self.cardID = cardID
      self.orientation = orientation
      self.deckName = deckName
      self.cardTitle = cardTitle
      self.meaning = meaning
      self.kind = kind
      self.note = note
    }

    // MARK: Internal

    /// The entry's identity; no two rows share it.
    @Attribute(.unique) var id: UUID

    /// The instant of the draw.
    var drawnAt: Date

    /// The identifier of the zone the draw was made in.
    var timeZoneID: String

    /// The deck's identifier.
    var deckID: String

    /// The card's position identifier, such as `major.13`.
    var cardID: String

    /// `upright` or `reversed`.
    var orientation: String

    /// The deck's name at the time of the draw.
    var deckName: String

    /// The card's title at the time of the draw.
    var cardTitle: String

    /// The card's meaning, in the orientation drawn, at the time of the draw.
    var meaning: String

    /// `ordinary` or `daily`.
    var kind: String

    /// The wearer's note, if any.
    var note: String?
  }

  /// 1.0.0.
  static var versionIdentifier: Schema.Version {
    Schema.Version(1, 0, 0)
  }

  static var models: [any PersistentModel.Type] {
    [Entry.self]
  }
}
