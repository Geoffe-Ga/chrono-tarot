/// How the store answered a request to buy. A purchase that could not be made
/// is an error instead.
public enum StorefrontAnswer: Sendable {
  /// The wearer paid, or the store says they did: the transaction says
  /// whether it can be believed.
  case bought(StoreTransaction)

  /// The purchase waits for someone else, such as a parent (Ask to Buy).
  case pending

  /// The wearer closed the store's sheet.
  case cancelled
}
