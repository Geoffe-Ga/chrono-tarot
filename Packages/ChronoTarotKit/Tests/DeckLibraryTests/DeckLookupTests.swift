import Foundation
import TarotCore
import Testing
import TestSupport
@testable import DeckLibrary

/// What a feature that shows saved draws reads through ``DeckLookup``: any
/// deck by its id, with its manifest, and where its images are, never a
/// draw or the active deck (docs/adr/0025).
struct DeckLookupTests {
  // MARK: Internal

  @Test
  func `a deck is found by its id, with the manifest that gives its theme and aspect ratio`() async throws {
    let premium = try DeckLibraryTests.variant(
      of: "fixture-deck",
      id: "premium-deck",
      access: DeckLibraryTests.premiumAccess,
    )
    let library = try DeckLibrary(source: FixtureDeckSource(packs: [FixtureDeckSource.pack("fixture-deck"), premium]))
    let lookup: any DeckLookup = library
    let deck = try await lookup.deck(id: "premium-deck")
    #expect(deck.manifest.id == "premium-deck")
    #expect(deck.manifest.aspectRatio.width == 11 && deck.manifest.aspectRatio.height == 19)
    #expect(try await deck.manifest.theme == library.deck(id: "premium-deck").manifest.theme)
  }

  @Test
  func `a deck's thumbnail and card are found by position, one at a time or all at once`() async throws {
    let lookup: any DeckLookup = try DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck"))
    let images = try await lookup.images(inDeck: "fixture-deck")
    let thumbnail = try await lookup.imageURL(.thumbnail, at: Self.fool, inDeck: "fixture-deck")
    #expect(thumbnail.pathComponents.suffix(3) == ["fixture-deck", "thumbs", "major.00.heic"])
    #expect(thumbnail == images.url(.thumbnail, at: Self.fool))
    #expect(try await lookup.imageURL(.card, at: Self.fool, inDeck: "fixture-deck") == images.url(.card, at: Self.fool))
  }

  @Test
  func `an unknown deck is a typed error`() async throws {
    let lookup: any DeckLookup = try DeckLibrary(source: FixtureDeckSource.fixtures("fixture-deck"))
    await #expect(throws: DeckLibraryError.deckNotFound("waite-smith-1909")) {
      try await lookup.deck(id: "waite-smith-1909")
    }
  }

  // MARK: Private

  private static let fool = CardPosition.allCases[0]
}
