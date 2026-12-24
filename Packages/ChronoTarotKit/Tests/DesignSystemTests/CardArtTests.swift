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
    try await Self.withTemporaryFile(named: "garbage.heic", holding: Data("not an image".utf8)) { garbage in
      let loader = CardArtLoader()
      await CardArt.load(garbage, into: loader, decodes: true, maxPixelSize: 200)
      #expect(loader.art == .failed(.undecodable(garbage)))
    }
  }

  /// An empty file can be read but holds no image, so it is undecodable on
  /// every OS, however ImageIO treats it (#203). The card shows the emblem
  /// of art that cannot be shown and VoiceOver reads its label.
  @Test
  func `an empty art file reads as unavailable`() async throws {
    try await Self.withTemporaryFile(named: "empty.heic", holding: Data()) { empty in
      let loader = CardArtLoader()
      await CardArt.load(empty, into: loader, decodes: true, maxPixelSize: 200)
      #expect(loader.art == .failed(.undecodable(empty)))
      #expect(FlippableCardFace.spokenLabel("gone", imageURL: empty, art: loader.art) == "gone")
    }
  }

  @Test
  func `art whose file is missing reads as unavailable`() async {
    let missing = Self.temporaryURL(named: "missing.heic")
    let loader = CardArtLoader()
    await CardArt.load(missing, into: loader, decodes: true, maxPixelSize: 200)
    #expect(loader.art == .failed(.unreadable(missing)))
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

  /// A URL in the temporary directory that no other test names, nor another
  /// run of this one: every checkout on a Mac shares that directory (#234).
  private static func temporaryURL(named name: String) -> URL {
    FileManager.default.temporaryDirectory.appending(path: "CardArtTests-\(UUID().uuidString)-\(name)")
  }

  /// Hands `body` a file of its own holding `contents`, in the test
  /// process's temporary directory, which the process can always read on
  /// every platform, and removes it afterwards, even if `body` fails.
  private static func withTemporaryFile(
    named name: String,
    holding contents: Data,
    _ body: (URL) async throws -> Void,
  ) async throws {
    let url = temporaryURL(named: name)
    try contents.write(to: url)
    defer {
      #expect(throws: Never.self, "the test's file should be removed") {
        try FileManager.default.removeItem(at: url)
      }
    }
    try await body(url)
  }

  private static func loader(_ decoder: CountingCardDecoder) -> CardArtLoader {
    CardArtLoader { url, size throws(CardImageError) in
      try await decoder.decode(url, maxPixelSize: size)
    }
  }
}
