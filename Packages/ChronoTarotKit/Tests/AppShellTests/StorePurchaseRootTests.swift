import DeckLibrary
import DecksFeature
import DeckStore
import DrawFeature
import Foundation
import Journal
import Settings
import Testing
import TestSupport
@testable import AppShell

/// The whole app over the provider Release runs on and a scripted store
/// (docs/adr/0037): what arrives from the store reaches the screen, and a
/// purchase or a check that is cut short loses nothing.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct StorePurchaseRootTests {
  // MARK: Internal

  /// Ask to Buy (IAP-6): the approval comes later, from the store alone.
  @Test
  func `a deck waiting for approval is offered for use once it is approved, with nothing tapped`() async throws {
    let store = Self.store()
    await store.endPurchases(.pending)
    let root = Self.root(store)
    let following = try await Self.follow(root, store)
    await Self.openPage(in: root)
    root.decks.requestPurchase()
    await root.decks.completePurchase()
    #expect(Self.offer(in: root) == .waitingForApproval)
    #expect(root.decks.ownedDeckIDs == ["development"])
    await store.deliver(Self.productID)
    try await waitUntil("the deck is owned") { root.decks.ownedDeckIDs.contains(Self.premium) }
    #expect(Self.offer(in: root) == .owned)
    #expect(await store.finished == [Self.productID])
    following.cancel()
    try await following.value("the root has stopped following")
    #expect(await store.followerCount == 0)
  }

  /// The control puts Settings away while the App Store's sheet is up, which
  /// cancels the task that is buying (FR-SYS-5).
  @Test
  func `a press of the draw control during a purchase loses neither the draw nor the deck`() async throws {
    let store = Self.store()
    let root = Self.root(store)
    let following = try await Self.follow(root, store)
    await Self.openPage(in: root)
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
    try await waitUntil("the deck is owned") { root.decks.ownedDeckIDs.contains(Self.premium) }
    #expect(await store.finished == [Self.productID])
    #expect(await store.purchases == [Self.productID])
    following.cancel()
  }

  /// The wearer's own deck, not the free one, whichever task asked first.
  @Test
  func `a first check cut short at launch still opens on the deck the wearer chose`() async throws {
    let store = Self.store(owned: [Self.productID])
    let settings = InMemorySettingsStore(choices: [.activeDeck: Self.premium])
    let root = Self.root(store, settings: settings)
    try await store.cutShort { await root.draw.loadDeck() }
    #expect(root.draw.deckStatus == .loading, "neither the free deck nor a failure")
    let following = try await Self.follow(root, store)
    try await waitUntil("the decks are read again") { root.decks.activeDeckID != nil }
    #expect(root.decks.activeDeckID == Self.premium)
    await root.pageChanged()
    await root.draw.loadDeck()
    #expect(root.draw.deckStatus == .ready(name: "Premium Test Deck"))
    #expect(await settings.value(of: .activeDeck) == Self.premium)
    following.cancel()
  }

  // MARK: Private

  private static let premium = "premium-test"
  private static let productID = "com.creekmasons.ChronoTarot.deck.premium-test"

  private static func store(owned: [String] = []) -> ScriptedStorefront {
    ScriptedStorefront(owned: owned, prices: [productID: "2,99 €"])
  }

  /// Runs what the root view runs for as long as the app is open, once it is
  /// listening to the store.
  private static func follow(_ root: CompositionRoot, _ store: ScriptedStorefront) async throws -> Call<Void> {
    let following = Call { await root.followEntitlements() }
    try await waitUntil("the app listens to the store") { await store.followerCount == 1 }
    return following
  }

  private static func openPage(in root: CompositionRoot) async {
    await root.decks.load()
    root.decks.open(premium)
    await root.decks.loadPage()
  }

  private static func offer(in root: CompositionRoot) -> DeckOffer? {
    guard case let .ready(_, offer) = root.decks.page else {
      return nil
    }

    return offer
  }

  private static func root(
    _ store: ScriptedStorefront,
    settings: InMemorySettingsStore = InMemorySettingsStore(),
  ) -> CompositionRoot {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return CompositionRoot(
      generator: SeededGenerator(seed: 7),
      deckSource: BundleDeckSource(roots: [Repository.developmentDecks]),
      entitlements: StoreKitEntitlementProvider(storefront: store),
      journal: InMemoryJournalStore(),
      settings: settings,
      clock: ImmediateClock(),
      turnClock: ImmediateClock(),
      makeID: SequentialIDs().next,
      timeZone: { .gmt },
      now: { Date(timeIntervalSince1970: 0) },
      calendar: calendar,
    )
  }
}
