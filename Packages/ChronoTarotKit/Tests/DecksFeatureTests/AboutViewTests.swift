import DeckLibrary
import Foundation
import SwiftUI
import TarotCore
import Testing
import TestSupport
@testable import DecksFeature

/// About lays out in every state (QE-9), and its words wrap within the
/// narrowest watch and are never cut off (A11Y-2).
@MainActor
struct AboutViewTests {
  // MARK: Internal

  @Test
  func `it lays out loading, read and failed, and says more once read`() async throws {
    let library = ScriptedDeckCrediting(failing: true)
    let model = AboutModel(version: "1.0", library: library)
    _ = AboutView(model: model).body
    let loading = try #require(Self.size(model))
    await model.load()
    _ = try #require(Self.size(model))
    await library.setFailing(false)
    await model.load()
    let read = try #require(Self.size(model))
    #expect(read.height > loading.height)
    #expect(read.width <= Self.narrowest)
    let squeezed = try #require(Self.size(model, height: 10))
    #expect(squeezed.height == read.height, "nothing is cut off")
  }

  @Test
  func `a version that is not known leaves its line out`() throws {
    let library = ScriptedDeckCrediting()
    let known = try #require(Self.size(AboutModel(version: "1.0", library: library)))
    let unknown = try #require(Self.size(AboutModel(version: nil, library: library)))
    #expect(unknown.height < known.height)
  }

  /// A scan's source is often one long web address, with nowhere to break.
  @Test
  func `a web address longer than the screen is wide wraps, whole`() throws {
    let address = "https://example.org/"
    let short = try Self.size(ofSource: address)
    let long = try Self.size(ofSource: address + String(repeating: "scan-0123_", count: 12))
    #expect(long.width <= Self.narrowest)
    #expect(long.height > short.height * 1.5, "\(long.height), \(short.height)")
  }

  // MARK: Private

  /// The width a 40 mm watch leaves a page's content, rounded down.
  private static let narrowest = 140.0

  private static func size(_ model: AboutModel, height: Double? = nil) -> CGSize? {
    Rendered.size(of: VStack { AboutView(model: model).content }, width: narrowest, height: height)
  }

  /// The size of a deck's credits whose scans came from `source`.
  private static func size(ofSource source: String) throws -> CGSize {
    let pack = try FixtureDeckSource.pack("fixture-deck")
    let written = try #require(String(bytes: pack.manifest, encoding: .utf8))
    let own = "Written by hand for the test suite; its images are empty placeholder files."
    try #require(written.contains(own))
    let manifest = try DeckManifest.decode(from: Data(written.replacing(own, with: source).utf8))
    let credits = VStack { DeckCreditsView(deck: DeckAttribution(manifest)) }
    return try #require(Rendered.size(of: credits, width: narrowest))
  }
}
