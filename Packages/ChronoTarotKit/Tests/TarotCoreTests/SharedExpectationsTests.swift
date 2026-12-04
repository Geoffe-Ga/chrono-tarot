import Foundation
import Testing
@testable import TarotCore

/// The rule identifiers TarotCore reports for every fixture, checked against
/// `Fixtures/expectations.json`.
///
/// The deck tool's tests (`scripts/deck_tool/tests/test_fixtures.py`) check
/// `scripts/deck validate` against the same file, so the app and the tool
/// reach the same verdict on every fixture, naming each failure alike
/// (docs/SPEC.md 8.4, TOOL-3).
struct SharedExpectationsTests {
  // MARK: Internal

  @Test
  func `every deck fixture breaks exactly the rules the expectations file names, in order`() throws {
    for (deck, rules) in try expectations().decks {
      #expect(try verdict(deck: deck, base: "base-text/base-text.json") == rules, "\(deck)")
    }
  }

  @Test
  func `every base text fixture breaks exactly the rules the expectations file names, in order`() throws {
    for (base, rules) in try expectations().baseText {
      #expect(try verdict(deck: "fixture-deck", base: "base-text/\(base)") == rules, "\(base)")
    }
  }

  @Test
  func `white space is exactly the scalars with Unicode's White_Space property`() throws {
    let listed = try Set(expectations().whiteSpace)
    let scalars = (UInt32.zero ... 0x10FFFF).compactMap { Unicode.Scalar($0) }
    #expect(Set(scalars.filter(\.properties.isWhitespace).map(\.value)) == listed)
  }

  /// The deck tool's tests pin Python's `unicodedata` to `unicodeVersion`. The
  /// Swift runtime's Unicode data comes with the OS and may be newer, never
  /// older (docs/linting.md, "Deck packs").
  @Test
  func `the runtime knows at least the Unicode version the fixtures assume`() throws {
    let pinned = try expectations().unicodeVersion.split(separator: ".").map { try #require(Int($0)) }
    let ages = (UInt32.zero ... 0x10FFFF).compactMap { Unicode.Scalar($0)?.properties.age }
    let newest = try #require(ages.map { [$0.major, $0.minor] }.max { $0.lexicographicallyPrecedes($1) })
    #expect(pinned.count == 3)
    #expect(!newest.lexicographicallyPrecedes(pinned.prefix(2)), "runtime Unicode \(newest), fixtures \(pinned)")
  }

  // MARK: Private

  private struct Expectations: Decodable {
    let decks: [String: [String]]
    let baseText: [String: [String]]
    let whiteSpace: [UInt32]
    let unicodeVersion: String
  }

  private func expectations() throws -> Expectations {
    try JSONDecoder().decode(Expectations.self, from: Fixture.data("expectations.json"))
  }

  /// The rule identifiers a fixture pack breaks, layered on a base text: the
  /// decoding error, or else every violation; empty when the pack passes.
  private func verdict(deck: String, base: String) throws -> [String] {
    let manifestData = try Fixture.data("decks/\(deck)/deck.json")
    let baseData = try Fixture.data(base)
    let files = try Fixture.packFiles(deck)
    do throws(DeckDecodingError) {
      let manifest = try DeckManifest.decode(from: manifestData)
      let baseText = try BaseText.decode(from: baseData)
      do throws(DeckValidationError) {
        _ = try ResolvedDeck(manifest: manifest, base: baseText, files: files)
        return []
      } catch {
        return error.violations.map(\.rule)
      }
    } catch {
      return [error.rule]
    }
  }
}
