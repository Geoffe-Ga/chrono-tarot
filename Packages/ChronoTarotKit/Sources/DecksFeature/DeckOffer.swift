/// What a deck's page offers the wearer to do with it, below its preview
/// cards (FR-DECK-2, FR-DECK-3).
public enum DeckOffer: Hashable, Sendable {
  /// The deck is not owned, and its price is not known yet.
  case findingPrice

  /// The deck is not owned, and cannot be bought, since its price cannot be
  /// had.
  case noPrice

  /// The deck can be bought for this price.
  case forSale(price: String)

  /// The purchase is under way.
  case buying

  /// The purchase waits for someone else's approval, such as a parent's
  /// (IAP-6), and cannot be asked for again meanwhile.
  case waitingForApproval

  /// The wearer owns the deck, as after a purchase, and can use it.
  case owned

  /// The wearer owns the deck, and the app uses it.
  case inUse

  // MARK: Internal

  /// Whether the deck is the wearer's.
  var isOwned: Bool {
    switch self {
    case .inUse,
         .owned: true

    case .buying,
         .findingPrice,
         .forSale,
         .noPrice,
         .waitingForApproval: false
    }
  }
}
