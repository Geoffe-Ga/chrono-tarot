public import TarotCore

/// A page Reference pushes onto its stack, past the list of groups
/// (ARCH-11): a group's cards, or one card's detail.
public enum ReferenceRoute: Hashable, Sendable {
  /// The cards of a group, in the deck's running order (FR-REF-2).
  case group(CardGroup)

  /// A card's detail (FR-REF-3).
  case card(CardPosition)
}
