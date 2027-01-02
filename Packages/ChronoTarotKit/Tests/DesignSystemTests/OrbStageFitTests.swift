import Testing
@testable import DesignSystem

/// How the draw stage lays out the words and the orb under them, from the
/// height it measures (docs/SPEC.md 6.3 and 15, re: #134, #175).
struct OrbStageFitTests {
  /// The stage tries its layouts in this order and takes the first that
  /// fits: the orb under the words, and only where that leaves too little
  /// room, at large Dynamic Type, the words and the smallest orb in a scroll
  /// view, so the orb never lies over the words (re: #134, #175).
  @Test
  func `the stage fits the orb under the words first, and scrolls only when they leave too little room`() {
    #expect(OrbStageFit.allCases == [.fitted, .scrolling])
    #expect(OrbStageFit.allCases.filter(\.scrolls) == [.scrolling])
  }

  @Test
  func `a fitted orb takes its share of the area, and a scrolling one is the smallest orb`() {
    #expect(OrbStageFit.fitted.orbDiameter(width: 200, height: 150) == OrbMetrics.diameter(width: 200, height: 150))
    #expect(OrbStageFit.fitted.orbDiameter(width: 200, height: 150) == 120)
    #expect(OrbStageFit.fitted.orbDiameter(width: 200, height: 60) == 60)
    #expect(OrbStageFit.fitted.orbDiameter(width: 200, height: 30) == OrbMetrics.minimumDiameter)
    #expect(OrbStageFit.scrolling.orbDiameter(width: 200, height: 150) == OrbMetrics.minimumDiameter)
  }

  /// A fitted stage asks for its words, its gap and the smallest orb:
  /// 30 + 8 + 44. Scrolling fits any height.
  @Test
  func `a fitted stage asks for its words, its gap and a tap target`() {
    #expect(OrbStageFit.fitted.requiredHeight(words: 30) == 82)
    #expect(OrbStageFit.scrolling.requiredHeight(words: 30) == 0)
  }

  @Test(arguments: [(82.0, OrbStageFit.fitted), (81.0, .scrolling)])
  func `the stage takes the first layout that fits its height`(height: Double, expected: OrbStageFit) {
    #expect(OrbStageFit.first(fitting: height) { _ in 30 } == expected)
  }

  /// In a stage 200 wide, under words 40 high: 180 high, the area left is
  /// 180 - 40 - 8 = 132 high and the orb 120 across (0.6 of 200), centred, so
  /// its top is 40 + 8 + 6 = 54. 100 high, the area and the orb are 52.
  /// Scrolling, the smallest orb is at the top, so the page opens on it,
  /// whole, with the words' beginning under it (re: #58).
  @Test
  func `the orb is centred in the height the words leave`() {
    let fitted = OrbStageFit.fitted.orb(width: 200, height: 180, words: 40)
    #expect(fitted.top == 54 && fitted.diameter == 120)
    let short = OrbStageFit.fitted.orb(width: 200, height: 100, words: 40)
    #expect(short.top == 48 && short.diameter == 52)
    let scrolling = OrbStageFit.scrolling.orb(width: 200, height: 150, words: 40)
    #expect(scrolling.top == 0 && scrolling.diameter == OrbMetrics.minimumDiameter)
  }
}
