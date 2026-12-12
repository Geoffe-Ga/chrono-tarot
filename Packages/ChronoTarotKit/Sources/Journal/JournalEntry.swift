public import Foundation
public import TarotCore

/// One saved draw (docs/SPEC.md 8.6).
///
/// It keeps the card's title as it was when drawn, so the entry stays readable
/// if the deck later changes or goes away (FR-JRN-10). The rest of the fields
/// of 8.6 arrive with the SwiftData schema in Epic 5.
public struct JournalEntry: Hashable, Sendable {
  // MARK: Lifecycle

  /// Creates an entry for the card at `position`, lying `orientation`,
  /// drawn at `drawnAt`.
  public init(position: CardPosition, orientation: Orientation, cardTitle: String, drawnAt: Date) {
    self.position = position
    self.orientation = orientation
    self.cardTitle = cardTitle
    self.drawnAt = drawnAt
  }

  // MARK: Public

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
