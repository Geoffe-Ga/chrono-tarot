import DeckLibrary
import DeckStore
import Settings
import Testing
import TestSupport
@testable import DecksFeature

/// What a deck's page says and plays as a purchase ends (IAP-6, UX-5).
@MainActor
struct PurchaseEndingTests {
  // MARK: Internal

  @Test(arguments: [
    (PurchaseOutcome.failed, PurchaseProblem.failed),
    (.offline, .offline),
    (.unverified, .unverified),
  ])
  func `a purchase with a problem says which, plays the failure, and is offered again`(
    outcome: PurchaseOutcome,
    problem: PurchaseProblem,
  ) async {
    let model = await Self.bought(endingIn: outcome)
    #expect(Self.offer(of: model) == .forSale(price: Self.price))
    #expect(model.purchaseProblem == problem)
    #expect(model.purchaseFailures == 1)
    #expect(model.purchasesMade == 0)
    model.requestPurchase()
    #expect(model.purchaseProblem == nil, "gone at the next try")
    await model.completePurchase()
    #expect(model.purchaseFailures == 2)
    model.openedDeckID = nil
    #expect(model.purchaseProblem == nil)
    model.open(Self.premium)
    #expect(model.purchaseProblem == nil, "and once the page closes")
  }

  @Test
  func `each problem has a line of its own`() {
    #expect(PurchaseProblem.failed.copy == .buyFailed)
    #expect(PurchaseProblem.offline.copy == .buyOffline)
    #expect(PurchaseProblem.unverified.copy == .buyUnverified)
  }

  @Test
  func `a deck bought plays the success, and one cancelled says and plays nothing`() async {
    let bought = await Self.bought(endingIn: .bought)
    #expect(bought.purchasesMade == 1)
    #expect(bought.purchaseFailures == 0)
    let cancelled = await Self.bought(endingIn: .cancelled)
    #expect(Self.offer(of: cancelled) == .forSale(price: Self.price))
    #expect(cancelled.purchaseProblem == nil)
    #expect(cancelled.purchasesMade + cancelled.purchaseFailures == 0)
  }

  /// A haptic never carries meaning alone (UX-5), so with its page closed a
  /// failed purchase plays nothing.
  @Test
  func `a purchase that fails once its page has closed plays nothing`() async {
    let entitlements = FakeEntitlementProvider(prices: [Self.premium: Self.price], outcome: .failed)
    let probe = DeckPageProbe()
    let store = HookedDeckStore(store: entitlements, whileBuying: { probe.model?.openedDeckID = nil })
    let model = await Self.opened(entitlements, store: store)
    probe.model = model
    model.requestPurchase()
    await model.completePurchase()
    #expect(model.purchaseFailures == 0)
    model.open(Self.premium)
    #expect(model.purchaseProblem == nil)
  }

  @Test
  func `a purchase that waits for approval says so, plays nothing, and cannot be asked for twice`() async {
    let model = await Self.bought(endingIn: .pending)
    #expect(Self.offer(of: model) == .waitingForApproval)
    #expect(model.purchaseProblem == nil)
    #expect(model.purchasesMade + model.purchaseFailures == 0)
    model.requestPurchase()
    #expect(model.purchasesAsked == 1)
    model.openedDeckID = nil
    model.open(Self.premium)
    await model.loadPage()
    #expect(Self.offer(of: model) == .waitingForApproval, "still, when its page opens again")
  }

  @Test
  func `once approved the deck is offered for use, and a refund later does not bring the wait back`() async {
    let entitlements = FakeEntitlementProvider(prices: [Self.premium: Self.price], outcome: .pending)
    let model = await Self.opened(entitlements, store: entitlements)
    model.requestPurchase()
    await model.completePurchase()
    await entitlements.setOwned([Self.premium])
    await model.load()
    #expect(Self.offer(of: model) == .owned)
    await entitlements.setOwned([])
    await model.load()
    #expect(Self.offer(of: model) == .forSale(price: Self.price))
  }

  /// The store never says that a request was declined.
  @Test
  func `opening Settings again shows the list, and offers a deck that was waiting for sale`() async {
    let model = await Self.bought(endingIn: .pending)
    model.openOnList()
    #expect(model.page == nil)
    model.open(Self.premium)
    await model.loadPage()
    #expect(Self.offer(of: model) == .forSale(price: Self.price))
  }

  /// Settings closed between the tap and the view's task. Opening it again
  /// starts that task, and the App Store's sheet must not come up by itself.
  @Test
  func `a purchase never begun is dropped when Settings opens again, and can be asked for anew`() async {
    let entitlements = FakeEntitlementProvider(prices: [Self.premium: Self.price])
    let model = await Self.opened(entitlements, store: entitlements)
    model.requestPurchase()
    model.openOnList()
    await model.completePurchase()
    #expect(await entitlements.purchases.isEmpty)
    model.open(Self.premium)
    await model.loadPage()
    #expect(Self.offer(of: model) == .forSale(price: Self.price))
  }

  /// The order in which the view opens and starts its tasks is SwiftUI's, so
  /// nothing may be left for them once Settings has closed.
  @Test
  func `a purchase never begun is dropped as Settings closes, before anything can begin it`() async {
    let entitlements = FakeEntitlementProvider(prices: [Self.premium: Self.price])
    let model = await Self.opened(entitlements, store: entitlements)
    model.requestPurchase()
    model.dropUnbegunRequests()
    await model.completePurchase()
    #expect(await entitlements.purchases.isEmpty)
    #expect(Self.offer(of: model) == .forSale(price: Self.price))
  }

  @Test
  func `a purchase under way goes on when Settings closes`() async {
    let entitlements = FakeEntitlementProvider(prices: [Self.premium: Self.price])
    let probe = DeckPageProbe()
    let store = HookedDeckStore(store: entitlements, whileBuying: {
      probe.model?.dropUnbegunRequests()
      probe.offers.append(Self.offer(of: probe.model))
    })
    let model = await Self.opened(entitlements, store: store)
    probe.model = model
    model.requestPurchase()
    await model.completePurchase()
    #expect(probe.offers == [.buying])
    #expect(await entitlements.purchases.count == 1)
    #expect(Self.offer(of: model) == .owned)
  }

  @Test
  func `a purchase under way goes on when Settings opens again, and no other is begun`() async {
    let entitlements = FakeEntitlementProvider(prices: [Self.premium: Self.price])
    let probe = DeckPageProbe()
    let store = HookedDeckStore(store: entitlements, whileBuying: {
      probe.model?.openOnList()
      probe.model?.open(Self.premium)
      await probe.model?.loadPage()
      probe.offers.append(Self.offer(of: probe.model))
    })
    let model = await Self.opened(entitlements, store: store)
    probe.model = model
    model.requestPurchase()
    await model.completePurchase()
    #expect(probe.offers == [.buying])
    #expect(await entitlements.purchases.count == 1)
    #expect(Self.offer(of: model) == .owned)
  }

  /// The view plays them, and calls the model as it opens and closes:
  /// nothing above reaches the wrist otherwise.
  @Test
  func `the Settings screen plays both, opens on its list, and drops what was never begun as it closes`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DecksFeature/SettingsView.swift")
    #expect(lines.contains(".sensoryFeedback(Haptics.saved, trigger: decks.purchasesMade)"))
    #expect(lines.contains(".sensoryFeedback(Haptics.failed, trigger: decks.purchaseFailures)"))
    #expect(lines.contains(".onAppear { decks.openOnList() }"))
    #expect(lines.contains(".onDisappear { decks.dropUnbegunRequests() }"))
  }

  // MARK: Private

  private static let premium = "premium-test"
  private static let price = "2,99 €"

  /// A model with the premium deck's page open, after one purchase that
  /// ended as `outcome`.
  private static func bought(endingIn outcome: PurchaseOutcome) async -> DecksModel {
    let entitlements = FakeEntitlementProvider(prices: [premium: price], outcome: outcome)
    let model = await opened(entitlements, store: entitlements)
    model.requestPurchase()
    await model.completePurchase()
    return model
  }

  private static func opened(_ entitlements: FakeEntitlementProvider, store: any DeckSelling) async -> DecksModel {
    let library = DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: InMemorySettingsStore(),
      entitlements: entitlements,
    )
    let model = DecksModel(library: library, store: store)
    await model.load()
    model.open(premium)
    await model.loadPage()
    return model
  }

  private static func offer(of model: DecksModel?) -> DeckOffer? {
    guard case let .ready(_, offer) = model?.page else {
      return nil
    }

    return offer
  }
}
