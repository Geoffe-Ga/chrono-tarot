/// How asking to buy a deck ended (IAP-6). StoreKit's other endings, such as
/// a purchase that waits for approval, join these with its provider (#46).
public enum PurchaseOutcome: Hashable, Sendable {
  /// The wearer bought it, and owns it now.
  case bought

  /// The wearer changed their mind. That is no failure, and says nothing.
  case cancelled

  /// It could not be bought.
  case failed
}
