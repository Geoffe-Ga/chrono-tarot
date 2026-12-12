public import Foundation
public import TarotCore

/// One saved draw, with every field of docs/SPEC.md 8.6.
///
/// Each entry has its own `id`, so two draws of the same card at the same
/// instant are two entries, and a list can follow an entry when others are
/// added or deleted around it. The id comes from the factory the composition
/// root injects, never from the draw generator, so taking one does not change
/// which cards a seeded generator draws.
///
/// It keeps the card's title, its meaning and the deck's name as they were
/// when drawn, so the entry stays readable if the deck later changes or goes
/// away (FR-JRN-10), and the time zone of the draw, so grouping by day stays
/// right after travel.
public struct JournalEntry: Hashable, Identifiable, Sendable {
  // MARK: Lifecycle

  /// Creates the entry `id`: the card at `position` of the deck `deckID`,
  /// lying `orientation`, drawn at `drawnAt` in the zone `timeZoneID`, as a
  /// draw of `kind`. `deckName`, `cardTitle` and `meaning` are what the deck
  /// said at the time, and `note` is the wearer's, if any.
  public init(
    id: UUID,
    position: CardPosition,
    orientation: Orientation,
    drawnAt: Date,
    timeZoneID: String,
    deckID: String,
    deckName: String,
    cardTitle: String,
    meaning: String,
    kind: Kind,
    note: String?,
  ) {
    self.id = id
    self.position = position
    self.orientation = orientation
    self.drawnAt = drawnAt
    self.timeZoneID = timeZoneID
    self.deckID = deckID
    self.deckName = deckName
    self.cardTitle = cardTitle
    self.meaning = meaning
    self.kind = kind
    self.note = note
  }

  // MARK: Public

  /// What kind of draw an entry records (docs/SPEC.md 8.6, ADR-0002).
  public enum Kind: CaseIterable, Hashable, Sendable {
    /// A card drawn on request, from Draw or an intent.
    case ordinary

    /// The card of the day (FR-DAY-1).
    case daily
  }

  /// The entry's identity, which no other entry shares (docs/SPEC.md 8.6).
  public let id: UUID

  /// The position that was drawn: the card's reference, for its art and for
  /// navigating to it.
  public let position: CardPosition

  /// Which way up it was drawn, so the entry shows the card as it was drawn
  /// (docs/SPEC.md 8.6, FR-DRAW-4).
  public let orientation: Orientation

  /// The instant of the draw, from the injected `now`, never the wall clock.
  public let drawnAt: Date

  /// The identifier of the time zone the draw was made in, such as
  /// `Europe/London`, from the injected zone.
  public let timeZoneID: String

  /// The identifier of the deck it was drawn from: the deck's reference.
  public let deckID: String

  /// The deck's name at the time of the draw.
  public let deckName: String

  /// The card's title at the time of the draw.
  public let cardTitle: String

  /// The card's meaning in the orientation drawn, at the time of the draw.
  public let meaning: String

  /// Whether this was an ordinary draw or the card of the day.
  public let kind: Kind

  /// The wearer's note, or `nil` if there is none (FR-JRN-4).
  public let note: String?
}
