/// What a deck is sold as: the deck, and the in-app purchase that unlocks it
/// (IAP-1). Both come from the deck's manifest, so no product is named in code.
public struct DeckProduct: Hashable, Sendable {
  // MARK: Lifecycle

  /// The purchase `productID`, which unlocks the deck `deckID`.
  public init(deckID: String, productID: String) {
    self.deckID = deckID
    self.productID = productID
  }

  // MARK: Public

  /// The deck's identifier.
  public let deckID: String

  /// The in-app purchase's product identifier.
  public let productID: String
}
