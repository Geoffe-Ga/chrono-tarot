import DeckStore
import StoreKit

/// The app's purchases as Release runs them, over a cleared test store: the
/// provider that decides, and the storefront that calls StoreKit.
@MainActor
struct AppPurchases {
  // MARK: Lifecycle

  init(_ store: TestStore) {
    self.store = store
    self.storefront = WatchedStorefront()
    self.provider = StoreKitEntitlementProvider(storefront: storefront)
  }

  // MARK: Internal

  /// The premium test deck, as its manifest names it.
  static let deck = DeckProduct(deckID: "premium-test", productID: TestStore.deckID)

  let store: TestStore
  let storefront: WatchedStorefront
  let provider: StoreKitEntitlementProvider

  /// What the wearer owns.
  func owned() async -> DeckOwnership {
    await provider.ownedDecks(among: [Self.deck])
  }

  /// Runs `body` while the provider listens, as it does for as long as the
  /// app runs, and ends the listening.
  func whileListening(_ body: @MainActor () async throws -> Void) async throws {
    try await withThrowingTaskGroup { group in
      group.addTask { [provider] in await provider.listen() }
      await storefront.untilFollowing()
      try await body()
      group.cancelAll()
    }
  }

  /// The products of the transactions StoreKit holds as not finished.
  func unfinished() async -> [String] {
    var products: [String] = []
    for await result in Transaction.unfinished {
      products.append(result.unsafePayloadValue.productID)
    }
    return products
  }
}
