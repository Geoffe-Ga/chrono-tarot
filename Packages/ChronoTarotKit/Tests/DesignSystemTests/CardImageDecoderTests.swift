import Foundation
import Testing
import TestSupport
@testable import DesignSystem

/// Card art is decoded at display size, off the main actor (DATA-3).
struct CardImageDecoderTests {
  // MARK: Internal

  @Test
  func `a card is decoded no larger than the size asked for, keeping its proportions`() async throws {
    let image = try await CardImageDecoder().decode(Self.card, maxPixelSize: 100)
    #expect(max(image.pixelWidth, image.pixelHeight) <= 100)
    #expect(image.pixelHeight > image.pixelWidth, "an 11:19 card stays taller than it is wide")
  }

  @Test
  func `a card is never enlarged past its own size`() async throws {
    let image = try await CardImageDecoder().decode(Self.card, maxPixelSize: 4000)
    #expect(image.pixelWidth == 308)
    #expect(image.pixelHeight == 532)
  }

  @Test(arguments: [-1, 0, 1, CardImageDecoder.minimumPixelSize - 1])
  func `a size below the minimum is a typed error, never an unbounded or failed decode`(size: Int) async {
    await #expect(throws: CardImageError.tooSmall(size)) {
      try await CardImageDecoder().decode(Self.card, maxPixelSize: size)
    }
  }

  @Test
  func `the minimum size decodes within it`() async throws {
    let size = CardImageDecoder.minimumPixelSize
    let image = try await CardImageDecoder().decode(Self.card, maxPixelSize: size)
    #expect(max(image.pixelWidth, image.pixelHeight) <= size)
  }

  @Test
  func `a file that does not exist is a typed error`() async {
    let missing = Repository.developmentDecks.appending(path: "development/cards/missing.heic")
    await #expect(throws: CardImageError.unreadable(missing)) {
      try await CardImageDecoder().decode(missing, maxPixelSize: 100)
    }
  }

  @Test
  func `a file that holds no image is a typed error`() async {
    let empty = Repository.fixtures.appending(path: "decks/fixture-deck/cards/major.00.heic")
    await #expect(throws: CardImageError.self) {
      try await CardImageDecoder().decode(empty, maxPixelSize: 100)
    }
  }

  // MARK: Private

  /// A real 308 × 532 card from the development pack.
  private static let card = Repository.developmentDecks.appending(path: "development/cards/major.00.heic")
}
