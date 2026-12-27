import Testing
@testable import TarotCore

struct MatchRankTests {
  /// Sorting needs a strict order: nothing comes before itself.
  @Test
  func `an exact match comes before a title, a title before a keyword, and none before itself`() {
    let ranks = [MatchRank.exact, .titlePrefix, .keyword]
    for (first, earlier) in ranks.enumerated() {
      for (second, later) in ranks.enumerated() {
        #expect((earlier < later) == (first < second))
      }
    }
  }
}
