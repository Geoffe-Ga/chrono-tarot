/// A card with the keys ``CardSearch`` compares, folded.
struct CardSearchEntry: Hashable {
  // MARK: Lifecycle

  init(card: ResolvedCard) {
    self.card = card
    switch card.title {
    case let .titled(title): self.title = CardSearch.fold(title)
    case .untitled: self.title = nil
    }
    let folded = card.numeral.map(CardSearch.fold)
    self.numeral = folded
    self.numeralValue = folded.flatMap(SearchNumber.init)?.value
    self.keywords = (card.upright.keywords + card.reversed.keywords).map(CardSearch.fold)
  }

  // MARK: Internal

  let card: ResolvedCard

  /// The folded title; `nil` for a card the deck prints untitled.
  let title: String?

  /// The folded numeral; `nil` for a card that prints none.
  let numeral: String?

  /// The value of the numeral, in whichever form the deck prints it; `nil`
  /// for a card that prints none, or prints one that writes no number.
  let numeralValue: Int?

  /// The folded keywords, upright then reversed.
  let keywords: [String]

  /// How well the card matches `query`, a folded query that writes
  /// `number`, if it does; or `nil` if it does not match.
  func rank(for query: String, number: SearchNumber?) -> MatchRank? {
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
  /// value, or, for a number written in digits, a minor card of that rank.
  private func hasNumber(_ number: SearchNumber) -> Bool {
    guard card.position.group == .major else {
      return number.isDigits && card.position.number == number.value
    }

    return numeralValue == number.value
  }
}
