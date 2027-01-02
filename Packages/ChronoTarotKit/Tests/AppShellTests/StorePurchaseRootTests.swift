import DecksFeature
import DrawFeature
import Settings
import Testing
import TestSupport
@testable import AppShell

/// The whole app over the provider Release runs on and a scripted store
/// (docs/adr/0037): what arrives from the store reaches the screen, and a
/// purchase or a check that is cut short loses nothing.
@MainActor
@Suite(.timeLimit(.minutes(5)))
struct StorePurchaseRootTests {
  /// Ask to Buy (IAP-6): the approval comes later, from the store alone.
  @Test
  func `a deck waiting for approval is offered for use once it is approved, with nothing tapped`() async throws {
    let store = StoreRoots.store()
    await store.endPurchases(.pending)
    let root = StoreRoots.root(store)
    let following = try await StoreRoots.follow(root, store)
    await StoreRoots.openPage(in: root)
    root.decks.requestPurchase()
    await root.decks.completePurchase()
    #expect(StoreRoots.offer(in: root) == .waitingForApproval)
    #expect(root.decks.ownedDeckIDs == ["development"])
    await store.deliver(StoreRoots.productID)
    try await waitUntil("the deck is owned") { root.decks.ownedDeckIDs.contains(StoreRoots.premium) }
    #expect(StoreRoots.offer(in: root) == .owned)
    try await waitUntil("it is finished") { await store.finished == [StoreRoots.productID] }
    following.cancel()
    try await following.value("the root has stopped following")
    #expect(await store.followerCount == 0)
  }

  /// The control puts Settings away while the App Store's sheet is up, which
  /// cancels the task that is buying (FR-SYS-5).
  @Test
  func `a press of the draw control during a purchase loses neither the draw nor the deck`() async throws {
    let store = StoreRoots.store()
    let root = StoreRoots.root(store)
    let following = try await StoreRoots.follow(root, store)
    await StoreRoots.openPage(in: root)
    await store.holdPurchases()
    root.decks.requestPurchase()
    let buying = Call { await root.decks.completePurchase() }
    try await waitUntil("the purchase is under way") { await store.isPurchaseHeld }
    root.drawFromControl()
    buying.cancel()
    await root.draw.completeRequestedDraw()
    #expect(root.draw.savedDraws == 1)
    await store.releasePurchases()
    try await buying.value("the purchase ends")
    try await waitUntil("the deck is owned") { root.decks.ownedDeckIDs.contains(StoreRoots.premium) }
    try await waitUntil("it is finished") { await store.finished == [StoreRoots.productID] }
    #expect(await store.purchases == [StoreRoots.productID])
    following.cancel()
  }

  /// The store may never answer that a transaction is finished (#253). The
  /// wearer has paid, so their page does not wait for it.
  @Test
  func `a deck bought is offered for use while the store is still finishing its purchase`() async throws {
    let store = StoreRoots.store()
    let root = StoreRoots.root(store)
    let following = try await StoreRoots.follow(root, store)
    await StoreRoots.openPage(in: root)
    await store.holdFinishes()
    root.decks.requestPurchase()
    #expect(StoreRoots.offer(in: root) == .buying)
    let buying = Call { await root.decks.completePurchase() }
    try await buying.value("the purchase ends")
    #expect(StoreRoots.offer(in: root) == .owned)
    #expect(root.decks.purchasesMade == 1)
    try await waitUntil("the store is asked to finish it") { await store.isFinishHeld }
    #expect(await store.finished.isEmpty)
    await store.releaseFinishes()
    following.cancel()
  }

  /// The wearer's own deck, not the free one, whichever task asked first.
  @Test
  func `a first check cut short at launch still opens on the deck the wearer chose`() async throws {
    let store = StoreRoots.store(owned: [StoreRoots.productID])
    let settings = InMemorySettingsStore(choices: [.activeDeck: StoreRoots.premium])
    let root = StoreRoots.root(store, settings: settings)
    try await store.cutShort { await root.draw.loadDeck() }
    #expect(root.draw.deckStatus == .loading, "neither the free deck nor a failure")
    let following = try await StoreRoots.follow(root, store)
    try await waitUntil("the decks are read again") { root.decks.activeDeckID != nil }
    #expect(root.decks.activeDeckID == StoreRoots.premium)
    await root.pageChanged()
    await root.draw.loadDeck()
    #expect(root.draw.deckStatus == .ready(name: "Premium Test Deck"))
    #expect(await settings.value(of: .activeDeck) == StoreRoots.premium)
    following.cancel()
  }
}
