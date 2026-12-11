import Testing
@testable import TarotCore

// MARK: - DrawEngineOrientationTests

/// Which way up a draw lies (FR-DRAW-3, RNG-3): upright unless reversals are
/// on, and then upright or reversed with equal chance, from one value of the
/// generator taken after the card is chosen.
struct DrawEngineOrientationTests {
  // MARK: Internal

  @Test
  func `with reversals off every draw is upright and orientation takes no randomness`() {
    var choosing = ScriptedGenerator(Self.spread)
    var drawing = ScriptedGenerator(Self.spread)
    for _ in 0 ..< Self.spread.count {
      let position = DrawEngine.choose(using: &choosing)
      let drawn = DrawEngine.draw(reversals: false, using: &drawing)
      #expect(drawn == DrawnCard(position: position, orientation: .upright))
    }
    #expect(drawing.calls == choosing.calls, "an upright-only draw should take no value for its orientation")
  }

  @Test
  func `with reversals on, orientation takes exactly one value after the card is chosen`() {
    var choosing = ScriptedGenerator(Self.spread)
    var drawing = ScriptedGenerator(Self.spread)
    _ = DrawEngine.choose(using: &choosing)
    _ = DrawEngine.draw(reversals: true, using: &drawing)
    #expect(drawing.calls == choosing.calls + 1)
  }

  @Test
  func `with reversals on, a bit-balanced sequence gives exactly as many reversed draws as upright`() {
    // Each value and its complement differ in every bit, so whichever bit
    // the standard library reads, exactly one of each pair says reversed.
    let pairs = Self.spread.flatMap { [$0, ~$0] }
    var generator = ScriptedGenerator(pairs)
    let orientations = pairs.map { _ in DrawEngine.orientation(reversals: true, using: &generator) }
    #expect(orientations.count(where: { $0 == .upright }) == Self.spread.count)
    #expect(orientations.count(where: { $0 == .reversed }) == Self.spread.count)
    #expect(generator.calls == pairs.count)
  }

  @Test
  func `with reversals off, orientation is upright and reads nothing`() {
    var generator = ScriptedGenerator([0])
    #expect(DrawEngine.orientation(reversals: false, using: &generator) == .upright)
    #expect(generator.calls == 0)
  }

  @Test
  func `a fixed sequence gives a known card lying a known way`() {
    // The first value is the midpoint of the fourth of 78 slices, so it
    // chooses the fourth position. The second decides the orientation: the
    // standard library's coin reads one bit of it, set in `.max` and clear
    // in 0.
    var midpoints = MidpointGenerator(slices: UInt64(CardPosition.allCases.count))
    let fourth = (0 ..< 4).map { _ in midpoints.next() }[3]
    var allSet = ScriptedGenerator([fourth, .max])
    var allClear = ScriptedGenerator([fourth, 0])
    #expect(DrawEngine.draw(reversals: true, using: &allSet) == DrawnCard(
      position: CardPosition.allCases[3],
      orientation: .reversed,
    ))
    #expect(DrawEngine.draw(reversals: true, using: &allClear) == DrawnCard(
      position: CardPosition.allCases[3],
      orientation: .upright,
    ))
  }

  // MARK: Private

  /// 156 values spread over the whole range: two for each position.
  private static let spread = (1 ... 156).map { UInt64($0) &* 0x9E37_79B9_7F4A_7C15 }
}
