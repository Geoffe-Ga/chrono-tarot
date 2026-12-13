import Foundation
import Testing
import TestSupport
@testable import DesignSystem

/// A card's art asks its loader to decode only when it is the view that
/// decodes and there is a file to decode. The guard runs in the view's
/// `.task`, which a rendered view does not fire, so these tests drive the
/// step the task takes, and pin that the task takes it.
@MainActor
struct CardArtTests {
  // MARK: Internal

  @Test
  func `the view that decodes asks its loader to decode the art`() async {
    let decoder = CountingCardDecoder()
    let loader = Self.loader(decoder)
    await CardArt.load(Self.card, into: loader, decodes: true, maxPixelSize: 200)
    #expect(await decoder.decodes == 1)
    #expect(loader.isDecoded)
  }

  @Test
  func `a view that only shows the art never asks its loader to decode`() async {
    let decoder = CountingCardDecoder()
    let loader = Self.loader(decoder)
    await CardArt.load(Self.card, into: loader, decodes: false, maxPixelSize: 200)
    #expect(await decoder.decodes == 0, "the reversed layer of a flip must not decode the art a second time")
    #expect(loader.art == .loading)
  }

  @Test
  func `with no file there is nothing to decode`() async {
    let decoder = CountingCardDecoder()
    let loader = Self.loader(decoder)
    await CardArt.load(nil, into: loader, decodes: true, maxPixelSize: 200)
    #expect(await decoder.decodes == 0)
    #expect(loader.art == .loading)
  }

  @Test
  func `art that cannot be decoded reads as unavailable`() async {
    let loader = CardArtLoader()
    await CardArt.load(Self.empty, into: loader, decodes: true, maxPixelSize: 200)
    #expect(loader.art == .failed(.undecodable(Self.empty)))
  }

  @Test
  func `art whose file is missing reads as unavailable`() async {
    let loader = CardArtLoader()
    await CardArt.load(Self.missing, into: loader, decodes: true, maxPixelSize: 200)
    #expect(loader.art == .failed(.unreadable(Self.missing)))
  }

  @Test
  func `the view's task takes the step these tests drive`() throws {
    let source = try String(contentsOf: Self.sources.appending(path: "CardArt.swift"), encoding: .utf8)
    let lines = source.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
    let step = "await Self.load(imageURL, into: loader, decodes: decodes, maxPixelSize: size)"
    #expect(lines.contains(step), "CardArt's task must run \(step), as a line of its own")
    #expect(
      lines.contains(".task(id: Request(url: imageURL, maxPixelSize: size)) {"),
      "the step must run in a task keyed on the file and the size",
    )
  }

  // MARK: Private

  /// A real 308 × 532 card from the development pack.
  private static let card = Repository.developmentDecks.appending(path: "development/cards/major.00.heic")

  /// A card file that holds no image.
  private static let empty = Repository.fixtures.appending(path: "decks/fixture-deck/cards/major.00.heic")

  /// A card file that is not there.
  private static let missing = Repository.developmentDecks.appending(path: "development/cards/missing.heic")

  /// DesignSystem's sources, as written in the repository.
  private static let sources = Repository.root.appending(path: "Packages/ChronoTarotKit/Sources/DesignSystem")

  private static func loader(_ decoder: CountingCardDecoder) -> CardArtLoader {
    CardArtLoader { url, size throws(CardImageError) in
      try await decoder.decode(url, maxPixelSize: size)
    }
  }
}
