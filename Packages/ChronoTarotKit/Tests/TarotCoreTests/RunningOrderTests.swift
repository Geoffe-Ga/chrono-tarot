import Foundation
import Testing
@testable import TarotCore

/// One running order for a group's cards, which Reference lists and search
/// breaks its ties by (re: #164).
struct RunningOrderTests {
  // MARK: Internal

  @Test
  func `a group's cards come in running order, and cards that share an order keep position order`() throws {
    let cards = try [
      Self.card("major.04", order: 1),
      Self.card("wands.01", order: 0),
      Self.card("major.03", order: 1),
      Self.card("major.02", order: 0),
      Self.card("major.01", order: 7),
    ]
    #expect(RunningOrder.cards(of: .major, in: cards).map(\.position.rawValue) == [
      "major.02",
      "major.03",
      "major.04",
      "major.01",
    ])
    #expect(RunningOrder.cards(of: .wands, in: cards).map(\.position.rawValue) == ["wands.01"])
    #expect(RunningOrder.cards(of: .cups, in: cards).isEmpty)
  }

  /// Search keeps every card a query matches alike in the order Reference
  /// lists them, even when it is handed the cards backwards and the deck
  /// gives two cards one place.
  @Test
  func `search and Reference agree on the running order`() throws {
    let text = try #require(String(bytes: Fixture.data("decks/fixture-deck/deck.json"), encoding: .utf8))
    let shared = text.replacing(
      #""major.13": { "title": null },"#,
      with: #""major.13": { "title": null, "order": 12 }, "major.02": { "order": 3 }, "cups.05": { "order": 9 },"#,
    )
    let deck = try ResolvedDeck(
      manifest: DeckManifest.decode(from: Data(shared.utf8)),
      base: BaseText.decode(from: Fixture.data("base-text/base-text.json")),
      files: Fixture.files(in: "decks/fixture-deck"),
    )
    let listed = CardGroup.allCases.flatMap { deck.cards(in: $0) }
    let found = CardSearch(cards: deck.cards.reversed()).results(for: "dusk")
    #expect(found == listed.filter { $0.position.rawValue != "cups.02" })
    // The rewrite took: each pair shares one place, so ties are exercised.
    let orders = try ["major.02", "major.03", "major.12", "major.13", "cups.05", "cups.09"].map { raw in
      try deck.card(#require(CardPosition(rawValue: raw))).order
    }
    #expect(orders == [3, 3, 12, 12, 9, 9])
  }

  // MARK: Private

  private static func card(_ raw: String, order: Int) throws -> ResolvedCard {
    try ResolvedCard(
      position: #require(CardPosition(rawValue: raw)),
      title: .titled(raw),
      positionName: raw,
      numeral: nil,
      order: order,
      upright: CardMeaning(text: "Upright.", keywords: []),
      reversed: CardMeaning(text: "Reversed.", keywords: []),
      summary: "Summary.",
    )
  }
}
