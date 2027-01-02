import DeckStore
import Foundation
import StoreKit
import StoreKitTest
import Testing

extension StoreKitTests {
  /// Restoring purchases over real StoreKit (docs/SPEC.md IAP-5, IAP-10).
  ///
  /// The test store lists every purchase without being asked again, so no
  /// test here can show that a restore fetches one. The failures are planted.
  @MainActor
  struct StoreRestoreTests {
    @Test
    func `a wearer who bought a deck has it restored, and one who did not is told there is none`() async throws {
      let app = try await AppPurchases(TestStore())
      #expect(await app.provider.restore() == .nothingFound)
      #expect(await app.owned() == .known([]))

      #expect(await app.provider.buy(AppPurchases.deck) == .bought)
      #expect(await app.provider.restore() == .restored)
      #expect(await app.owned() == .known(["premium-test"]))
    }

    @Test
    func `a restore that is cancelled says so, and the deck the store still lists stays owned`() async throws {
      let app = try await AppPurchases(TestStore())
      #expect(await app.provider.buy(AppPurchases.deck) == .bought)
      try await app.store.session.setSimulatedError(.generic(.userCancelled), forAPI: .appStoreSync)

      #expect(await app.provider.restore() == .cancelled)
      #expect(await app.owned() == .known(["premium-test"]))
    }

    /// Our rules when each call that can be made to fail does. It does not
    /// show what a watch with no connection lists.
    @Test
    func `with every call failing as offline a restore says so, and the deck the store still lists stays owned`(
    ) async throws {
      let app = try await AppPurchases(TestStore())
      #expect(await app.provider.buy(AppPurchases.deck) == .bought)
      let offline = StoreKitError.networkError(URLError(.notConnectedToInternet))
      try await app.store.session.setSimulatedError(.generic(offline), forAPI: .loadProducts)
      try await app.store.session.setSimulatedError(.generic(offline), forAPI: .purchase)
      try await app.store.session.setSimulatedError(.generic(offline), forAPI: .appStoreSync)

      #expect(await app.provider.restore() == .offline)
      #expect(await app.owned() == .known(["premium-test"]))
    }
  }
}
