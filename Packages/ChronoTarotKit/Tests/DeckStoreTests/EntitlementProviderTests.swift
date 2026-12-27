import Testing
@testable import DeckStore

/// The two providers (IAP-2, IAP-7, IAP-11, docs/adr/0030): the one Release
/// runs on owns nothing to buy, for ever, and the fake owns what it is told.
@Suite(.timeLimit(.minutes(1)))
struct EntitlementProviderTests {
  @Test
  func `the provider Release runs on owns no bought deck, and says nothing will change`() async {
    let provider: any EntitlementProvider = FreeDeckEntitlementProvider()
    #expect(await provider.ownedDecks().isEmpty)
    var heard = 0
    // Ends at once, or this test would wait for ever.
    for await _ in await provider.changes() {
      heard += 1
    }
    #expect(heard == 0)
  }

  @Test
  func `the fake owns nothing unless it is told to`() async {
    #expect(await FakeEntitlementProvider().ownedDecks().isEmpty)
    #expect(await FakeEntitlementProvider(owned: ["premium-test"]).ownedDecks() == ["premium-test"])
  }

  @Test
  func `every listener hears a change, and then asks for the new answer`() async {
    let provider = FakeEntitlementProvider(owned: ["premium-test"])
    var first = await provider.changes().makeAsyncIterator()
    var second = await provider.changes().makeAsyncIterator()
    await provider.setOwned([])
    #expect(await first.next() != nil)
    #expect(await second.next() != nil)
    #expect(await provider.ownedDecks().isEmpty, "a refund takes the deck away")
    #expect(await provider.listenerCount == 2)
    await provider.finish()
    #expect(await first.next() == nil)
    #expect(await second.next() == nil)
  }
}
