// MARK: - CardTextRules

/// The rules of docs/SPEC.md 8.5 about a resolved card's text: non-empty
/// title, meanings and keywords; three to six keywords per orientation
/// (docs/SPEC.md 8.2); each keyword one to three words, and unique within the
/// card.
///
/// Text is judged scalar by scalar, so the deck tool can apply the same rules
/// exactly: white space is Unicode's White_Space property, a word is a run of
/// other scalars, and keywords repeat when their ``identity(of:)`` matches.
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
      seen.insert(identity(of: keyword)).inserted ? nil : .duplicateKeyword(card.position, keyword)
    }
  }

  /// A keyword's words, split on runs of white-space scalars.
  private static func words(of keyword: String) -> [String] {
    keyword.unicodeScalars
      .split(whereSeparator: \.properties.isWhitespace)
      .map { String(String.UnicodeScalarView($0)) }
  }

  /// What two keywords share when one repeats the other: the words joined by
  /// one space, each scalar lowercased by its full Unicode mapping with no
  /// context (so a final capital sigma becomes σ), compared in NFC. Swift
  /// compares strings by canonical equivalence, which is comparing their NFC
  /// forms, so the set of identities needs no explicit normalization.
  private static func identity(of keyword: String) -> String {
    words(of: keyword).joined(separator: " ").unicodeScalars.map(\.properties.lowercaseMapping).joined()
  }
}

extension String {
  /// Whether every Unicode scalar of the text has the White_Space property,
  /// which is true of empty text. A combining mark or a control character
  /// such as U+001F is not white space, so text holding one is not blank.
  ///
  /// The deck tool uses the same definition (`scripts/deck_tool/text.py`),
  /// and both are tested against the list in `Fixtures/expectations.json`.
  var isBlank: Bool {
    unicodeScalars.allSatisfy(\.properties.isWhitespace)
  }
}
