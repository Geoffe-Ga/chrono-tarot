import Testing
import TestSupport
@testable import DeckStore

/// Finishing a transaction is the store's bookkeeping, and nothing the wearer
/// sees waits for it (docs/adr/0037): on watchOS 27 it may never answer (#253).
@Suite(.timeLimit(.minutes(1)))
struct FinishingTests {
  // MARK: Internal

  @Test
  func `a purchase is answered, owned and told while its finishing is held`() async throws {
    let store = ScriptedStorefront()
    let provider = StoreKitEntitlementProvider(storefront: store)
    let listening = try await Self.listen(provider, store)
    var changes = await provider.changes().makeAsyncIterator()
    await store.holdFinishes()
    let purchase = Call { await provider.buy(Self.product) }
    #expect(try await purchase.value("the purchase is answered") == .bought)
    #expect(await changes.next() != nil)
    #expect(await provider.ownedDecks(among: [Self.product]) == .known(["premium"]))
    try await waitUntil("the finishing is held") { await store.isFinishHeld }
    #expect(await store.finished.isEmpty)
    await store.releaseFinishes()
    try await waitUntil("it is finished") { await store.finished == [Self.product.productID] }
    listening.cancel()
  }

  /// One that never ends would otherwise hold up every approval and refund
  /// after it.
  @Test
  func `a refund is dealt with, and finished, while an earlier purchase's finishing is held`() async throws {
    let store = ScriptedStorefront()
    let provider = StoreKitEntitlementProvider(storefront: store)
    let listening = try await Self.listen(provider, store)
    await store.holdFinishes()
    let delivery = Call { await store.deliver(Self.product.productID) }
    try await delivery.value("the purchase is dealt with")
    try await waitUntil("its finishing is held") { await store.isFinishHeld }
    #expect(await provider.ownedDecks(among: [Self.product]) == .known(["premium"]))
    await store.stopHoldingFinishes()
    await store.deliver(Self.product.productID, isRevoked: true)
    #expect(await provider.ownedDecks(among: [Self.product]) == .known([]))
    try await waitUntil("the refund is finished") { await store.finished == [Self.product.productID] }
    #expect(await store.isFinishHeld, "the purchase's is held still")
    await store.releaseFinishes()
    listening.cancel()
  }

  /// The app may be told of nothing yet, or may have stopped listening.
  @Test
  func `a purchase made while nobody listens is finished, once, when someone does`() async throws {
    let store = ScriptedStorefront()
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(await provider.buy(Self.product) == .bought)
    #expect(await store.finished.isEmpty)
    let first = try await Self.listen(provider, store)
    try await waitUntil("it is finished") { await store.finished.count == 1 }
    first.cancel()
    try await first.value("the provider has stopped listening")
    #expect(await provider.buy(Self.product) == .bought)
    #expect(await store.finished.count == 1)
    let second = try await Self.listen(provider, store)
    try await waitUntil("the second is finished") { await store.finished.count == 2 }
    second.cancel()
    try await second.value("the provider has stopped listening again")
    #expect(await store.finished == [Self.product.productID, Self.product.productID])
  }

  /// Or the provider would hold on to one more for each time the app opens.
  @Test
  func `the provider keeps nothing of a listener that has gone`() async throws {
    let store = ScriptedStorefront()
    let provider = StoreKitEntitlementProvider(storefront: store)
    for _ in 1 ... 2 {
      let listening = try await Self.listen(provider, store)
      #expect(await provider.finishers.count == 1)
      listening.cancel()
      try await listening.value("the provider has stopped listening")
      #expect(await provider.finishers.isEmpty)
    }
  }

  // MARK: Private

  private static let product = DeckProduct(deckID: "premium", productID: "com.example.premium")

  /// Runs what the app runs for as long as it is open, once it follows the
  /// store.
  private static func listen(
    _ provider: StoreKitEntitlementProvider,
    _ store: ScriptedStorefront,
  ) async throws -> Call<Void> {
    let listening = Call { await provider.listen() }
    try await waitUntil("the provider listens") { await store.followerCount == 1 }
    return listening
  }
}
