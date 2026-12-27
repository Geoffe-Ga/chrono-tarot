/// What is known of a deck's price (FR-DECK-3). The words are the store's:
/// the app never writes a price of its own.
public enum DeckPrice: Hashable, Sendable {
  /// It has been asked for.
  case finding

  /// The price, as the store writes it for this wearer.
  case known(String)

  /// It cannot be had, so the deck cannot be bought now.
  case unavailable
}
