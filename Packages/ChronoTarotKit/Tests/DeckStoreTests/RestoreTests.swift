import Foundation
import StoreKit
import Testing
import TestSupport
@testable import DeckStore

/// Restoring purchases over a scripted store (IAP-5): what is owned
/// afterwards decides how it ended. One that fails or is cancelled changes
/// nothing itself, and what the store lists afterwards stands, as after any
/// check (docs/adr/0037).
@Suite(.timeLimit(.minutes(5)))
struct RestoreTests {
  // MARK: Internal

  @Test
  func `a deck that restoring finds is owned, and told to every listener`() async {
    let store = ScriptedStorefront()
    await store.endSyncs(finding: [Self.product.productID])
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(await provider.ownedDecks(among: [Self.product]) == .known([]))
    var changes = await provider.changes().makeAsyncIterator()
    #expect(await provider.restore() == .restored)
    #expect(await changes.next() != nil)
    #expect(await provider.ownedDecks(among: [Self.product]) == .known(["premium"]))
  }

  @Test
  func `with every purchase already here it is restored, and with none there is nothing to find`() async {
    let owner = StoreKitEntitlementProvider(storefront: ScriptedStorefront(owned: [Self.product.productID]))
    #expect(await owner.restore() == .restored)
    #expect(await owner.ownedDecks(among: [Self.product]) == .known(["premium"]))
    let store = ScriptedStorefront()
    let other = StoreKitEntitlementProvider(storefront: store)
    #expect(await other.restore() == .nothingFound)
    #expect(await other.ownedDecks(among: [Self.product]) == .known([]))
    #expect(await store.syncCount == 1)
  }

  @Test(arguments: [
    (StoreKitError.networkError(URLError(.notConnectedToInternet)), RestoreOutcome.offline),
    (.userCancelled, .cancelled),
    (.unknown, .failed),
  ])
  func `a restore that cannot be made says why, and a deck the store still lists stays owned`(
    error: StoreKitError,
    outcome: RestoreOutcome,
  ) async {
    let store = ScriptedStorefront(owned: [Self.product.productID])
    await store.endSyncs(failing: error)
    let provider = StoreKitEntitlementProvider(storefront: store)
    // Before anything is known, a deck found is not one that came back.
    #expect(await provider.restore() == outcome)
    #expect(await provider.ownedDecks(among: [Self.product]) == .known(["premium"]))
    #expect(await provider.restore() == outcome)
  }

  /// A whole read is believed after a restore as after any check. The check
  /// at the end is cut short, so it answers with what the restore learned.
  @Test
  func `a deck the store lists no longer is lost, even after a restore that failed`() async throws {
    let store = ScriptedStorefront(owned: [Self.product.productID])
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(await provider.ownedDecks(among: [Self.product]) == .known(["premium"]))
    // Nobody follows the updates, so the provider is not told.
    await store.deliver(Self.product.productID, isRevoked: true)
    await store.endSyncs(failing: StoreKitError.networkError(URLError(.notConnectedToInternet)))
    #expect(await provider.restore() == .offline)
    #expect(try await store.cutShort { await provider.ownedDecks(among: [Self.product]) } == .known([]))
  }

  @Test
  func `a deck that arrives although the store says it failed counts as restored`() async {
    let store = ScriptedStorefront()
    await store.endSyncs(finding: [Self.product.productID], failing: StoreKitError.unknown)
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(await provider.ownedDecks(among: [Self.product]) == .known([]))
    #expect(await provider.restore() == .restored)
  }

  @Test
  func `a purchase whose signature does not hold is not called nothing, and unlocks nothing`() async {
    let store = ScriptedStorefront()
    await store.listWorthless(Self.product.productID)
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(await provider.restore() == .unverified)
    #expect(await provider.ownedDecks(among: [Self.product]) == .known([]))
  }

  /// Closing Settings cancels the task. The store answers such a task with
  /// nothing owned, which must not read as nothing bought.
  @Test
  func `a read cut short is not nothing found, and the listeners are told to ask`() async throws {
    let store = ScriptedStorefront()
    await store.endSyncs(finding: [Self.product.productID])
    let provider = StoreKitEntitlementProvider(storefront: store)
    var changes = await provider.changes().makeAsyncIterator()
    #expect(try await store.cutShort { await provider.restore() } == .failed)
    #expect(await changes.next() != nil)
    #expect(await provider.ownedDecks(among: [Self.product]) == .known(["premium"]))
  }

  @Test
  func `what a restore cut short is told is not believed, and the last whole answer stands`() async throws {
    let store = ScriptedStorefront(owned: [Self.product.productID])
    let provider = StoreKitEntitlementProvider(storefront: store)
    #expect(await provider.ownedDecks(among: [Self.product]) == .known(["premium"]))
    #expect(try await store.cutShort { await provider.restore() } == .failed)
    #expect(try await store.cutShort { await provider.ownedDecks(among: [Self.product]) } == .known(["premium"]))
  }

  // MARK: Private

  private static let product = DeckProduct(deckID: "premium", productID: "com.example.premium")
}
