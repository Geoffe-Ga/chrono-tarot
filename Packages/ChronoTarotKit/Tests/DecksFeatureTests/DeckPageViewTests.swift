import DeckLibrary
import DeckStore
import DesignSystem
import Settings
import SwiftUI
import Testing
import TestSupport
@testable import DecksFeature

/// A deck's page lays out in every state (QE-9), and its words never cut
/// off on the narrowest watch (A11Y-2).
@MainActor
struct DeckPageViewTests {
  // MARK: Internal

  @Test
  func `the page lays out loading, ready and failed`() async throws {
    let entitlements = FakeEntitlementProvider(prices: ["premium-test": "2,99 €"])
    let library = DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: InMemorySettingsStore(),
      entitlements: entitlements,
    )
    let model = DecksModel(library: library, store: entitlements)
    let page = DeckPageView(model: model)
    _ = page.body
    await model.load()
    model.open("premium-test")
    _ = page.content
    await model.loadPage()
    let ready = try #require(Rendered.size(of: VStack { page.content }, width: Self.narrowest))
    #expect(ready.height > Self.narrowest, "two rows of cards and the words under them")
    let preview = try await library.preview(ofDeck: "premium-test")
    let cards = try #require(Rendered.size(of: DeckPreviewCards(preview: preview), width: Self.narrowest))
    #expect(cards.height > Self.narrowest)

    let failing = DecksModel(library: ScriptedDeckChoosing(failing: true))
    failing.openedDeckID = "locked"
    await failing.load()
    #expect(failing.page == .failed)
    _ = DeckPageView(model: failing).content
  }

  @Test(arguments: [
    DeckOffer.findingPrice, .noPrice, .forSale(price: "1 234 567,89 CHF"), .buying, .owned, .inUse,
  ])
  func `each offer wraps within the narrowest page and is never cut off`(offer: DeckOffer) throws {
    let view = VStack { Self.offer(offer, failed: false) }
    let size = try #require(Rendered.size(of: view, width: Self.narrowest))
    #expect(size.width <= Self.narrowest)
    let squeezed = try #require(Rendered.size(of: view, width: Self.narrowest, height: 10))
    #expect(squeezed.height == size.height)
  }

  @Test
  func `only a purchase that failed adds the line that says so`() throws {
    let sale = DeckOffer.forSale(price: "2,99 €")
    let plain = try #require(Rendered.size(of: VStack { Self.offer(sale, failed: false) }, width: 300))
    let failed = try #require(Rendered.size(of: VStack { Self.offer(sale, failed: true) }, width: 300))
    #expect(failed.height > plain.height)
  }

  @Test
  func `the Buy button names the price exactly as the store wrote it`() {
    #expect(DeckOfferView.buyTitle(price: "2,99 €", format: "Buy for %@") == "Buy for 2,99 €")
  }

  // MARK: Private

  /// The width a 40 mm watch leaves a page's content, rounded down.
  private static let narrowest = 140.0

  private static func offer(_ offer: DeckOffer, failed: Bool) -> some View {
    DeckOfferView(offer: offer, showsPurchaseFailed: failed) {
      // A layout test buys nothing.
    } use: {
      // And changes no deck.
    }
    .buttonStyle(.plain)
  }
}
