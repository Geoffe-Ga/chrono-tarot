import Foundation
import TarotCore
import Testing
import TestSupport
@testable import DeckLibrary

/// What a feature that only shows decks reads through ``DeckBrowsing``: the
/// one active deck, and where its images are (docs/adr/0021).
struct DeckBrowsingTests {
  // MARK: Internal

  @Test
  func `the active deck is the default deck until another is chosen`() async throws {
    let premium = try DeckLibraryTests.variant(
      of: "fixture-deck",
      id: "premium-deck",
      access: DeckLibraryTests.premiumAccess,
    )
    let library = try DeckLibrary(source: FixtureDeckSource(packs: [premium, FixtureDeckSource.pack("fixture-deck")]))
    let browsing: any DeckBrowsing = library
    #expect(try await browsing.activeDeck().manifest.id == "fixture-deck")
    #expect(try await browsing.activeDeck() == library.defaultDeck())
  }

  @Test
  func `a deck's images find a thumbnail under thumbs and a card under cards`() async throws {
    let library = try DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck"))
    let images = try await library.images(inDeck: "fixture-deck")
    let card = try #require(images.url(.card, at: Self.fool))
    let thumbnail = try #require(images.url(.thumbnail, at: Self.fool))
    #expect(card.pathComponents.suffix(3) == ["fixture-deck", "cards", "major.00.heic"])
    #expect(thumbnail.pathComponents.suffix(3) == ["fixture-deck", "thumbs", "major.00.heic"])
    #expect(try await card == library.imageURL(.card, at: Self.fool, inDeck: "fixture-deck"))
    #expect(try await thumbnail == library.imageURL(.thumbnail, at: Self.fool, inDeck: "fixture-deck"))
  }

  @Test
  func `the images of an unknown deck are a typed error`() async throws {
    let library = try DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck"))
    await #expect(throws: DeckLibraryError.deckNotFound("waite-smith-1909")) {
      try await library.images(inDeck: "waite-smith-1909")
    }
  }

  @Test
  func `browsing the active deck and its images reads the source once`() async throws {
    let source = try CountingDeckSource(wrapping: FixtureDeckSource.fixtures("fixture-deck"))
    let browsing: any DeckBrowsing = DeckLibrary(source: source)
    let deck = try await browsing.activeDeck()
    _ = try await browsing.images(inDeck: deck.manifest.id)
    _ = try await browsing.activeDeck()
    #expect(await source.loads == 1)
  }

  // MARK: Private

  private static let fool = CardPosition.allCases[0]
}
