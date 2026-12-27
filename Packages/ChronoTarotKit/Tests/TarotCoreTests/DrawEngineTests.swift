import Testing
@testable import TarotCore

/// The draw engine's choice (docs/SPEC.md 11). Its fairness over many seeded
/// draws is checked in DrawServiceTests, the nearest test target that can
/// reach the shared seeded generator (docs/adr/0012).
struct DrawEngineTests {
  @Test
  func `the engine splits the generator's range into 78 equal slices, one per position, in order`() {
    let count = UInt64(CardPosition.allCases.count)
    var generator = MidpointGenerator(slices: count)
    let drawn = CardPosition.allCases.map { _ in DrawEngine.choose(using: &generator) }
    #expect(drawn == CardPosition.allCases)
    #expect(generator.calls == count, "the engine should take one value per draw and reject none")
  }

  @Test
  func `a draw depends on the generator alone, so the same state gives the same card`() {
    var generator = MidpointGenerator(slices: UInt64(CardPosition.allCases.count))
    _ = DrawEngine.choose(using: &generator)
    var copy = generator
    #expect(DrawEngine.choose(using: &generator) == DrawEngine.choose(using: &copy))
  }
}
