import Foundation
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
      files: packFiles(deck),
    )
  }

  /// The files of a pack. A fixture that breaks a rule other than the image
  /// rule holds only its `deck.json`, so it borrows the valid pack's images.
  private func packFiles(_ deck: String) throws -> Set<String> {
    let own = try Fixture.files(in: "decks/\(deck)")
    return own == ["deck.json"] ? try Fixture.files(in: "decks/fixture-deck") : own
  }

  private func expect(
    deck: String,
    toBreak violations: [DeckViolation],
    base: String = "base-text/base-text.json",
  ) throws {
    let manifest = try DeckManifest.decode(from: Fixture.data("decks/\(deck)/deck.json"))
    let baseText = try BaseText.decode(from: Fixture.data(base))
    let files = try packFiles(deck)
    #expect(throws: DeckValidationError(violations: violations)) {
      try ResolvedDeck(manifest: manifest, base: baseText, files: files)
    }
  }

  private func position(_ identifier: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: identifier))
  }
}
