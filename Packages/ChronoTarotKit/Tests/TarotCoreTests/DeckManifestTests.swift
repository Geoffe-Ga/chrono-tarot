import Foundation
import Testing
@testable import TarotCore

struct DeckManifestTests {
  // MARK: Internal

  @Test
  func `the fixture deck decodes with every field it declares`() throws {
    let manifest = try DeckManifest.decode(from: Fixture.data("decks/fixture-deck/deck.json"))
    #expect(manifest.id == "fixture-deck")
    #expect(manifest.name == "Fixture Deck")
    #expect(manifest.access == .free)
    #expect(manifest.aspectRatio == AspectRatio(width: 11, height: 19))
    #expect(manifest.theme.accent == ThemeColor(red: 0xC9, green: 0xA2, blue: 0x27))
    #expect(manifest.theme.gradient == [
      ThemeColor(red: 0x1B, green: 0x10, blue: 0x30),
      ThemeColor(red: 0x2A, green: 0x1B, blue: 0x5E),
      ThemeColor(red: 0x3B, green: 0x2A, blue: 0x7A),
    ])
    #expect(CardGroup.allCases.map { manifest.groups[$0] } == [
      "Arcanes majeurs", "Bâtons", "Coupes", "Épées", "Deniers",
    ])
    #expect(manifest.previewCards.map(\.rawValue) == ["major.00", "major.01", "major.17", "cups.01"])
    #expect(manifest.provenance.work.hasPrefix("A test fixture for the ChronoTarot deck decoder"))
    #expect(manifest.provenance.source.hasPrefix("Written by hand for the test suite"))
    #expect(manifest.provenance.rights == "Original to this repository, which holds every right to it.")
    #expect(manifest.cards.keys.map(\.rawValue).sorted() == ["cups.02", "major.00", "major.08", "major.11", "major.13"])
  }

  @Test
  func `an override replaces Strength's title, numeral and order without moving its position`() throws {
    let manifest = try DeckManifest.decode(from: Fixture.data("decks/fixture-deck/deck.json"))
    let strength = try #require(CardPosition(rawValue: "major.08"))
    let override = try #require(manifest.cards[strength])
    #expect(override.title == .replace("La Force"))
    #expect(override.numeral == .replace("XI"))
    #expect(override.order == .replace(11))
    #expect(strength.rawValue == "major.08")
  }

  @Test
  func `a null numeral removes it, and an absent one is inherited`() throws {
    let manifest = try DeckManifest.decode(from: Fixture.data("decks/fixture-deck/deck.json"))
    let fool = try #require(manifest.cards[position("major.00")])
    #expect(fool.title == .replace("Le Mat"))
    #expect(fool.numeral == .remove)
    #expect(fool.order == .inherit)
    let death = try #require(manifest.cards[position("major.13")])
    #expect(death.title == .remove)
    #expect(death.numeral == .inherit)
  }

  @Test
  func `an override may replace every text field`() throws {
    let manifest = try DeckManifest.decode(from: Fixture.data("decks/fixture-deck/deck.json"))
    let twoOfCups = try #require(manifest.cards[position("cups.02")])
    #expect(twoOfCups.title == .inherit)
    #expect(twoOfCups.upright == .replace("Fixture upright meaning for cups.02."))
    #expect(twoOfCups.reversed == .replace("Fixture reversed meaning for cups.02."))
    #expect(twoOfCups.uprightKeywords == .replace(["union", "mutual regard", "a fair exchange"]))
    #expect(twoOfCups.reversedKeywords == .replace(["imbalance", "a broken promise", "distance"]))
    #expect(twoOfCups.summary == .replace("Fixture summary for cups.02."))
    let fool = try #require(manifest.cards[position("major.00")])
    #expect(fool.upright == .inherit)
    #expect(fool.uprightKeywords == .inherit)
  }

  @Test
  func `a premium deck carries its product identifier`() throws {
    let text = try #require(String(bytes: Fixture.data("decks/fixture-deck/deck.json"), encoding: .utf8))
    let premium = text.replacing(
      #""access": { "kind": "free" }"#,
      with: #""access": { "kind": "premium", "productID": "com.example.deck" }"#,
    )
    let manifest = try DeckManifest.decode(from: Data(premium.utf8))
    #expect(manifest.access == .premium(productID: "com.example.deck"))
  }

  @Test
  func `a deck with no cards key has no overrides`() throws {
    let manifest = try DeckManifest.decode(from: Fixture.data("decks/plain-deck/deck.json"))
    #expect(manifest.cards.isEmpty)
  }

  @Test
  func `text that is not JSON is malformed, not a raw decoding error`() {
    #expect(throws: DeckDecodingError.malformed) {
      try DeckManifest.decode(from: Data(#"{ "schemaVersion": 1, "#.utf8))
    }
  }

  @Test(arguments: [
    ("missing-field", DeckDecodingError.missingField("name")),
    ("missing-provenance", .missingField("provenance")),
    ("unknown-key", .unknownKey("colour")),
    ("unknown-override-key", .unknownKey("tilte")),
    ("unknown-theme-key", .unknownKey("highlight")),
    ("unknown-access-key", .unknownKey("extra")),
    ("unknown-provenance-key", .unknownKey("extra")),
    ("unsupported-schema-version", .unsupportedSchemaVersion(2)),
    ("unknown-structure", .unknownStructure("lenormand36")),
    ("unknown-access-kind", .unknownAccessKind("subscription")),
    ("premium-without-product-id", .premiumWithoutProductID),
    ("free-with-product-id", .freeWithProductID),
    ("unknown-position", .unknownPosition("major.22")),
    ("unknown-preview-card", .unknownPosition("cups.15")),
    ("duplicate-preview-card", .duplicatePreviewCard("major.00")),
    ("unknown-group", .unknownGroup("coins")),
    ("missing-group", .missingGroup(.pentacles)),
    ("color", .invalidColor("#C9A22")),
    ("empty-gradient", .emptyGradient),
    ("aspect-ratio", .invalidAspectRatio),
    ("aspect-ratio-length", .invalidAspectRatio),
    ("negative-order", .negativeOrder("major.08")),
    ("null-text", .malformed),
    ("wrong-type", .malformed),
  ])
  func `each invalid fixture is rejected with its typed error`(fixture: String, expected: DeckDecodingError) throws {
    let data = try Fixture.data("decks/invalid-\(fixture)/deck.json")
    #expect(throws: expected) {
      try DeckManifest.decode(from: data)
    }
  }

  /// The least the schema allows for each: a card may come first of all, and
  /// a side may be one unit long.
  @Test
  func `an order of 0 and a side of 1 are allowed`() throws {
    let text = try #require(String(bytes: Fixture.data("decks/fixture-deck/deck.json"), encoding: .utf8))
    let first = text.replacing(#""order": 11"#, with: #""order": 0"#)
    let manifest = try DeckManifest.decode(from: Data(first.utf8))
    #expect(try manifest.cards[position("major.08")]?.order == .replace(0))
    #expect(try AspectRatio([1, 2]) == AspectRatio(width: 1, height: 2))
    #expect(try AspectRatio([2, 1]) == AspectRatio(width: 2, height: 1))
  }

  @Test(arguments: ["#C9A227", "#c9a227"])
  func `a colour is a hash and six hex digits, in either case`(hex: String) throws {
    #expect(try ThemeColor(hex: hex) == ThemeColor(red: 0xC9, green: 0xA2, blue: 0x27))
  }

  @Test(arguments: ["#C9A22", "C9A227", "#GGGGGG", "#C9A2277", "", "#C9A2２7", "#C9 A27"])
  func `anything else is not a colour`(hex: String) {
    #expect(throws: DeckDecodingError.invalidColor(hex)) {
      try ThemeColor(hex: hex)
    }
  }

  @Test
  func `a JSON key has no integer form`() {
    #expect(JSONKey(intValue: 0) == nil)
    #expect(JSONKey(stringValue: "id")?.intValue == nil)
  }

  // MARK: Private

  private func position(_ identifier: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: identifier))
  }
}
