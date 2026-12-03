// MARK: - DeckAccess

/// Whether a deck is free or unlocked by a purchase (docs/SPEC.md 8.3, ADR-0006).
public enum DeckAccess: Hashable, Sendable {
  /// Every wearer has the deck.
  case free

  /// The deck is unlocked by the in-app purchase with this product identifier.
  case premium(productID: String)
}

extension DeckAccess {
  init(_ object: StrictObject) throws {
    try object.rejectUnknownKeys(allowing: ["kind", "productID"])
    let kind: String = try object.value("kind")
    let productID: String? = try object.valueIfPresent("productID")
    switch (kind, productID) {
    case ("free", nil):
      self = .free

    case ("free", .some):
      throw DeckDecodingError.freeWithProductID

    case let ("premium", .some(productID)):
      self = .premium(productID: productID)

    case ("premium", nil):
      throw DeckDecodingError.premiumWithoutProductID

    default:
      throw DeckDecodingError.unknownAccessKind(kind)
    }
  }
}
