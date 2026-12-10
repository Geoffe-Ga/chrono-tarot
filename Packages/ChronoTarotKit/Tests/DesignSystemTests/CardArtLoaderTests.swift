import Foundation
import Testing
import TestSupport
@testable import DesignSystem

/// The art a card shows is decoded once and kept: when the reveal settles and
/// the turn starts again face up, the art does not blank or decode again.
@MainActor
struct CardArtLoaderTests {
  // MARK: Internal

  @Test
  func `art asked for again at the same size is not decoded again and never blanks`() async {
    let decoder = CountingCardDecoder()
    let loader = Self.loader(decoder)
    await loader.load(Self.card, maxPixelSize: 200)
    #expect(loader.isDecoded)
    // As the turn's art asks again when the reveal settles.
    await loader.load(Self.card, maxPixelSize: 200)
    #expect(loader.isDecoded, "the art must not go back to its placeholder")
    #expect(await decoder.decodes == 1, "settling the reveal must not decode the art again")
  }

  @Test
  func `art asked for at a new size is decoded again`() async {
    let decoder = CountingCardDecoder()
    let loader = Self.loader(decoder)
    await loader.load(Self.card, maxPixelSize: 100)
    await loader.load(Self.card, maxPixelSize: 200)
    #expect(await decoder.decodes == 2)
    #expect(loader.isDecoded)
  }

  @Test
  func `while art decodes at a new size the old art stays on show`() async {
    let watcher = ArtWatcher()
    let loader = CardArtLoader { url, size throws(CardImageError) in
      await watcher.noteArtOnShow()
      return try await CardImageDecoder().decode(url, maxPixelSize: size)
    }
    watcher.loader = loader
    await loader.load(Self.card, maxPixelSize: 100)
    await loader.load(Self.card, maxPixelSize: 200)
    #expect(watcher.shownDuringDecodes == [false, true], "the second decode must not blank the first art")
  }

  @Test
  func `a frame too small to show art decodes nothing yet`() async {
    let decoder = CountingCardDecoder()
    let loader = Self.loader(decoder)
    await loader.load(Self.card, maxPixelSize: 0)
    await loader.load(Self.card, maxPixelSize: CardImageDecoder.minimumPixelSize - 1)
    #expect(loader.art == .loading)
    #expect(await decoder.decodes == 0)
  }

  @Test
  func `art that cannot be decoded is a failed state, kept until asked for again`() async {
    let failure = CardImageError.undecodable(Self.card)
    let decoder = CountingCardDecoder(failing: failure)
    let loader = Self.loader(decoder)
    await loader.load(Self.card, maxPixelSize: 200)
    #expect(loader.art == .failed(failure))
    await loader.load(Self.card, maxPixelSize: 200)
    #expect(await decoder.decodes == 2, "a failed decode is tried again")
  }

  // MARK: Private

  /// A real 308 × 532 card from the development pack.
  private static let card = Repository.developmentDecks.appending(path: "development/cards/major.00.heic")

  private static func loader(_ decoder: CountingCardDecoder) -> CardArtLoader {
    CardArtLoader { url, size throws(CardImageError) in
      try await decoder.decode(url, maxPixelSize: size)
    }
  }
}
