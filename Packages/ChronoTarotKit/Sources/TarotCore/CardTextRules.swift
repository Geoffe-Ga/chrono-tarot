// MARK: - CardTextRules

/// The rules of docs/SPEC.md 8.5 about a resolved card's text: non-empty
/// title, meanings and keywords; three to six keywords per orientation
/// (docs/SPEC.md 8.2); each keyword one to three words, and unique within the
/// card.
enum CardTextRules {
  // MARK: Internal

  static let keywordsPerOrientation = 3 ... 6
  static let wordsPerKeyword = 1 ... 3

  static func violations(of card: ResolvedCard) -> [DeckViolation] {
    var found: [DeckViolation] = []
    if case let .titled(title) = card.title, title.isBlank {
      found.append(.blankTitle(card.position))
    }
    for orientation in Orientation.allCases {
      found += violations(of: card.meaning(orientation), on: card.position, orientation)
    }
    return found + duplicates(on: card)
  }

  // MARK: Private

  private static func violations(
    of meaning: CardMeaning,
    on position: CardPosition,
    _ orientation: Orientation,
  ) -> [DeckViolation] {
    var found: [DeckViolation] = []
    if meaning.text.isBlank {
      found.append(.blankMeaning(position, orientation))
    }
    if !keywordsPerOrientation.contains(meaning.keywords.count) {
      found.append(.keywordCount(position, orientation))
    }
    found += meaning.keywords
      .filter { !wordsPerKeyword.contains(words(of: $0).count) }
      .map { .keywordLength(position, $0) }
    return found
  }

  /// Every keyword of the card, upright then reversed, that repeats an earlier one.
  private static func duplicates(on card: ResolvedCard) -> [DeckViolation] {
    var seen: Set<String> = []
    return (card.upright.keywords + card.reversed.keywords).compactMap { keyword in
      seen.insert(words(of: keyword).joined(separator: " ").lowercased()).inserted
        ? nil
        : .duplicateKeyword(card.position, keyword)
    }
  }

  private static func words(of keyword: String) -> [Substring] {
    keyword.split(whereSeparator: \.isWhitespace)
  }
}

extension String {
  /// Whether the text is empty or only white space.
  var isBlank: Bool {
    allSatisfy(\.isWhitespace)
  }
}
