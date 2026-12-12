public import Foundation
public import TarotCore

/// One saved draw (docs/SPEC.md 8.6).
///
/// Each entry has its own `id`, so two draws of the same card at the same
/// instant are two entries, and a list can follow an entry when others are
/// added or deleted around it. The id comes from the factory the composition
/// root injects, never from the draw generator, so taking one does not change
/// which cards a seeded generator draws.
///
/// It keeps the card's title as it was when drawn, so the entry stays readable
/// if the deck later changes or goes away (FR-JRN-10). The rest of the fields
/// of 8.6 arrive with the SwiftData schema in Epic 5.
public struct JournalEntry: Hashable, Identifiable, Sendable {
  // MARK: Lifecycle

  /// Creates the entry `id` for the card at `position`, lying
  /// `orientation`, drawn at `drawnAt`.
  public init(id: UUID, position: CardPosition, orientation: Orientation, cardTitle: String, drawnAt: Date) {
    self.id = id
    self.position = position
    self.orientation = orientation
    self.cardTitle = cardTitle
    self.drawnAt = drawnAt
  }

  // MARK: Public

  /// The entry's identity, which no other entry shares (docs/SPEC.md 8.6).
  public let id: UUID

  /// The position that was drawn.
  public let position: CardPosition

  /// Which way up it was drawn, so the entry shows the card as it was drawn
  /// (docs/SPEC.md 8.6, FR-DRAW-4).
  public let orientation: Orientation

  /// The card's title at the time of the draw.
  public let cardTitle: String

  /// The instant of the draw, from the injected `now`, never the wall clock.
  public let drawnAt: Date
}
