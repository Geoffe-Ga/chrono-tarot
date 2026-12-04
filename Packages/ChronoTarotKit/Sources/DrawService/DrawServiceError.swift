public import DeckLibrary

/// Why a card could not be drawn (ARCH-9, FR-DRAW-8).
///
/// A save that fails is not one of these: the card is still drawn, and
/// ``CardDraw/saveError`` says why it was not saved (FR-DRAW-4).
public enum DrawServiceError: Error, Hashable {
  /// The active deck could not be loaded, for this reason.
  case deckUnavailable(DeckLibraryError)
}
