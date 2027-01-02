import Testing
import TestSupport
@testable import DeckStore

/// A check of what is owned that is cut short, or that a purchase overtakes
/// (docs/adr/0037). StoreKit answers a cancelled task with nothing owned.
@Suite(.timeLimit(.minutes(5)))
struct OwnershipCheckTests {
  // MARK: Internal

  @Test
  func `a first check cut short knows nothing, and the first to listen is told to ask again`() async throws {
    let store = ScriptedStorefront(owned: [Self.product.productID])
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(try await store.cutShort { await provider.ownedDecks(among: [Self.product]) } == .unknown)
    var changes = await provider.changes().makeAsyncIterator()
    #expect(await changes.next() != nil)
    #expect(await provider.ownedDecks(among: [Self.product]) == .known(["premium"]))
  }

  @Test
  func `a later check cut short is given the last whole answer, and nobody is told to ask again`() async throws {
    let store = ScriptedStorefront(owned: [Self.product.productID])
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(await provider.ownedDecks(among: [Self.product]) == .known(["premium"]))
    let changes = await provider.changes()
    #expect(try await store.cutShort { await provider.ownedDecks(among: [Self.product]) } == .known(["premium"]))
    // What was told is held in the stream, so it is heard even now.
    let hearing = Call { await changes.contains { true } }
    hearing.cancel()
    #expect(try await hearing.value("the stream is read") == false)
  }

  @Test
  func `a deck bought in a cancelled task is owned, and a check in that task says so`() async throws {
    let store = ScriptedStorefront()
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(await provider.ownedDecks(among: [Self.product]) == .known([]))
    await store.holdPurchases()
    let purchase = Call {
      let outcome = await provider.buy(Self.product)
      return await (outcome, provider.ownedDecks(among: [Self.product]))
    }
    try await waitUntil("the purchase is under way") { await store.isPurchaseHeld }
    purchase.cancel()
    await store.releasePurchases()
    let (outcome, owned) = try await purchase.value("the purchase ends")
    #expect(outcome == .bought)
    #expect(owned == .known(["premium"]))
  }

  /// One product bought is not the whole answer, so it is not given as one.
  @Test
  func `a purchase before the first whole answer does not stand in for it`() async throws {
    let store = ScriptedStorefront(owned: ["com.example.other"])
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(await provider.buy(Self.product) == .bought)
    #expect(try await store.cutShort { await provider.ownedDecks(among: [Self.product]) } == .unknown)
    let other = DeckProduct(deckID: "other", productID: "com.example.other")
    #expect(await provider.ownedDecks(among: [Self.product, other]) == .known(["premium", "other"]))
  }

  @Test
  func `a check that a purchase overtakes asks the store again`() async throws {
    let store = ScriptedStorefront()
    let provider = StoreKitEntitlementProvider(storefront: store)
    await store.holdReads()
    let check = Call { await provider.ownedDecks(among: [Self.product]) }
    try await waitUntil("the check is held") { await store.isReadHeld }
    #expect(await provider.buy(Self.product) == .bought)
    await store.releaseReads()
    #expect(try await check.value("the check is answered") == .known(["premium"]))
  }

  /// The app opens one stream for each time its root view appears.
  @Test
  func `a listener that has gone is no listener, so the next one is told`() async throws {
    let store = ScriptedStorefront()
    let provider = StoreKitEntitlementProvider(storefront: store)
    let stream = Call {
      for await _ in await provider.changes() {
        // Until cancelled.
      }
    }
    #expect(await provider.buy(Self.product) == .bought)
    stream.cancel()
    try await stream.value("the listener has gone")
    #expect(await provider.buy(Self.product) == .bought)
    var next = await provider.changes().makeAsyncIterator()
    #expect(await next.next() != nil)
  }

  // MARK: Private

  private static let product = DeckProduct(deckID: "premium", productID: "com.example.premium")
}
