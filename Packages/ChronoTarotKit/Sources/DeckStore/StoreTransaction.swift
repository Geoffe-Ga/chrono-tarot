/// One purchase as the store reports it, with what the provider's rules need
/// to know of it (docs/adr/0037).
public struct StoreTransaction: Sendable {
  // MARK: Lifecycle

  /// A purchase of the product `productID`. `finish` tells the store that the
  /// app has dealt with it.
  public init(
    productID: String,
    isVerified: Bool,
    isNonConsumable: Bool,
    isRevoked: Bool,
    finish: @escaping @Sendable () async -> Void,
  ) {
    self.productID = productID
    self.isVerified = isVerified
    self.isNonConsumable = isNonConsumable
    self.isRevoked = isRevoked
    self.finish = finish
  }

  // MARK: Public

  /// The in-app purchase's product identifier.
  public let productID: String

  /// Whether the App Store's signature on it holds.
  public let isVerified: Bool

  /// Whether it is bought once and kept, as every deck is (IAP-1).
  public let isNonConsumable: Bool

  /// Whether it was refunded, or taken back by the family member who shared
  /// it.
  public let isRevoked: Bool

  /// Tells the store the app has dealt with it, so the store stops handing
  /// it to the app.
  public let finish: @Sendable () async -> Void

  // MARK: Internal

  /// Whether it makes a deck the wearer's.
  var grantsDeck: Bool {
    isVerified && isNonConsumable && !isRevoked
  }
}
