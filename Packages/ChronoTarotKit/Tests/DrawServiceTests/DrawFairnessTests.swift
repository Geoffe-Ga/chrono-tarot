import TarotCore
import Testing
import TestSupport

/// The fairness test of docs/SPEC.md 11: a chi-square test of seeded draws.
///
/// The seed and the number of draws are fixed, so the statistic is one fixed
/// number and the test cannot fail by chance. It checks the engine spreads
/// draws evenly over the 78 positions. It cannot detect the modulo bias RNG-2
/// forbids: with a 64-bit generator, `next() % 78` favours some positions by
/// about 78 in 2^64, far below anything a sample can show. Review and the
/// `no_insecure_random` lint enforce RNG-2; the lint does not see `%`, so
/// review is what catches modulo arithmetic.
///
/// It lives here rather than beside the engine in TarotCoreTests because the
/// seeded generator is in TestSupport, which TarotCoreTests cannot link
/// (TarotCore's tests also run on Linux, where TestSupport is not built), and
/// docs/adr/0012 rejects copying the generator into a second target.
struct DrawFairnessTests {
  // MARK: Internal

  @Test
  func `seeded draws spread evenly over the 78 positions, by a chi-square test`() {
    var generator = SeededGenerator(seed: 26)
    var counts: [CardPosition: Int] = [:]
    for _ in 0 ..< Self.draws {
      counts[DrawEngine.choose(using: &generator), default: 0] += 1
    }
    let expected = Double(Self.draws) / Double(CardPosition.allCases.count)
    let statistic = CardPosition.allCases.reduce(0.0) { sum, position in
      let difference = Double(counts[position, default: 0]) - expected
      return sum + difference * difference / expected
    }
    #expect(statistic < Self.criticalValue, "chi-square statistic \(statistic)")
  }

  // MARK: Private

  /// 1,000 expected draws of each position: far more than the chi-square
  /// approximation needs, and enough that one position drawn a third too
  /// often or too rarely adds about 110 to the statistic, which a fair
  /// engine's statistic (about 77) does not survive.
  private static let draws = 78000

  /// The 99.9th percentile of the chi-square distribution with 77 degrees of
  /// freedom (78 positions less one). A fair engine passes for all but 1 seed
  /// in 1,000, so a change to the standard library's sequence is very
  /// unlikely to fail this test spuriously; a biased engine fails it far
  /// above this value.
  private static let criticalValue = 121.1
}
