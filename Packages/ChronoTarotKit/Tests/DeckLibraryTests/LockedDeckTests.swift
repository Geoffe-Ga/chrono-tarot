import DeckStore
import Foundation
import Settings
import TarotCore
import Testing
import TestSupport
@testable import DeckLibrary

/// What a deck the wearer does not own shows (FR-DECK-3, FR-REF-8, IAP-8,
/// docs/adr/0035): its preview cards and no other, whichever of the
/// library's protocols is asked. Over the packs a Debug build bundles.
struct LockedDeckTests {
  // MARK: Internal

  /// The rule, over every card and both of its images, so nothing about a
  /// locked deck is left to a screen to hide.
  @Test(arguments: [CardImage.card, .thumbnail])
  func `a locked deck's images name exactly its preview cards`(image: CardImage) async throws {
    let library = Self.library()
    let images = try await library.images(inDeck: Self.premium)
    let named = CardPosition.allCases.filter { images.url(image, at: $0) != nil }
    #expect(named.map(\.rawValue) == ["major.04", "major.05", "cups.01", "swords.01"])
    #expect(try await Set(named) == Set(library.deck(id: Self.premium).manifest.previewCards))
    for position in CardPosition.allCases {
      if named.contains(position) {
        #expect(try await library.imageURL(image, at: position, inDeck: Self.premium) == images.url(
          image,
          at: position,
        ))
      } else {
        await #expect(throws: DeckLibraryError.deckNotOwned(Self.premium)) {
          try await library.imageURL(image, at: position, inDeck: Self.premium)
        }
      }
    }
  }

  @Test
  func `every card of a deck shows once it is owned, and only its preview cards again after a refund`() async throws {
    let entitlements = FakeEntitlementProvider()
    let library = Self.library(entitlements)
    #expect(try await Self.shown(in: library, deck: "development") == 78, "the free deck is never locked (IAP-7)")
    #expect(try await Self.shown(in: library, deck: Self.premium) == 4)
    await entitlements.setOwned([Self.premium])
    #expect(try await Self.shown(in: library, deck: Self.premium) == 78)
    #expect(try await library.lockedDecks().isEmpty)
    await entitlements.setOwned([])
    #expect(try await Self.shown(in: library, deck: Self.premium) == 4)
    #expect(try await library.lockedDecks().map(\.id) == [Self.premium])
  }

  /// The preview is the same whether or not the deck is owned, so its page
  /// can stay open through a purchase.
  @Test(arguments: [[], [premium]])
  func `a deck's preview holds its preview cards, what it is and what it is sold as`(owned: Set<String>) async throws {
    let library = Self.library(FakeEntitlementProvider(owned: owned))
    let deck = try await library.deck(id: Self.premium)
    let preview = try await library.preview(ofDeck: Self.premium)
    #expect(preview.id == Self.premium)
    #expect(preview.name == "Premium Test Deck")
    #expect(preview.summary == deck.manifest.provenance.work)
    #expect(preview.cards == deck.manifest.previewCards.map(deck.card))
    #expect(preview.groups == deck.manifest.groups)
    #expect(preview.aspectRatio == deck.manifest.aspectRatio)
    #expect(CardPosition.allCases.count { preview.images.url(.card, at: $0) != nil } == 4)
    #expect(preview.product == DeckProduct(
      deckID: Self.premium,
      productID: "com.creekmasons.ChronoTarot.deck.premium-test",
    ))
  }

  @Test
  func `a free deck is sold as nothing, and an unknown deck has no preview`() async throws {
    let library = Self.library()
    #expect(try await library.preview(ofDeck: "development").product == nil)
    await #expect(throws: DeckLibraryError.deckNotFound("no-such-deck")) {
      try await library.preview(ofDeck: "no-such-deck")
    }
  }

  // MARK: Private

  private static let premium = "premium-test"

  private static func library(_ entitlements: FakeEntitlementProvider = FakeEntitlementProvider()) -> DeckLibrary {
    DeckLibrary(
      source: BundleDeckSource(roots: [Repository.developmentDecks]),
      choices: InMemorySettingsStore(),
      entitlements: entitlements,
    )
  }

  /// How many cards' art `library` shows of the deck.
  private static func shown(in library: DeckLibrary, deck id: String) async throws -> Int {
    let images = try await library.images(inDeck: id)
    return CardPosition.allCases.count { images.url(.card, at: $0) != nil }
  }
}
