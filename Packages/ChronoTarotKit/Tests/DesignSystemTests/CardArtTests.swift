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
  func `art that cannot be decoded reads as unavailable`() async throws {
    let garbage = try Self.temporaryFile(named: "CardArtTests-garbage.heic", holding: Data("not an image".utf8))
    let loader = CardArtLoader()
    await CardArt.load(garbage, into: loader, decodes: true, maxPixelSize: 200)
    #expect(loader.art == .failed(.undecodable(garbage)))
    try FileManager.default.removeItem(at: garbage)
  }

  /// ImageIO opens an empty file on watchOS 26 and fails to decode it, but
  /// on watchOS 27 will not open it at all, so the error names it
  /// undecodable on one and unreadable on the other. Either way the card
  /// shows the emblem of art that cannot be shown and VoiceOver reads its
  /// label, which is what this pins.
  @Test
  func `an empty art file reads as unavailable`() async throws {
    let empty = try Self.temporaryFile(named: "CardArtTests-empty.heic", holding: Data())
    let loader = CardArtLoader()
    await CardArt.load(empty, into: loader, decodes: true, maxPixelSize: 200)
    #expect(FlippableCardFace.spokenLabel("gone", imageURL: empty, art: loader.art) == "gone")
    try FileManager.default.removeItem(at: empty)
  }

  @Test
  func `art whose file is missing reads as unavailable`() async {
    let loader = CardArtLoader()
    await CardArt.load(Self.missing, into: loader, decodes: true, maxPixelSize: 200)
    #expect(loader.art == .failed(.unreadable(Self.missing)))
  }

  @Test
  func `the view's task takes the step these tests drive`() throws {
    let lines = try Repository.sourceLines("Packages/ChronoTarotKit/Sources/DesignSystem/CardArt.swift")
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

  /// A card file that is not there: no test writes this name.
  private static let missing = FileManager.default.temporaryDirectory.appending(path: "CardArtTests-missing.heic")

  /// Writes `contents` to a file of its own in the test process's temporary
  /// directory, which the process can always read on every platform.
  private static func temporaryFile(named name: String, holding contents: Data) throws -> URL {
    let url = FileManager.default.temporaryDirectory.appending(path: name)
    try contents.write(to: url)
    return url
  }

  private static func loader(_ decoder: CountingCardDecoder) -> CardArtLoader {
    CardArtLoader { url, size throws(CardImageError) in
      try await decoder.decode(url, maxPixelSize: size)
    }
  }
}
