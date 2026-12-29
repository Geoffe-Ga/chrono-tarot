import DeckLibrary
import DeckStore
import Settings
import Testing
import TestSupport
@testable import DecksFeature

/// Which line the list or a deck's page scrolls to as a restore or a purchase
/// ends, and that nothing else scrolls them (UX-5).
@MainActor
struct EndingLineTests {
  // MARK: Internal

  @Test(arguments: [RestoreOutcome.restored, .nothingFound, .cancelled, .failed, .offline, .unverified])
  func `a restore from the list is told on the list, however it ends`(outcome: RestoreOutcome) async {
    let model = await Self.listed(FakeEntitlementProvider(restoreOutcome: outcome))
    #expect(model.endings == 0, "opening Settings is no ending")
    #expect(model.endingLine(on: nil) == nil)
    await Self.restore(model)
    #expect(model.endings == 1)
    #expect(model.endingLine(on: nil) == outcome.copy)
    #expect(model.endingLine(on: Self.premium) == nil)
  }

  @Test
  func `a restore from a deck's page is told there, and going back or opening Settings again is no ending`() async {
    let model = await Self.opened(FakeEntitlementProvider(restoreOutcome: .nothingFound))
    await Self.restore(model)
    #expect(model.endings == 1)
    #expect(model.endingLine(on: Self.premium) == .restoreNothing)
    #expect(model.endingLine(on: nil) == nil, "the list lies under the page, and must not move")
    model.openedDeckID = nil
    model.openOnList()
    await model.load()
    #expect(model.endings == 1)
    #expect(model.endingLine(on: nil) == nil)
  }

  @Test
  func `a restore that brings the open deck is told by the line that says it is owned`() async {
    let model = await Self.opened(FakeEntitlementProvider(prices: Self.prices, restorable: [Self.premium]))
    await Self.restore(model)
    #expect(model.endings == 1)
    #expect(model.endingLine(on: Self.premium) == .deckOwned)
  }

  @Test(arguments: [
    (PurchaseOutcome.bought, SettingsCopy.deckOwned),
    (.pending, .waitingForApproval),
    (.failed, .buyFailed),
    (.offline, .buyOffline),
    (.unverified, .buyUnverified),
  ])
  func `a purchase is told on its deck's page`(outcome: PurchaseOutcome, line: SettingsCopy) async {
    let model = await Self.opened(FakeEntitlementProvider(prices: Self.prices, outcome: outcome))
    model.requestPurchase()
    await model.completePurchase()
    #expect(model.endings == 1)
    #expect(model.endingLine(on: Self.premium) == line)
    #expect(model.endingLine(on: nil) == nil)
  }

  @Test
  func `a purchase cancelled brings no line, and one whose page has closed none either`() async {
    let cancelled = await Self.opened(FakeEntitlementProvider(prices: Self.prices, outcome: .cancelled))
    cancelled.requestPurchase()
    await cancelled.completePurchase()
    #expect(cancelled.endings == 0)

    let entitlements = FakeEntitlementProvider(prices: Self.prices, outcome: .failed)
    let probe = DeckPageProbe()
    let store = HookedDeckStore(store: entitlements, whileBuying: { probe.model?.openedDeckID = nil })
    let closed = await Self.opened(entitlements, selling: store)
    probe.model = closed
    closed.requestPurchase()
    await closed.completePurchase()
    #expect(closed.endings == 0)
  }

  /// The views scroll: nothing above reaches the wrist otherwise.
  @Test
  func `the list and a deck's page each scroll to their own line, which carries its copy`() throws {
    let folder = "Packages/ChronoTarotKit/Sources/DecksFeature"
    let list = try Repository.sourceLines("\(folder)/SettingsView.swift")
    #expect(list.contains(".reveals(decks.endingLine(on: nil), after: decks.endings, isRow: true)"))
    let page = try Repository.sourceLines("\(folder)/DeckPageView.swift")
    #expect(page.contains(".reveals(model.endingLine(on: model.openedDeckID), after: model.endings)"))
    #expect(try Repository.sourceLines("\(folder)/DeckPageLine.swift").contains(".revealed(as: copy)"))
  }

  // MARK: Private

  private static let premium = "premium-test"
  private static let prices = [premium: "2,99 €"]

  private static func restore(_ model: DecksModel) async {
    model.requestRestore()
    await model.completeRestore()
  }

  private static func listed(
    _ entitlements: FakeEntitlementProvider,
    selling store: (any DeckSelling)? = nil,
  ) async -> DecksModel {
    let library = DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: InMemorySettingsStore(),
      entitlements: entitlements,
    )
    let model = DecksModel(library: library, store: store ?? entitlements) { _ in
      // Nobody is listening.
    }
    await model.load()
    return model
  }

  /// A model with the premium deck's page open and read.
  private static func opened(
    _ entitlements: FakeEntitlementProvider,
    selling store: (any DeckSelling)? = nil,
  ) async -> DecksModel {
    let model = await listed(entitlements, selling: store)
    model.open(premium)
    await model.loadPage()
    return model
  }
}
