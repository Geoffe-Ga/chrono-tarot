/// How well a card matches a query, best first.
enum MatchRank: Int, Comparable {
  /// The whole title, the numeral, or the number.
  case exact

  /// The start of the title, or of any later word in it.
  case titlePrefix

  /// A keyword, or the start of any of its words.
  case keyword

  // MARK: Internal

  static func < (lhs: Self, rhs: Self) -> Bool {
    lhs.rawValue < rhs.rawValue
  }
}
