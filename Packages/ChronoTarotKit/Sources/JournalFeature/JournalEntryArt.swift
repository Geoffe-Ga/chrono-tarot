public import DesignSystem

/// The art entry detail shows for its card (FR-JRN-3, FR-JRN-10).
public enum JournalEntryArt: Hashable, Sendable {
  /// The entry's deck is still being looked up: a plain placeholder.
  case finding

  /// The deck was found: the card's full image, lying as it was drawn, at
  /// the deck's aspect ratio, with the deck's gradient to fill the
  /// placeholder if the image cannot be decoded, or if the wearer no longer
  /// owns the deck, so there is no image to show (IAP-8).
  case found(CardDetailArt)

  /// The deck cannot be found, so neither its art nor its colours are
  /// known: a plain placeholder that says the art is unavailable.
  case missing
}
