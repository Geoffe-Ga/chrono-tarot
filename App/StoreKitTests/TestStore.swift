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
  ///
  /// The session is empty at once, but StoreKit can still answer with what was
  /// owned before: twice in some 14,000 clears on watchOS 26.2, for 46 and 60 ms, and
  /// once on CI. So the store is open when StoreKit, too, says that nothing is
  /// owned, and until then it is cleared again. The passes are counted because
  /// no time limit covers ``SigningCertificateTrait``, which opens a store
  /// before the first test.
  init() async throws {
    let products = Bundle(for: Self.self).url(forResource: "Products", withExtension: "storekit")
    self.session = try SKTestSession(contentsOf: #require(products, "the test bundle holds Products.storekit"))
    session.resetToDefaultState()
    // A purchase is confirmed at once, with no system sheet to tap.
    session.disableDialogs = true
    for _ in 0 ..< Self.passes {
      session.clearTransactions()
      if try await owned().isEmpty {
        // A cancelled read ends early and looks like an empty store.
        try Task.checkCancellation()
        return
      }
    }
    throw StillOwned()
  }

  // MARK: Internal

  /// The store was cleared again and again, and StoreKit never said so.
  struct StillOwned: Error, CustomStringConvertible {
    let description = "the test store was cleared, but StoreKit still says that something is owned"
  }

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

  // MARK: Private

  /// How often the store is cleared before it is given up. Two passes are the
  /// most it has needed, so a store that reaches this is broken, not slow.
  private static let passes = 500
}
