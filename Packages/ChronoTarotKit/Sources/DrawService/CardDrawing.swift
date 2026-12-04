public import TarotCore

/// Draw, then save: the one path the interface, and later intents and
/// widgets, take to draw a card (docs/SPEC.md 9.2 and 2.3).
///
/// Features depend on this protocol, never on the type behind it (ARCH-2).
public protocol CardDrawing: Sendable {
  /// The deck draws come from.
  ///
  /// - Throws: ``DrawServiceError/deckUnavailable(_:)`` if it cannot be loaded.
  func activeDeck() async throws(DrawServiceError) -> ResolvedDeck

  /// Draws a card from the active deck and saves it to the journal.
  ///
  /// A save that fails is not an error: the card is still drawn, and the
  /// result says it was not saved (FR-DRAW-4, ARCH-9).
  ///
  /// - Throws: ``DrawServiceError/deckUnavailable(_:)`` if the deck cannot be
  ///   loaded. Nothing is drawn then, never a stand-in card (FR-DRAW-8).
  func draw() async throws(DrawServiceError) -> CardDraw
}
