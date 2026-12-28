import DeckLibrary
import DeckStore
import Settings
import SwiftUI
import Testing
import TestSupport
@testable import DecksFeature

/// The restore button and its line lay out within the narrowest watch
/// (A11Y-2), and a deck's page carries them until the deck is owned (IAP-5).
@MainActor
struct RestoreViewTests {
  // MARK: Internal

  @Test(arguments: [RestoreOutcome.restored, .nothingFound, .cancelled, .failed, .offline, .unverified])
  func `the line that says how it ended is added under the button and never cut off`(
    outcome: RestoreOutcome,
  ) async throws {
    let model = await Self.model(FakeEntitlementProvider(restoreOutcome: outcome))
    let view = VStack { RestoreView(model: model, identifier: "decks.restore") }.buttonStyle(.plain)
    let button = try #require(Rendered.size(of: view, width: Self.narrowest))
    model.requestRestore()
    _ = try #require(Rendered.size(of: view, width: Self.narrowest))
    await model.completeRestore()
    let said = try #require(Rendered.size(of: view, width: Self.narrowest))
    #expect(said.width <= Self.narrowest)
    #expect(said.height > button.height)
    let squeezed = try #require(Rendered.size(of: view, width: Self.narrowest, height: 10))
    #expect(squeezed.height == said.height)
  }

  @Test
  func `a deck's page offers it only while the deck is not owned`() {
    for offer in [DeckOffer.findingPrice, .noPrice, .forSale(price: "2,99 €"), .buying, .waitingForApproval] {
      #expect(!offer.isOwned)
    }
    #expect(DeckOffer.owned.isOwned)
    #expect(DeckOffer.inUse.isOwned)
  }

  @Test
  func `a deck's page shows how a restore ended, until the deck is owned`() async throws {
    let store = FakeEntitlementProvider(prices: ["premium-test": "2,99 €"])
    let model = await Self.model(store)
    model.open("premium-test")
    await model.loadPage()
    let plain = try #require(Self.pageSize(model))
    model.requestRestore()
    await model.completeRestore()
    let said = try #require(Self.pageSize(model))
    #expect(said.height > plain.height, "the page shows how the restore ended")
    await store.setOwned(["premium-test"])
    await model.load()
    #expect(model.restoreOutcome == .nothingFound)
    let owned = try #require(Self.pageSize(model))
    #expect(owned.height < said.height, "and no longer once the deck is owned")
  }

  // MARK: Private

  /// The width a 40 mm watch leaves a page's content, rounded down.
  private static let narrowest = 140.0

  /// The size of the page as the model stands now.
  private static func pageSize(_ model: DecksModel) -> CGSize? {
    Rendered.size(of: VStack { DeckPageView(model: model).content }.buttonStyle(.plain), width: narrowest)
  }

  private static func model(_ store: FakeEntitlementProvider) async -> DecksModel {
    let library = DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: InMemorySettingsStore(),
      entitlements: store,
    )
    let model = DecksModel(library: library, store: store) { _ in
      // Nobody is listening.
    }
    await model.load()
    return model
  }
}
