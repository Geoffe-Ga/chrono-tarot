import Foundation
import StoreKit
import StoreKitTest
import Testing

/// Xcode's test store, selling what `App/Products.storekit` lists, with
/// nothing bought and no failure set.
///
/// The test store outlives the test process: it is a service of the
/// simulator, so what an earlier run bought is still owned until it is
/// cleared here.
@MainActor
final class TestStore {
  // MARK: Lifecycle

  /// Opens the store and clears what earlier tests and runs left in it.
  init() throws {
    let products = Bundle(for: Self.self).url(forResource: "Products", withExtension: "storekit")
    self.session = try SKTestSession(contentsOf: #require(products, "the test bundle holds Products.storekit"))
    session.resetToDefaultState()
    session.clearTransactions()
    // A purchase is confirmed at once, with no system sheet to tap.
    session.disableDialogs = true
  }

  // MARK: Internal

  /// The premium test deck's product, as `DevelopmentDecks/premium-test`
  /// names it.
  static let deckID = "com.creekmasons.ChronoTarot.deck.premium-test"

  let session: SKTestSession

  /// The deck, loaded as the app loads it.
  func deck() async throws -> Product {
    try #require(try await Product.products(for: [Self.deckID]).first, "the store sells the premium test deck")
  }

  /// The products StoreKit says are owned now, verified.
  func owned() async throws -> [String] {
    var products: [String] = []
    for await entitlement in Transaction.currentEntitlements {
      try products.append(entitlement.payloadValue.productID)
    }
    return products
  }
}
