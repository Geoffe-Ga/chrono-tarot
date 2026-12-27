import Testing
@testable import TarotCore

/// Reference's search (FR-REF-5): a card is found by its name, its number,
/// or a keyword, ranked exact first, then a title that starts with the query,
/// then a keyword, with ties in group order and then the deck's running order.
struct CardSearchTests {
  // MARK: Internal

  /// A card built for a test: only the fields search reads carry meaning.
  static func card(
    _ raw: String,
    title: String?,
    numeral: String? = nil,
    order: Int? = nil,
    upright: [String] = [],
    reversed: [String] = [],
  ) throws -> ResolvedCard {
    let position = try position(raw)
    return ResolvedCard(
      position: position,
      title: title.map(CardTitle.titled) ?? .untitled,
      positionName: "Position \(raw)",
      numeral: numeral,
      order: order ?? position.number,
      upright: CardMeaning(text: "Upright.", keywords: upright),
      reversed: CardMeaning(text: "Reversed.", keywords: reversed),
      summary: "Summary.",
    )
  }

  @Test(arguments: [
    ("La Force", "major.08"),
    ("la force", "major.08"),
    ("LA FORCE", "major.08"),
    ("XI", "major.08"),
    ("VIII", "major.11"),
    ("XVI", "major.16"),
    ("le mat", "major.00"),
    ("LE MAT", "major.00"),
    ("XIII", "major.13"),
  ])
  func `the deck's own titles and numerals find their positions`(query: String, raw: String) throws {
    let search = try CardSearch(deck: Fixture.deck("fixture-deck"))
    #expect(search.results(for: query).first?.position.rawValue == raw)
  }

  @Test
  func `a numeral the deck moved finds only the card that now carries it`() throws {
    let search = try CardSearch(deck: Fixture.deck("fixture-deck"))
    #expect(search.results(for: "XI").map(\.position.rawValue) == ["major.08"])
    #expect(search.results(for: "VIII").map(\.position.rawValue) == ["major.11"])
  }

  @Test
  func `a numeral matches whole, never as the start of a longer one`() throws {
    let search = try CardSearch(deck: Fixture.deck("fixture-deck"))
    #expect(search.results(for: "X").map(\.position.rawValue) == ["major.10"])
  }

  @Test
  func `an untitled card is found by its numeral, never by a title it does not print`() throws {
    let deck = try Fixture.deck("fixture-deck")
    let search = CardSearch(deck: deck)
    #expect(search.results(for: "XIII").map(\.position.rawValue) == ["major.13"])
    // Its position's name is kept for VoiceOver (#153), but search does not
    // match it: whether it should is open for the owner (#34, SPEC 15).
    #expect(try deck.card(#require(CardPosition(rawValue: "major.13"))).positionName == "Title major.13")
    #expect(search.results(for: "Title major.13").isEmpty)
    #expect(search.results(for: "Title major.12").map(\.position.rawValue) == ["major.12"])
  }

  @Test(arguments: [
    ("11", ["major.08", "wands.11", "cups.11", "swords.11", "pentacles.11"]),
    ("3", ["major.03", "wands.03", "cups.03", "swords.03", "pentacles.03"]),
    ("0", []),
    ("99", []),
    ("40", []),
    ("999999999999999999", []),
    ("+3", []),
    ("99999999999999999999999", []),
    ("-3", []),
    ("\u{663}", []),
    ("\u{969}", []),
    ("\u{B3}", []),
  ])
  func `a number finds the majors whose numeral has that value, then the minors of that rank`(
    query: String,
    raws: [String],
  ) throws {
    let search = try CardSearch(deck: Fixture.deck("fixture-deck"))
    #expect(search.results(for: query).map(\.position.rawValue) == raws)
  }

  @Test
  func `cards that match alike keep group order, then the deck's running order`() throws {
    let deck = try Fixture.deck("fixture-deck")
    let running = CardGroup.allCases.flatMap { deck.cards(in: $0) }.map(\.position)
    let found = CardSearch(deck: deck).results(for: "dawn").map(\.position)
    // The fixture runs La Justice (major.11) before La Force (major.08), and
    // its cups.02 alone has keywords of its own.
    #expect(found == running.filter { $0.rawValue != "cups.02" })
    #expect(found.prefix(10).map(\.rawValue).suffix(3) == ["major.07", "major.11", "major.09"])
  }

  @Test(arguments: [
    ("tower", "major.16"),
    ("the to", "major.16"),
    ("THE TOWER", "major.16"),
    ("upheaval", "major.16"),
    ("change", "major.16"),
    ("averted", "major.16"),
    ("of cups", "cups.03"),
    ("three", "cups.03"),
    ("indulgence", "cups.03"),
    ("amoureux", "major.06"),
    ("six d'epees", "swords.06"),
    ("epees", "swords.06"),
    ("batons", "wands.07"),
    ("sept-batons", "wands.07"),
    ("satisfaction", "cups.09"),
    ("self-satisfaction", "cups.09"),
    ("imperatrice", "major.03"),
    ("l'imperatrice", "major.03"),
    ("d\u{2019}epees", "swords.06"),
    ("detachment", "swords.08"),
  ])
  func `titles match from any word's start, and keywords match in either orientation`(
    query: String,
    raw: String,
  ) throws {
    let search = try CardSearch(cards: Self.handBuilt())
    #expect(search.results(for: query).map(\.position.rawValue) == [raw])
  }

  @Test(arguments: ["owe", "ssage", "ups", "eaval", "hange", "XV", "towers"])
  func `a query inside a word finds nothing`(query: String) throws {
    let search = try CardSearch(cards: Self.handBuilt())
    #expect(search.results(for: query).isEmpty)
  }

  @Test
  func `an exact title outranks a title's start, which outranks a keyword, whatever the deck's order`() throws {
    let search = try CardSearch(cards: [
      Self.card("major.01", title: "Morning Star Rising", upright: ["calm"]),
      Self.card("major.02", title: "Starlight", upright: ["calm"]),
      Self.card("major.03", title: "Hermit", upright: ["star"]),
      Self.card("major.04", title: "Star", upright: ["calm"]),
    ])
    #expect(search.results(for: "star").map(\.position.rawValue) == ["major.04", "major.01", "major.02", "major.03"])
  }

  @Test
  func `a card matched several ways appears once, at its best rank`() throws {
    let search = try CardSearch(cards: [
      Self.card("major.01", title: "Magician", upright: ["hopeful"]),
      Self.card("major.02", title: "Hope", upright: ["hope", "hope again"], reversed: ["hopeless"]),
    ])
    #expect(search.results(for: "hope").map(\.position.rawValue) == ["major.02", "major.01"])
  }

  @Test
  func `minor cards sort by group before running order`() throws {
    let search = try CardSearch(cards: [
      Self.card("pentacles.01", title: "Ace of Coins", upright: ["seed"]),
      Self.card("major.05", title: "Hierophant", order: 9, upright: ["seed"]),
      Self.card("major.07", title: "Chariot", order: 2, upright: ["seed"]),
      Self.card("wands.02", title: "Two of Wands", upright: ["seed"]),
    ])
    #expect(search.results(for: "seed").map(\.position.rawValue) == [
      "major.07",
      "major.05",
      "wands.02",
      "pentacles.01",
    ])
  }

  @Test(arguments: [
    ("Épées", "epees"),
    ("E\u{301}pe\u{301}es", "epees"),
    ("\u{C9}p\u{E9}es", "epees"),
    ("ＸＩ", "xi"),
    ("L’Amoureux", "l'amoureux"),
    ("l‘amoureux", "l'amoureux"),
    ("  la \t  force \n", "la force"),
    ("BÂTONS", "batons"),
    ("L\u{2BC}Amoureux", "l'amoureux"),
    ("Over\u{2011}Indulgence", "over-indulgence"),
    ("Over\u{2010}Indulgence", "over-indulgence"),
    ("Sept\u{2013}B\u{E2}tons", "sept-batons"),
  ])
  func `folding ignores case, accents, width, apostrophe and hyphen style and spacing`(text: String, folded: String) {
    #expect(CardSearch.fold(text) == folded)
  }

  @Test(arguments: ["", "   ", "\n", "\t \n"])
  func `a blank query finds nothing`(query: String) throws {
    let search = try CardSearch(deck: Fixture.deck("fixture-deck"))
    #expect(search.results(for: query).isEmpty)
  }

  @Test
  func `a query nothing matches finds nothing`() throws {
    let search = try CardSearch(deck: Fixture.deck("fixture-deck"))
    #expect(search.results(for: "zzzz").isEmpty)
  }

  // MARK: Private

  private static func position(_ raw: String) throws -> CardPosition {
    try #require(CardPosition(rawValue: raw))
  }

  /// Cards with real-looking titles and keywords, which the fixture text
  /// does not have.
  private static func handBuilt() throws -> [ResolvedCard] {
    try [
      card("major.06", title: "L’Amoureux", numeral: "VI", upright: ["choice"]),
      card(
        "major.16",
        title: "The Tower",
        numeral: "XVI",
        upright: ["upheaval", "sudden change"],
        reversed: ["averted disaster"],
      ),
      card("cups.03", title: "Three of Cups", upright: ["celebration"], reversed: ["over-indulgence"]),
      card("swords.06", title: "Six d’Épées", upright: ["passage"]),
      card("wands.07", title: "Sept\u{2013}Bâtons", upright: ["defence"]),
      card("cups.09", title: "Neuf de Coupes", upright: ["self\u{2011}satisfaction"]),
      card("major.03", title: "L\u{2BC}Impératrice", numeral: "III", upright: ["abundance"]),
      card("swords.08", title: "Eight of Swords", reversed: ["self\u{2010}detachment"]),
    ]
  }
}
