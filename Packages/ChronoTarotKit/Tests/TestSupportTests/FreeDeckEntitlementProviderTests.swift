import DeckStore
import Testing
import TestSupport

/// The provider for tests that are not about buying: nothing is owned, sold
/// or ever going to change.
@Suite(.timeLimit(.minutes(1)))
struct FreeDeckEntitlementProviderTests {
  @Test
  func `nothing is owned, nothing is sold, and nothing will change`() async {
    let provider: any EntitlementProvider = FreeDeckEntitlementProvider()
    let product = DeckProduct(deckID: "premium-test", productID: "com.example.premium-test")
    #expect(await provider.ownedDecks(among: [product]) == .known([]))
    #expect(await provider.price(of: product) == nil)
    #expect(await provider.buy(product) == .failed)
    #expect(await provider.restore() == .nothingFound)
    // Both end at once, or this test would wait for ever.
    await provider.listen()
    var heard = 0
    for await _ in await provider.changes() {
      heard += 1
    }
    #expect(heard == 0)
  }
}
