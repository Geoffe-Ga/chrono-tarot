import DeckStore
import Foundation
import StoreKit
import StoreKitTest
import Testing

extension StoreKitTests {
  /// The app's purchases over real StoreKit: each way asking to buy a deck
  /// can end, and what comes later (docs/SPEC.md IAP-10, docs/adr/0037).
  @MainActor
  struct StorePurchaseTests {
    @Test
    func `the price is the store's own`() async throws {
      let app = try AppPurchases(TestStore())

      #expect(await app.provider.price(of: AppPurchases.deck) == "$2.99")
      #expect(await app.owned() == .known([]))
    }

    @Test
    func `a deck bought is owned, told, and finished`() async throws {
      let app = try AppPurchases(TestStore())
      var changes = await app.provider.changes().makeAsyncIterator()
      var finished = app.storefront.finished.makeAsyncIterator()

      try await app.whileListening {
        #expect(await app.provider.buy(AppPurchases.deck) == .bought)
        await changes.next()
        #expect(await app.owned() == .known(["premium-test"]))
        #expect(await finished.next()?.productID == TestStore.deckID)
      }

      #expect(await app.unfinished().isEmpty)
      #expect(await app.owned() == .known(["premium-test"]))
    }

    @Test
    func `a purchase the wearer cancels owns nothing`() async throws {
      let app = try AppPurchases(TestStore())
      try await app.store.session.setSimulatedError(.generic(.userCancelled), forAPI: .purchase)

      #expect(await app.provider.buy(AppPurchases.deck) == .cancelled)
      #expect(await app.owned() == .known([]))
    }

    @Test
    func `a purchase the store refuses fails and owns nothing`() async throws {
      let app = try AppPurchases(TestStore())
      try await app.store.session.setSimulatedError(.purchase(.productUnavailable), forAPI: .purchase)

      #expect(await app.provider.buy(AppPurchases.deck) == .failed)
      #expect(await app.owned() == .known([]))
    }

    @Test
    func `a purchase with no connection says so and owns nothing`() async throws {
      let app = try AppPurchases(TestStore())
      let offline = StoreKitError.networkError(URLError(.notConnectedToInternet))
      try await app.store.session.setSimulatedError(.generic(offline), forAPI: .purchase)

      #expect(await app.provider.buy(AppPurchases.deck) == .offline)
      #expect(await app.owned() == .known([]))
    }

    @Test
    func `with no connection there is no price`() async throws {
      let app = try AppPurchases(TestStore())
      let offline = StoreKitError.networkError(URLError(.notConnectedToInternet))
      try await app.store.session.setSimulatedError(.generic(offline), forAPI: .loadProducts)

      #expect(await app.provider.price(of: AppPurchases.deck) == nil)
    }

    @Test
    func `a purchase whose signature does not hold unlocks nothing and is not finished`() async throws {
      let app = try AppPurchases(TestStore())
      try await app.store.session.setSimulatedError(.verification(.invalidSignature), forAPI: .verification)

      #expect(await app.provider.buy(AppPurchases.deck) == .unverified)
      #expect(await app.owned() == .known([]))
      #expect(await app.unfinished() == [TestStore.deckID])
    }

    @Test
    func `a purchase that waits is owned once it is approved`() async throws {
      let app = try AppPurchases(TestStore())
      app.store.session.askToBuyEnabled = true
      var changes = await app.provider.changes().makeAsyncIterator()
      var finished = app.storefront.finished.makeAsyncIterator()

      try await app.whileListening {
        #expect(await app.provider.buy(AppPurchases.deck) == .pending)
        #expect(await app.owned() == .known([]))

        let waiting = try #require(app.store.session.allTransactions().first)
        try app.store.session.approveAskToBuyTransaction(identifier: waiting.identifier)
        await changes.next()

        #expect(await app.owned() == .known(["premium-test"]))
        #expect(await finished.next()?.productID == TestStore.deckID)
      }
      #expect(await app.unfinished().isEmpty)
    }

    @Test
    func `a deck bought on another device arrives`() async throws {
      let app = try AppPurchases(TestStore())
      var changes = await app.provider.changes().makeAsyncIterator()

      try await app.whileListening {
        try await app.store.session.buyProduct(identifier: TestStore.deckID)
        await changes.next()

        #expect(await app.owned() == .known(["premium-test"]))
      }
    }

    @Test
    func `a deck refunded is owned no longer`() async throws {
      let app = try AppPurchases(TestStore())
      var finished = app.storefront.finished.makeAsyncIterator()

      try await app.whileListening {
        #expect(await app.provider.buy(AppPurchases.deck) == .bought)
        #expect(await finished.next()?.isRevoked == false)

        let bought = try #require(app.store.session.allTransactions().first)
        try app.store.session.refundTransaction(identifier: bought.identifier)

        // The purchase may be handed over once more before the refund is.
        var refund = await finished.next()
        while refund?.isRevoked == false {
          refund = await finished.next()
        }
        #expect(refund?.productID == TestStore.deckID)
        #expect(await app.owned() == .known([]))
      }
      #expect(await app.unfinished().isEmpty)
    }

    /// The nearest a test gets to an app that went before it finished a
    /// purchase: nobody listened, and a new provider starts. A new process
    /// finds the same list (docs/adr/0037).
    @Test
    func `a purchase an earlier launch left unfinished is finished by the next`() async throws {
      let earlier = try AppPurchases(TestStore())
      #expect(await earlier.provider.buy(AppPurchases.deck) == .bought)
      #expect(await earlier.unfinished() == [TestStore.deckID])

      let app = AppPurchases(earlier.store)
      var changes = await app.provider.changes().makeAsyncIterator()
      var finished = app.storefront.finished.makeAsyncIterator()
      try await app.whileListening {
        await changes.next()
        #expect(await finished.next()?.productID == TestStore.deckID)
      }

      #expect(await app.unfinished().isEmpty)
      #expect(await app.owned() == .known(["premium-test"]))
    }

    @Test
    func `a deck bought on another device while nobody listened is dealt with once somebody does`() async throws {
      let app = try AppPurchases(TestStore())
      try await app.store.session.buyProduct(identifier: TestStore.deckID)
      var finished = app.storefront.finished.makeAsyncIterator()

      try await app.whileListening {
        #expect(await finished.next()?.productID == TestStore.deckID)
      }

      #expect(await app.owned() == .known(["premium-test"]))
    }
  }
}
