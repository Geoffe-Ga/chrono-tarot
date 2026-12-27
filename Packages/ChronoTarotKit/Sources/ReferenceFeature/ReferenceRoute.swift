public import TarotCore

/// A page Reference pushes onto its stack, past the list of groups
/// (ARCH-11): a group's cards or one card's detail, in the active deck, or
/// the same in the preview of a deck the wearer does not own.
public enum ReferenceRoute: Hashable, Sendable {
  /// The cards of a group, in the deck's running order (FR-REF-2).
  case group(CardGroup)

  /// A card's detail (FR-REF-3).
  case card(CardPosition)

  /// The preview cards of the deck with this identifier, which the wearer
  /// does not own (FR-REF-8).
  case lockedDeck(String)

  /// The detail of a preview card of the deck with this identifier.
  case previewCard(CardPosition, deck: String)
}
