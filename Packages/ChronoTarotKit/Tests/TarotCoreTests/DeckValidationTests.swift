import Testing
@testable import TarotCore

/// One test per rule of docs/SPEC.md 8.5, each over its own invalid fixture.
///
/// Each fixture is the valid fixture pack with one defect, and each test
/// asserts the exact list of violations, so a fixture cannot fail for a
/// reason other than its rule.
struct DeckValidationTests {
  // MARK: Internal

  @Test
  func `the valid fixture pack breaks no rule`() throws {
    let deck = try resolve(deck: "fixture-deck")
    #expect(deck.cards.count == 78)
  }

  @Test
  func `rule 1, 78 cards: a base text missing a position is reported by position`() throws {
    try expect(
      deck: "fixture-deck",
      toBreak: [.missingBaseText(position("major.05"))],
      base: "base-text/invalid-missing-entry/base-text.json",
    )
  }

  @Test
  func `rule 2, images: a missing card image or thumbnail is reported by path`() throws {
    try expect(deck: "invalid-missing-image", toBreak: [
      .missingFile("cards/major.05.heic"),
      .missingFile("thumbs/cups.03.heic"),
    ])
  }

  @Test
  func `rule 2, images: a file no position names is an orphan`() throws {
    try expect(deck: "invalid-orphan-file", toBreak: [.orphanFile("cards/major.22.heic")])
  }

  @Test
  func `rule 3, non-empty text: a blank title is reported`() throws {
    try expect(deck: "invalid-blank-title", toBreak: [.blankTitle(position("major.01"))])
  }

  @Test
  func `rule 3, non-empty text: a blank meaning is reported with its orientation`() throws {
    try expect(deck: "invalid-blank-meaning", toBreak: [.blankMeaning(position("cups.03"), .reversed)])
  }

  @Test
  func `rule 3, non-empty text: each orientation needs three to six keywords`() throws {
    let fourOfSwords = try position("swords.04")
    try expect(deck: "invalid-keyword-count", toBreak: [
      .keywordCount(fourOfSwords, .upright),
      .keywordCount(fourOfSwords, .reversed),
    ])
  }

  @Test(arguments: 0 ... 8)
  func `rule 3, non-empty text: three, four, five or six keywords are enough, and no other number is`(
    count: Int,
  ) throws {
    let card = try CardSearchTests.card(
      "swords.04",
      title: "Four of Swords",
      upright: (0 ..< count).map { "upright \($0)" },
      reversed: (0 ..< count).map { "reversed \($0)" },
    )
    let expected: [DeckViolation] = [3, 4, 5, 6].contains(count)
      ? []
      : [
        .keywordCount(card.position, .upright),
        .keywordCount(card.position, .reversed),
      ]
    #expect(CardTextRules.violations(of: card) == expected)
  }

  @Test
  func `rule 4, short keywords: a keyword of no words or more than three is reported`() throws {
    let sixOfWands = try position("wands.06")
    try expect(deck: "invalid-keyword-length", toBreak: [
      .keywordLength(sixOfWands, "the long dark night"),
      .keywordLength(sixOfWands, " "),
    ])
  }

  @Test
  func `rule 4, unique keywords: a keyword repeated anywhere on a card, in any case, is reported`() throws {
    try expect(deck: "invalid-duplicate-keyword", toBreak: [.duplicateKeyword(position("pentacles.10"), "legacy ")])
  }

  @Test
  func `rule 5, preview cards: a deck must preview at least one card`() throws {
    try expect(deck: "invalid-no-preview-cards", toBreak: [.noPreviewCards])
  }

  @Test
  func `rule 5, product identifier: a premium deck's identifier must not be blank`() throws {
    try expect(deck: "invalid-blank-product-id", toBreak: [.blankProductID])
  }

  @Test
  func `rule 6, provenance: every blank field is reported`() throws {
    try expect(deck: "invalid-blank-provenance", toBreak: [.blankProvenance(.source), .blankProvenance(.rights)])
  }

  @Test
  func `rule 7, contrast: each gradient stop the accent falls below 3 to 1 against is reported`() throws {
    try expect(deck: "invalid-low-contrast", toBreak: [
      .lowAccentContrast(gradientStop: 1),
      .lowAccentContrast(gradientStop: 2),
    ])
  }

  /// No 8-bit accent and stop reach exactly 3:1 in `Double`, so the boundary
  /// itself is tested in `ContrastTests`; these are the nearest pairs on black.
  @Test
  func `rule 7, contrast: the accents nearest 3 to 1 on black pass above it and fail below it`() throws {
    let black = ThemeColor(red: 0, green: 0, blue: 0)
    let justAbove = ThemeColor(red: 0x96, green: 0x0F, blue: 0xB1)
    let justBelow = ThemeColor(red: 0x33, green: 0x64, blue: 0x2C)
    #expect(Contrast.ratio(justAbove, black) - 3 < 1e-6)
    #expect(3 - Contrast.ratio(justBelow, black) < 1e-6)
    #expect(try ManifestRules.violations(of: plainDeck(accent: justAbove, gradient: [black])).isEmpty)
    #expect(try ManifestRules.violations(of: plainDeck(accent: justBelow, gradient: [black])) == [
      .lowAccentContrast(gradientStop: 0),
    ])
  }

  @Test
  func `validation reports every violation of a pack, not only the first`() throws {
    try expect(
      deck: "invalid-blank-provenance",
      toBreak: [.missingBaseText(position("major.05")), .blankProvenance(.source), .blankProvenance(.rights)],
      base: "base-text/invalid-missing-entry/base-text.json",
    )
  }

  // MARK: Private

  private func resolve(
    deck: String,
    base: String = "base-text/base-text.json",
  ) throws -> ResolvedDeck {
    try ResolvedDeck(
      manifest: DeckManifest.decode(from: Fixture.data("decks/\(deck)/deck.json")),
      base: BaseText.decode(from: Fixture.data(base)),
      files: Fixture.packFiles(deck),
    )
  }

  private func expect(
    deck: String,
    toBreak violations: [DeckViolation],
    base: String = "base-text/base-text.json",
  ) throws {
    let manifest = try DeckManifest.decode(from: Fixture.data("decks/\(deck)/deck.json"))
    let baseText = try BaseText.decode(from: Fixture.data(base))
    let files = try Fixture.packFiles(deck)
    #expect(throws: DeckValidationError(violations: violations)) {
      try ResolvedDeck(manifest: manifest, base: baseText, files: files)
    }
  }

  /// The plain fixture deck with another theme.
  private func plainDeck(accent: ThemeColor, gradient: [ThemeColor]) throws -> DeckManifest {
    let plain = try DeckManifest.decode(from: Fixture.data("decks/plain-deck/deck.json"))
    return DeckManifest(
      id: plain.id,
      name: plain.name,
      access: plain.access,
      aspectRatio: plain.aspectRatio,
      theme: DeckTheme(accent: accent, gradient: gradient),
      groups: plain.groups,
      previewCards: plain.previewCards,
      provenance: plain.provenance,
      cards: plain.cards,
    )
  }

  private func position(_ identifier: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: identifier))
  }
}
