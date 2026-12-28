import Testing
@testable import DeckStore

/// The provider tests and Debug builds use, which owns what it is told
/// (IAP-11, docs/adr/0030).
@Suite(.timeLimit(.minutes(1)))
struct EntitlementProviderTests {
  // MARK: Internal

  @Test
  func `the fake owns nothing unless it is told to`() async {
    #expect(await FakeEntitlementProvider().ownedDecks(among: []) == .known([]))
    #expect(await FakeEntitlementProvider(owned: ["premium-test"]).ownedDecks(among: []) == .known(["premium-test"]))
  }

  @Test
  func `every listener hears a change, and then asks for the new answer`() async {
    let provider = FakeEntitlementProvider(owned: ["premium-test"])
    var first = await provider.changes().makeAsyncIterator()
    var second = await provider.changes().makeAsyncIterator()
    await provider.setOwned([])
    #expect(await first.next() != nil)
    #expect(await second.next() != nil)
    #expect(await provider.ownedDecks(among: []) == .known([]), "a refund takes the deck away")
    #expect(await provider.listenerCount == 2)
    // Nothing arrives on its own, so this returns.
    await provider.listen()
    await provider.finish()
    #expect(await first.next() == nil)
    #expect(await second.next() == nil)
  }

  @Test
  func `the fake sells a deck at the price it is given, and the wearer then owns it`() async {
    let provider = FakeEntitlementProvider(prices: ["premium-test": "2,99 €"])
    #expect(await provider.price(of: Self.product) == "2,99 €")
    #expect(await provider.price(of: DeckProduct(deckID: "other", productID: "other")) == nil)
    var changes = await provider.changes().makeAsyncIterator()
    #expect(await provider.buy(Self.product) == .bought)
    #expect(await changes.next() != nil)
    #expect(await provider.ownedDecks(among: []) == .known(["premium-test"]))
    #expect(await provider.purchases == [Self.product])
  }

  @Test(arguments: [PurchaseOutcome.cancelled, .failed, .pending, .offline, .unverified])
  func `a purchase from the fake that does not go through leaves the deck not owned`(outcome: PurchaseOutcome) async {
    let provider = FakeEntitlementProvider(outcome: outcome)
    #expect(await provider.buy(Self.product) == outcome)
    #expect(await provider.ownedDecks(among: []) == .known([]))
  }

  @Test
  func `the fake gives back what it is told restoring finds, and tells every listener`() async {
    let provider = FakeEntitlementProvider(restorable: ["premium-test"])
    var changes = await provider.changes().makeAsyncIterator()
    #expect(await provider.restore() == .restored)
    #expect(await changes.next() != nil)
    #expect(await provider.ownedDecks(among: []) == .known(["premium-test"]))
  }

  @Test
  func `the fake finds nothing for a wearer who bought nothing, or ends a restore as it is told`() async {
    let provider = FakeEntitlementProvider()
    #expect(await provider.restore() == .nothingFound)
    #expect(await provider.restoreCount == 1)
    #expect(await FakeEntitlementProvider(restoreOutcome: .offline).restore() == .offline)
  }

  // MARK: Private

  private static let product = DeckProduct(deckID: "premium-test", productID: "com.example.premium-test")
}
