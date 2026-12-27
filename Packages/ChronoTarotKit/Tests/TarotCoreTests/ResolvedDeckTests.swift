import Foundation
import Testing
@testable import TarotCore

struct ResolvedDeckTests {
  // MARK: Internal

  @Test
  func `the fixture pack resolves to 78 cards in position order`() throws {
    let deck = try Self.fixtureDeck()
    #expect(deck.cards.map(\.position) == CardPosition.allCases)
    #expect(deck.manifest.id == "fixture-deck")
  }

  @Test
  func `a card with no override inherits every base field and the standard numeral and order`() throws {
    let card = try Self.fixtureDeck().card(position("major.05"))
    #expect(card.title == .titled("Title major.05"))
    #expect(card.numeral == "V")
    #expect(card.order == 5)
    #expect(card.upright == CardMeaning(
      text: "Upright meaning for major.05.",
      keywords: ["dawn", "a spark", "the open road"],
    ))
    #expect(card.reversed == CardMeaning(
      text: "Reversed meaning for major.05.",
      keywords: ["dusk", "embers", "a detour"],
    ))
    #expect(card.summary == "Summary for major.05.")
  }

  @Test
  func `a deck override wins over the base title, numeral and order, and the rest is inherited`() throws {
    let strength = try Self.fixtureDeck().card(position("major.08"))
    #expect(strength.title == .titled("La Force"))
    #expect(strength.numeral == "XI")
    #expect(strength.order == 11)
    #expect(strength.upright.text == "Upright meaning for major.08.")
    #expect(strength.summary == "Summary for major.08.")
  }

  @Test
  func `a null numeral leaves the card unnumbered`() throws {
    let fool = try Self.fixtureDeck().card(position("major.00"))
    #expect(fool.title == .titled("Le Mat"))
    #expect(fool.numeral == nil)
    #expect(fool.order == 0)
  }

  @Test
  func `a null title leaves the card untitled, not titled with an empty string`() throws {
    let death = try Self.fixtureDeck().card(position("major.13"))
    #expect(death.title == .untitled)
    #expect(death.numeral == "XIII")
  }

  @Test
  func `a card goes by its title, or by its numeral when the deck prints no title`() throws {
    let deck = try Self.fixtureDeck()
    #expect(try deck.card(position("major.08")).name == "La Force")
    #expect(try deck.card(position("major.13")).name == "XIII")
  }

  /// SPEC 8.5: the position's name is the base text's title, kept through
  /// layering whatever the deck's override says, so an untitled card can
  /// still be named to VoiceOver (#153).
  @Test
  func `every card's position name is its base title, whatever the deck overrides`() throws {
    let deck = try Self.fixtureDeck()
    for card in deck.cards {
      #expect(card.positionName == "Title \(card.position.rawValue)")
    }
    #expect(try deck.card(position("major.13")).title == .untitled)
    #expect(try deck.card(position("major.08")).title == .titled("La Force"))
  }

  @Test
  func `an untitled card is spoken by its position's name and shown by its numeral`() throws {
    let deck = try Self.fixtureDeck()
    let death = try deck.card(position("major.13"))
    #expect(death.spokenName == "Title major.13")
    #expect(death.name == "XIII")
    #expect(try deck.card(position("major.08")).spokenName == "La Force")
    #expect(try deck.card(position("major.05")).spokenName == "Title major.05")
  }

  @Test
  func `an untitled card with no numeral goes by its position`() throws {
    let death = try Self.fixtureDeck().card(position("major.13"))
    let bare = ResolvedCard(
      position: death.position,
      title: .untitled,
      positionName: death.positionName,
      numeral: nil,
      order: death.order,
      upright: death.upright,
      reversed: death.reversed,
      summary: death.summary,
    )
    #expect(bare.name == "major.13")
    #expect(bare.spokenName == "Title major.13")
  }

  @Test
  func `an override of the text replaces each text field and nothing else`() throws {
    let twoOfCups = try Self.fixtureDeck().card(position("cups.02"))
    #expect(twoOfCups.title == .titled("Title cups.02"))
    #expect(twoOfCups.upright == CardMeaning(
      text: "Fixture upright meaning for cups.02.",
      keywords: ["union", "mutual regard", "a fair exchange"],
    ))
    #expect(twoOfCups.reversed == CardMeaning(
      text: "Fixture reversed meaning for cups.02.",
      keywords: ["imbalance", "a broken promise", "distance"],
    ))
    #expect(twoOfCups.summary == "Fixture summary for cups.02.")
    #expect(twoOfCups.order == 2)
  }

  @Test
  func `the Major Arcana are numbered in Roman numerals from 0 to XXI by default`() throws {
    let deck = try ResolvedDeck(
      manifest: DeckManifest.decode(from: Fixture.data("decks/plain-deck/deck.json")),
      base: Self.baseText(),
      files: Fixture.files(in: "decks/fixture-deck"),
    )
    #expect(deck.cards(in: .major).map(\.numeral) == [
      "0", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X",
      "XI", "XII", "XIII", "XIV", "XV", "XVI", "XVII", "XVIII", "XIX", "XX", "XXI",
    ])
    #expect(deck.cards(in: .major).map(\.order) == Array(0 ... 21))
  }

  @Test
  func `minor cards have no numeral by default and follow their rank`() throws {
    let deck = try Self.fixtureDeck()
    for suit in [CardGroup.wands, .cups, .swords, .pentacles] {
      #expect(deck.cards(in: suit).allSatisfy { $0.numeral == nil })
      #expect(deck.cards(in: suit).map(\.order) == Array(1 ... 14))
    }
  }

  @Test
  func `a group lists its cards in the deck's running order`() throws {
    let majors = try Self.fixtureDeck().cards(in: .major).map(\.position.rawValue)
    #expect(majors[7 ... 11] == ["major.07", "major.11", "major.09", "major.10", "major.08"])
  }

  /// Fails if the index tie-break is reversed. Sorting by `order` alone is an
  /// equivalent mutant this test cannot catch: Swift's sort is stable and the
  /// cards arrive in position order, so the explicit tie-break only documents intent.
  /// `RunningOrderTests` catches it, handing the shared sort cards out of order.
  @Test
  func `cards that share an order keep their position order`() throws {
    let text = try #require(String(bytes: Fixture.data("decks/plain-deck/deck.json"), encoding: .utf8))
    let shared = text.replacing(
      #""provenance": {"#,
      with: #""cards": { "major.02": { "order": 3 } }, "provenance": {"#,
    )
    let deck = try ResolvedDeck(
      manifest: DeckManifest.decode(from: Data(shared.utf8)),
      base: Self.baseText(),
      files: Fixture.files(in: "decks/fixture-deck"),
    )
    let majors = deck.cards(in: .major).prefix(5)
    #expect(majors.map(\.order) == [0, 1, 3, 3, 4])
    #expect(majors.map(\.position.rawValue) == ["major.00", "major.01", "major.02", "major.03", "major.04"])
  }

  @Test
  func `the deck names each group in its own words`() throws {
    let deck = try Self.fixtureDeck()
    #expect(deck.manifest.groups[.wands] == "Bâtons")
    #expect(deck.cards(in: .wands).allSatisfy { $0.position.group == .wands })
  }

  // MARK: Private

  private static func fixtureDeck() throws -> ResolvedDeck {
    try Fixture.deck("fixture-deck")
  }

  private static func baseText() throws -> BaseText {
    try BaseText.decode(from: Fixture.data("base-text/base-text.json"))
  }

  private func position(_ identifier: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: identifier))
  }
}
