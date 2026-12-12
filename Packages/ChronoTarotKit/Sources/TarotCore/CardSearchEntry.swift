/// A card with the keys ``CardSearch`` compares, folded.
struct CardSearchEntry: Hashable {
  // MARK: Lifecycle

  init(card: ResolvedCard) {
    self.card = card
    switch card.title {
    case let .titled(title): self.title = CardSearch.fold(title)
    case .untitled: self.title = nil
    }
    self.numeral = card.numeral.map(CardSearch.fold)
    self.keywords = (card.upright.keywords + card.reversed.keywords).map(CardSearch.fold)
  }

  // MARK: Internal

  let card: ResolvedCard

  /// The folded title; `nil` for a card the deck prints untitled.
  let title: String?

  /// The folded numeral; `nil` for a card that prints none.
  let numeral: String?

  /// The folded keywords, upright then reversed.
  let keywords: [String]

  /// How well the card matches `query`, a folded query that writes `number`
  /// in digits, if it does; or `nil` if it does not match.
  func rank(for query: String, number: Int?) -> MatchRank? {
    if query == title || query == numeral || number.map(hasNumber) == true {
      return .exact
    }
    if let title, Self.word(in: title, startsWith: query) {
      return .titlePrefix
    }
    if keywords.contains(where: { Self.word(in: $0, startsWith: query) }) {
      return .keyword
    }
    return nil
  }

  // MARK: Private

  /// What a word starts after, in folded text. Folding has already made
  /// every apostrophe, hyphen and en dash one of these.
  private static let wordSeparators: Set<Character> = [" ", "-", "'"]

  /// Whether `text` starts with `query` at its first word or any later one.
  private static func word(in text: String, startsWith query: String) -> Bool {
    text.indices.contains { index in
      (index == text.startIndex || wordSeparators.contains(text[text.index(before: index)]))
        && text[index...].hasPrefix(query)
    }
  }

  /// Whether the card carries `number`: a major whose numeral has that
  /// value, or a minor card of that rank.
  private func hasNumber(_ number: Int) -> Bool {
    guard card.position.group == .major else {
      return card.position.number == number
    }
    guard number <= CardSearch.highestNumeral else {
      return false
    }

    return numeral == CardSearch.fold(StandardOrder.roman(number))
  }
}
