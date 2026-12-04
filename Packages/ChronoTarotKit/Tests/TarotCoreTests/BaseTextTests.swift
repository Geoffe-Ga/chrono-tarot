import Testing
@testable import TarotCore

struct BaseTextTests {
  @Test
  func `the base text fixture holds an entry for each of the 78 positions`() throws {
    let base = try BaseText.decode(from: Fixture.data("base-text/base-text.json"))
    #expect(CardPosition.allCases.allSatisfy { base.entry(for: $0) != nil })
    let fool = try #require(base.entry(for: CardPosition.allCases[0]))
    #expect(fool == BaseEntry(
      title: "Title major.00",
      upright: "Upright meaning for major.00.",
      reversed: "Reversed meaning for major.00.",
      uprightKeywords: ["dawn", "a spark", "the open road"],
      reversedKeywords: ["dusk", "embers", "a detour"],
      summary: "Summary for major.00.",
    ))
  }

  @Test
  func `a base text may leave positions out, for validation to report`() throws {
    let base = try BaseText.decode(from: Fixture.data("base-text/invalid-missing-entry/base-text.json"))
    #expect(CardPosition.allCases.filter { base.entry(for: $0) == nil }.map(\.rawValue) == ["major.05"])
  }

  @Test(arguments: [
    ("unsupported-schema-version", DeckDecodingError.unsupportedSchemaVersion(2)),
    ("unknown-position", .unknownPosition("cups.15")),
    ("unknown-key", .unknownKey("tilte")),
    ("unknown-top-level-key", .unknownKey("comment")),
  ])
  func `an invalid base text is rejected with its typed error`(fixture: String, expected: DeckDecodingError) throws {
    let data = try Fixture.data("base-text/invalid-\(fixture)/base-text.json")
    #expect(throws: expected) {
      try BaseText.decode(from: data)
    }
  }
}
