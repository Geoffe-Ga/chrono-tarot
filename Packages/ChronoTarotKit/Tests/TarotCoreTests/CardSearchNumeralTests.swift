import Testing
@testable import TarotCore

/// Search reads a numeral on its value, so a card is found by its number in
/// digits or as a Roman numeral, whichever form its deck prints (re: #164).
struct CardSearchNumeralTests {
  // MARK: Internal

  /// A Tarot de Marseille prints the additive IIII, VIIII and XVIIII where
  /// other decks print IV, IX and XIX. Either deck's card is found by its
  /// number, by its standard numeral or by its additive one.
  @Test(arguments: [
    ("4", "major.04"), ("IV", "major.04"), ("IIII", "major.04"), ("iiii", "major.04"),
    ("9", "major.09"), ("IX", "major.09"), ("VIIII", "major.09"),
    ("14", "major.14"), ("XIV", "major.14"), ("XIIII", "major.14"),
    ("19", "major.19"), ("XIX", "major.19"), ("XVIIII", "major.19"),
  ])
  func `a number or numeral finds the card of that value in whichever form the deck prints it`(
    query: String,
    raw: String,
  ) throws {
    for numerals in [Self.additive, Self.standard] {
      let search = try CardSearch(cards: Self.majors(numerals))
      #expect(search.results(for: query).map(\.position.rawValue) == [raw])
    }
  }

  @Test(arguments: ["IIIII", "VIIIII", "IIX", "VV", "XL", "XXXX", "40"])
  func `a malformed numeral or one above 39 finds no card`(query: String) throws {
    for numerals in [Self.additive, Self.standard] {
      let search = try CardSearch(cards: Self.majors(numerals))
      #expect(search.results(for: query).isEmpty)
    }
  }

  @Test
  func `a numeral finds no minor card, though digits do`() throws {
    let search = try CardSearch(deck: Fixture.deck("fixture-deck"))
    #expect(search.results(for: "IIII").map(\.position.rawValue) == ["major.04"])
    #expect(search.results(for: "4").map(\.position.rawValue) == [
      "major.04", "wands.04", "cups.04", "swords.04", "pentacles.04",
    ])
  }

  @Test
  func `a minor a deck numbers is found by its numeral as written, never by value`() throws {
    let search = try CardSearch(cards: [CardSearchTests.card("wands.04", title: "Quatre", numeral: "IIII")])
    #expect(search.results(for: "IIII").map(\.position.rawValue) == ["wands.04"])
    #expect(search.results(for: "IV").isEmpty)
    #expect(search.results(for: "4").map(\.position.rawValue) == ["wands.04"])
  }

  // MARK: Private

  /// The numerals of majors 4, 9, 14 and 19 as a Tarot de Marseille prints them.
  private static let additive = ["IIII", "VIIII", "XIIII", "XVIIII"]

  /// The same numerals in the standard form.
  private static let standard = ["IV", "IX", "XIV", "XIX"]

  /// Majors 4, 9, 14 and 19, carrying `numerals` in that order.
  private static func majors(_ numerals: [String]) throws -> [ResolvedCard] {
    try zip(["major.04", "major.09", "major.14", "major.19"], numerals).map { raw, numeral in
      try CardSearchTests.card(raw, title: "Arcane \(raw)", numeral: numeral)
    }
  }
}
