import Foundation

/// Finds a deck's cards by name, number, or keyword as the wearer types
/// (FR-REF-5).
///
/// It reads the deck's own words, so "La Force" and "XI" find `major.08` in
/// a deck that titles and numbers Strength that way (docs/SPEC.md 8.1). A
/// query and every key are folded alike: case, accents, character width,
/// apostrophe and hyphen style, and runs of spaces make no difference.
/// Results come best first:
///
/// 1. an exact match: the whole title, the printed numeral, or a number
///    written in digits, which finds the majors whose numeral has that value
///    and then the minor cards of that rank;
/// 2. a title that starts with the query, at its first word or any later one;
/// 3. a keyword, upright or reversed, that is the query or starts with it,
///    at any of its words.
///
/// A card appears once, at its best rank. Cards that rank alike keep group
/// order and then the deck's running order, as Reference lists them
/// (``RunningOrder``). A numeral matches only whole, and a card the deck
/// prints untitled has no title to match.
public struct CardSearch: Hashable, Sendable {
  // MARK: Lifecycle

  /// A search over every card of `deck`, folded once, here.
  public init(deck: ResolvedDeck) {
    self.init(cards: deck.cards)
  }

  /// A search over `cards`, in any order.
  init(cards: [ResolvedCard]) {
    self.entries = CardGroup.allCases
      .flatMap { RunningOrder.cards(of: $0, in: cards) }
      .map(CardSearchEntry.init)
  }

  // MARK: Public

  /// The cards `query` finds, best first. A blank query finds nothing.
  public func results(for query: String) -> [ResolvedCard] {
    let folded = Self.fold(query)
    guard !folded.isEmpty else {
      return []
    }

    let number = Self.number(in: folded)
    return entries.indices
      .compactMap { index in entries[index].rank(for: folded, number: number).map { (rank: $0, index: index) } }
      .sorted { ($0.rank, $0.index) < ($1.rank, $1.index) }
      .map { entries[$0.index].card }
  }

  // MARK: Internal

  /// The highest number a numeral is matched against: Roman numerals are
  /// written in their standard form up to 39.
  static let highestNumeral = 39

  /// `text` as search compares it: without case, accents or width; with
  /// every apostrophe straight, the modifier letter U+02BC included; with
  /// the hyphen, the non-breaking hyphen and the en dash all a plain
  /// hyphen; and with runs of white space made one space and trimmed from
  /// the ends. The locale is fixed, so the answer never depends on the
  /// device.
  static func fold(_ text: String) -> String {
    text
      .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
      .replacing(/[\u{2018}\u{2019}\u{02BC}]/, with: "'")
      .replacing(/[\u{2010}\u{2011}\u{2013}]/, with: "-")
      .split(whereSeparator: \.isWhitespace)
      .joined(separator: " ")
  }

  // MARK: Private

  /// The cards in group order and then the deck's running order, each with
  /// its keys folded.
  private let entries: [CardSearchEntry]

  /// The number a folded query writes in ASCII digits, or `nil` if it writes
  /// anything else.
  private static func number(in folded: String) -> Int? {
    guard folded.allSatisfy({ $0.isASCII && $0.isNumber }) else {
      return nil
    }

    return Int(folded)
  }
}
