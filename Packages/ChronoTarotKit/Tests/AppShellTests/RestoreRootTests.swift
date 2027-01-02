import DecksFeature
import DeckStore
import Settings
import Testing
import TestSupport
@testable import AppShell

/// Restoring purchases in the whole app, over the provider Release runs on
/// and a scripted store (IAP-5, docs/adr/0037).
@MainActor
@Suite(.timeLimit(.minutes(5)))
struct RestoreRootTests {
  /// The choice outlived the deck (docs/adr/0030), as on a new watch whose
  /// purchases have not come yet.
  @Test
  func `a deck restored is in use again if it is the one the wearer chose`() async throws {
    let store = StoreRoots.store()
    await store.endSyncs(finding: [StoreRoots.productID])
    let settings = InMemorySettingsStore(choices: [.activeDeck: StoreRoots.premium])
    let root = StoreRoots.root(store, settings: settings)
    let following = try await StoreRoots.follow(root, store)
    await StoreRoots.openPage(in: root)
    #expect(root.decks.activeDeckID == "development")
    #expect(await store.syncCount == 0, "opening Settings and a page asks for no password")
    root.decks.requestRestore()
    await root.decks.completeRestore()
    #expect(root.decks.restoreOutcome == .restored)
    #expect(root.decks.activeDeckID == StoreRoots.premium)
    #expect(StoreRoots.offer(in: root) == .inUse)
    following.cancel()
  }

  /// Closing Settings cancels the task that is restoring, and the store goes
  /// on. The app's own task, which nothing cancels, then reads what is owned.
  @Test
  func `a deck that is restored once Settings has closed still arrives`() async throws {
    let store = StoreRoots.store()
    await store.endSyncs(finding: [StoreRoots.productID])
    await store.holdSyncs()
    let root = StoreRoots.root(store)
    let following = try await StoreRoots.follow(root, store)
    await StoreRoots.openPage(in: root)
    root.decks.requestRestore()
    let restoring = Call { await root.decks.completeRestore() }
    try await waitUntil("the store is restoring") { await store.isSyncHeld }
    restoring.cancel()
    await store.releaseSyncs()
    try await restoring.value("the restore ends")
    try await waitUntil("the deck is owned") { root.decks.ownedDeckIDs.contains(StoreRoots.premium) }
    #expect(root.decks.restoreOutcome == nil)
    #expect(await store.syncCount == 1)
    following.cancel()
  }
}
