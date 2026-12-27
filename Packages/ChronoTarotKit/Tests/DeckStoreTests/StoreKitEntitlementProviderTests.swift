import Foundation
import StoreKit
import Testing
import TestSupport
@testable import DeckStore

/// The provider Release runs on (IAP-2, IAP-6, docs/adr/0037), over a
/// scripted store: what is owned, how each purchase ends, and what each
/// transaction from outside does.
@Suite(.timeLimit(.minutes(1)))
struct StoreKitEntitlementProviderTests {
  // MARK: Internal

  @Test
  func `the decks owned are those whose products were bought, and only among what is sold`() async {
    let store = ScriptedStorefront(owned: [Self.product.productID, "com.example.not-in-this-version"])
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(await provider.ownedDecks(among: Self.products) == .known(["premium"]))
    #expect(await provider.ownedDecks(among: [Self.other]) == .known([]))
  }

  @Test
  func `a purchase that is unverified, taken back or used up owns nothing`() async {
    let store = ScriptedStorefront()
    await store.listWorthless(Self.product.productID)
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(await provider.ownedDecks(among: Self.products) == .known([]))
  }

  @Test
  func `the price is the store's own words, and none if the store has none or cannot be asked`() async {
    let store = ScriptedStorefront(prices: [Self.product.productID: "2,99 €"])
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(await provider.price(of: Self.product) == "2,99 €")
    #expect(await provider.price(of: Self.other) == nil)
    await store.failPrices(StoreKitError.networkError(URLError(.notConnectedToInternet)))
    #expect(await provider.price(of: Self.product) == nil)
  }

  @Test
  func `a deck bought is owned, finished once, and told to every listener`() async {
    let store = ScriptedStorefront()
    let provider = StoreKitEntitlementProvider(storefront: store)
    var first = await provider.changes().makeAsyncIterator()
    var second = await provider.changes().makeAsyncIterator()
    #expect(await provider.buy(Self.product) == .bought)
    #expect(await first.next() != nil)
    #expect(await second.next() != nil)
    #expect(await store.finished == [Self.product.productID])
    #expect(await provider.ownedDecks(among: Self.products) == .known(["premium"]))
  }

  @Test(arguments: [
    (ScriptedStorefront.Ending.pending, PurchaseOutcome.pending),
    (.cancelled, .cancelled),
    (.unverified, .unverified),
    (.usedUp, .failed),
    (.failing(StoreKitError.networkError(URLError(.timedOut))), .offline),
    (.failing(Product.PurchaseError.productUnavailable), .failed),
  ])
  func `a purchase that does not go through says how it ended, unlocks nothing and finishes nothing`(
    ending: ScriptedStorefront.Ending,
    outcome: PurchaseOutcome,
  ) async {
    let store = ScriptedStorefront()
    await store.endPurchases(ending)
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(await provider.buy(Self.product) == outcome)
    #expect(await store.finished.isEmpty)
    #expect(await provider.ownedDecks(among: Self.products) == .known([]))
  }

  /// An approval, or a purchase on another device. One of a product this
  /// version does not sell is finished too: the store goes on listing it, so
  /// a version that sells it finds it owned.
  @Test(arguments: [product.productID, "com.example.not-in-this-version"])
  func `a purchase that arrives on its own is finished, and then told`(productID: String) async throws {
    let store = ScriptedStorefront()
    let provider = StoreKitEntitlementProvider(storefront: store)
    var changes = await provider.changes().makeAsyncIterator()
    let listening = Call { await provider.listen() }
    try await waitUntil("the provider listens") { await store.followerCount == 1 }
    await store.deliver(productID)
    #expect(await store.finished == [productID])
    #expect(await changes.next() != nil)
    let owned: Set = productID == Self.product.productID ? ["premium"] : []
    #expect(await provider.ownedDecks(among: Self.products) == .known(owned))
    listening.cancel()
    try await listening.value("the provider has stopped listening")
    #expect(await store.followerCount == 0)
  }

  /// A refund (IAP-4). Telling the wearer is #47's.
  @Test
  func `a purchase taken back is finished, told, and no longer owned, even to a check cut short`() async throws {
    let store = ScriptedStorefront(owned: [Self.product.productID])
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(await provider.ownedDecks(among: Self.products) == .known(["premium"]))
    var changes = await provider.changes().makeAsyncIterator()
    let listening = Call { await provider.listen() }
    try await waitUntil("the provider listens") { await store.followerCount == 1 }
    await store.deliver(Self.product.productID, isRevoked: true)
    #expect(await store.finished == [Self.product.productID])
    #expect(await changes.next() != nil)
    #expect(try await store.cutShort { await provider.ownedDecks(among: Self.products) } == .known([]))
    #expect(await provider.ownedDecks(among: Self.products) == .known([]))
    listening.cancel()
  }

  /// The first may verify at a later launch, and the second would be
  /// forgotten by the store once finished, so neither is finished.
  @Test(arguments: [(false, true), (true, false)])
  func `an update that is unverified, or not kept for good, changes nothing and is not finished`(
    isVerified: Bool,
    isNonConsumable: Bool,
  ) async throws {
    let store = ScriptedStorefront()
    let provider = StoreKitEntitlementProvider(storefront: store)
    let listening = Call { await provider.listen() }
    try await waitUntil("the provider listens") { await store.followerCount == 1 }
    await store.deliver(Self.product.productID, isVerified: isVerified, isNonConsumable: isNonConsumable)
    #expect(await store.finished.isEmpty)
    #expect(await provider.ownedDecks(among: Self.products) == .known([]))
    listening.cancel()
  }

  // MARK: Private

  private static let product = DeckProduct(deckID: "premium", productID: "com.example.premium")
  private static let other = DeckProduct(deckID: "other", productID: "com.example.other")
  private static let products = [product, other]
}
