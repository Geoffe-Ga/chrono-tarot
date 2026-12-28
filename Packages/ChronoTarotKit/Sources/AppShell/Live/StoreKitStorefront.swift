import DeckStore
import StoreKit

// MARK: - StoreKitStorefront

/// The App Store, through StoreKit 2: the one file of the app that calls it
/// (docs/adr/0037).
///
/// It translates and decides nothing. What a transaction is worth is
/// ``StoreKitEntitlementProvider``'s to say. No host test can run this,
/// because StoreKit answers nothing without an app on a watch.
actor StoreKitStorefront: DeckStorefront {
  // MARK: Internal

  func price(ofProduct id: String) async throws -> String? {
    try await product(id)?.displayPrice
  }

  /// Buys the product its price was read from, if it was. So with no
  /// connection StoreKit says there is none, where a second look for the
  /// product would only find it missing.
  func purchase(productID: String) async throws -> StorefrontAnswer {
    let known = products[productID]
    let found =
      if let known {
        known
      } else {
        try await product(productID)
      }
    guard let found else {
      throw Product.PurchaseError.productUnavailable
    }

    switch try await found.purchase(options: []) {
    case let .success(result): return .bought(StoreTransaction(result))
    case .pending: return .pending
    case .userCancelled: return .cancelled
    @unknown default: throw StoreKitError.unknown
    }
  }

  func sync() async throws {
    try await AppStore.sync()
  }

  func entitlements() async -> [StoreTransaction] {
    var owned: [StoreTransaction] = []
    for await result in Transaction.currentEntitlements {
      owned.append(StoreTransaction(result))
    }
    return owned
  }

  /// StoreKit listens from the moment the iterator is made, and until its
  /// task is cancelled. So nothing that arrives while the unfinished ones are
  /// read is missed, though one may be handed over twice. They are read here
  /// because the updates do not always bring them (docs/adr/0037).
  func followUpdates(_ handle: @Sendable (StoreTransaction) async -> Void) async {
    var updates = Transaction.updates.makeAsyncIterator()
    for await result in Transaction.unfinished {
      await handle(StoreTransaction(result))
    }
    while let result = await updates.next() {
      await handle(StoreTransaction(result))
    }
  }

  // MARK: Private

  /// The products read so far, by identifier.
  private var products: [String: Product] = [:]

  /// The product as the store has it now, kept for ``purchase(productID:)``.
  private func product(_ id: String) async throws -> Product? {
    guard let found = try await Product.products(for: [id]).first else {
      return nil
    }

    products[id] = found
    return found
  }
}

private extension StoreTransaction {
  /// The transaction in `result`, and whether StoreKit could verify it.
  init(_ result: VerificationResult<Transaction>) {
    let transaction = result.unsafePayloadValue
    let isVerified =
      if case .verified = result {
        true
      } else {
        false
      }
    self.init(
      productID: transaction.productID,
      isVerified: isVerified,
      isNonConsumable: transaction.productType == .nonConsumable,
      isRevoked: transaction.revocationDate != nil,
      finish: { await transaction.finish() },
    )
  }
}
