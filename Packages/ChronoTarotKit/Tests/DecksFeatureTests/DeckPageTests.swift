import DeckLibrary
import DeckStore
import Settings
import TarotCore
import Testing
import TestSupport
@testable import DecksFeature

/// The page of a deck the wearer does not own (FR-DECK-3, IAP-8,
/// docs/adr/0035): what it shows, the price's three states, buying, and how
/// it follows what is owned. Over the packs a Debug build bundles.
@MainActor
struct DeckPageTests {
  // MARK: Internal

  @Test
  func `the page of a locked deck shows exactly its preview cards, its description and its price`() async throws {
    let entitlements = Self.selling()
    let library = Self.library(entitlements)
    let model = await Self.opened(library, store: entitlements)
    guard case let .ready(preview, offer) = model.page else {
      Issue.record("the page should be ready, not \(String(describing: model.page))")
      return
    }

    let deck = try await library.deck(id: Self.premium)
    #expect(preview.cards.map(\.position) == deck.manifest.previewCards)
    #expect(preview.cards.count == 4)
    #expect(preview.summary == deck.manifest.provenance.work)
    #expect(offer == .forSale(price: Self.price))
  }

  @Test
  func `only a listed deck the wearer does not own opens a page`() async {
    let entitlements = Self.selling()
    let model = DecksModel(library: Self.library(entitlements), store: entitlements)
    model.open(Self.premium)
    #expect(model.page == nil, "the list has not been read")
    await model.load()
    for id in ["development", "no-such-deck"] {
      model.open(id)
      #expect(model.page == nil)
    }
    await model.loadPage()
    model.requestPurchase()
    #expect(model.purchasesAsked == 0)
    model.open(Self.premium)
    #expect(model.page == .loading)
    model.closePage()
    #expect(model.page == nil)
  }

  @Test
  func `until the price is known the page says it is being asked for, and nothing can be bought`() async {
    let entitlements = Self.selling()
    let probe = Probe()
    let store = HookedDeckStore(store: entitlements, whilePricing: {
      probe.offers.append(Self.offer(of: probe.model))
      probe.model?.requestPurchase()
    })
    let model = await Self.listed(Self.library(entitlements), store: store)
    probe.model = model
    model.open(Self.premium)
    await model.loadPage()
    #expect(probe.offers == [.findingPrice])
    #expect(model.purchasesAsked == 0)
    #expect(Self.offer(of: model) == .forSale(price: Self.price))
  }

  @Test
  func `a price that cannot be had says so, sells nothing, and is asked for again when the page opens again`() async {
    let entitlements = FakeEntitlementProvider()
    let library = Self.library(entitlements)
    let model = await Self.opened(library, store: entitlements)
    #expect(Self.offer(of: model) == .noPrice)
    model.requestPurchase()
    #expect(model.purchasesAsked == 0)
    model.closePage()
    model.open(Self.premium)
    await model.loadPage()
    #expect(Self.offer(of: model) == .noPrice)
  }

  @Test
  func `a price that arrives once the page has closed is not shown on the next one`() async {
    let entitlements = Self.selling()
    let probe = Probe()
    let store = HookedDeckStore(store: entitlements, whilePricing: { probe.model?.closePage() })
    let model = await Self.listed(Self.library(entitlements), store: store)
    probe.model = model
    model.open(Self.premium)
    await model.loadPage()
    #expect(model.page == nil)
    #expect(model.price == .finding, "the answer came too late")
    model.open(Self.premium)
    #expect(model.page == .loading)
    #expect(model.price == .finding)
  }

  @Test
  func `buying asks the provider for the deck's product, and the open page then offers to use the deck`() async {
    let entitlements = Self.selling()
    let library = Self.library(entitlements)
    let probe = Probe()
    let store = HookedDeckStore(store: entitlements, whileBuying: {
      probe.offers.append(Self.offer(of: probe.model))
      // Once: were a second purchase to start, it must fail this test, not
      // go on starting others.
      guard probe.offers.count == 1 else {
        return
      }

      probe.model?.requestPurchase()
      await probe.model?.completePurchase()
    })
    let model = await Self.opened(library, store: store)
    probe.model = model
    model.requestPurchase()
    #expect(model.purchasesAsked == 1, "the view's task is keyed on it")
    await model.completePurchase()
    #expect(probe.offers == [.buying])
    #expect(await entitlements.purchases == [
      DeckProduct(deckID: Self.premium, productID: "com.creekmasons.ChronoTarot.deck.premium-test"),
    ], "a second tap buys nothing twice")
    #expect(Self.offer(of: model) == .owned)
    #expect(model.activeDeckID == "development", "buying a deck does not change the one in use")
    model.requestChoice(of: Self.premium)
    await model.completeChoice()
    #expect(Self.offer(of: model) == .inUse)
    await model.completePurchase()
    #expect(await entitlements.purchases.count == 1)
  }

  @Test
  func `a failed purchase says so until the next try or the page closes, and a cancelled one says nothing`() async {
    for (outcome, says) in [(PurchaseOutcome.failed, true), (.cancelled, false)] {
      let entitlements = Self.selling(outcome: outcome)
      let model = await Self.opened(Self.library(entitlements), store: entitlements)
      model.requestPurchase()
      await model.completePurchase()
      #expect(Self.offer(of: model) == .forSale(price: Self.price))
      #expect(model.showsPurchaseFailed == says)
      model.requestPurchase()
      #expect(!model.showsPurchaseFailed)
      await model.completePurchase()
      model.closePage()
      #expect(!model.showsPurchaseFailed)
      model.open(Self.premium)
      #expect(!model.showsPurchaseFailed)
    }
  }

  /// A purchase on another device, and then a refund (IAP-4): the list is
  /// read again, as AppShell has it read, and the open page follows.
  @Test
  func `an open page follows a deck that becomes owned elsewhere, and one that is lost again`() async {
    let entitlements = Self.selling()
    let model = await Self.opened(Self.library(entitlements), store: entitlements)
    await entitlements.setOwned([Self.premium])
    await model.load()
    #expect(Self.offer(of: model) == .owned)
    #expect(model.ownedDeckIDs == ["development", Self.premium])
    await entitlements.setOwned([])
    await model.load()
    #expect(Self.offer(of: model) == .forSale(price: Self.price))
    #expect(model.ownedDeckIDs == ["development"])
  }

  /// IAP-8, through the model and past it: the library refuses even if the
  /// list did not.
  @Test
  func `a locked deck cannot be made active from its page`() async {
    let entitlements = Self.selling()
    let library = Self.library(entitlements)
    let model = await Self.opened(library, store: entitlements)
    model.requestChoice(of: Self.premium)
    #expect(model.choicesAsked == 0)
    await model.completeChoice()
    await #expect(throws: DeckLibraryError.deckNotOwned(Self.premium)) { try await library.choose(deck: Self.premium) }
    await model.load()
    #expect(model.activeDeckID == "development")
  }

  // MARK: Private

  /// The model a hook asks about, and what it saw.
  @MainActor
  private final class Probe {
    var model: DecksModel?
    var offers: [DeckOffer?] = []
  }

  private static let premium = "premium-test"

  /// A price as a store would write it for a wearer in France.
  private static let price = "2,99 €"

  private static func selling(outcome: PurchaseOutcome = .bought) -> FakeEntitlementProvider {
    FakeEntitlementProvider(prices: [premium: price], outcome: outcome)
  }

  private static func library(_ entitlements: FakeEntitlementProvider) -> DeckLibrary {
    DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: InMemorySettingsStore(),
      entitlements: entitlements,
    )
  }

  private static func listed(_ library: DeckLibrary, store: any DeckSelling) async -> DecksModel {
    let model = DecksModel(library: library, store: store)
    await model.load()
    return model
  }

  /// A model with the premium deck's page open and read.
  private static func opened(_ library: DeckLibrary, store: any DeckSelling) async -> DecksModel {
    let model = await listed(library, store: store)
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
