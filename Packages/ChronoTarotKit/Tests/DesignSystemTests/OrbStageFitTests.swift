import Testing
@testable import DesignSystem

/// How the draw stage lays out the words and the orb under them, from the
/// height it measures (docs/SPEC.md 6.3 and 15, re: #134, #175).
struct OrbStageFitTests {
  /// The stage tries its layouts in this order and takes the first that
  /// fits: the orb under the words, then closer to them, then under the
  /// deck's name alone, and only then, where even that leaves too little
  /// room at large Dynamic Type, the words and the smallest orb in a scroll
  /// view, so the orb never lies over the words (re: #134, #175).
  @Test
  func `the stage fits the orb under the words first, and scrolls only when they leave too little room`() {
    #expect(OrbStageFit.allCases == [.fitted, .tight, .compact, .scrolling])
    #expect(OrbStageFit.allCases.filter(\.scrolls) == [.scrolling])
    #expect(OrbStageFit.allCases.filter { !$0.showsPrompt } == [.compact])
  }

  /// The words sit a medium gap apart where the page has room, and a small
  /// one where it is short; a scrolling stage has room to spare.
  @Test
  func `the gaps narrow on a shorter page`() {
    #expect(OrbStageFit.fitted.spacing == Spacing.medium)
    #expect(OrbStageFit.tight.spacing == Spacing.small)
    #expect(OrbStageFit.compact.spacing == Spacing.small)
    #expect(OrbStageFit.scrolling.spacing == Spacing.medium)
  }

  @Test(arguments: OrbStageFit.allCases)
  func `the orb's area never asks for less than a tap target, in any layout`(fit: OrbStageFit) {
    #expect(fit.minimumOrbHeight == OrbMetrics.minimumDiameter)
    #expect(fit.minimumOrbHeight == Spacing.tapTarget)
  }

  @Test
  func `a fitted orb takes its share of the area, and a scrolling one is the smallest orb`() {
    #expect(OrbStageFit.fitted.orbDiameter(width: 200, height: 150) == OrbMetrics.diameter(width: 200, height: 150))
    #expect(OrbStageFit.fitted.orbDiameter(width: 200, height: 150) == 90)
    #expect(OrbStageFit.tight.orbDiameter(width: 200, height: 60) == 60)
    #expect(OrbStageFit.compact.orbDiameter(width: 200, height: 30) == OrbMetrics.minimumDiameter)
    #expect(OrbStageFit.scrolling.orbDiameter(width: 200, height: 150) == OrbMetrics.minimumDiameter)
  }

  /// A layout asks for its words, its gap and the smallest orb: 30 + 8 + 44
  /// fitted, 30 + 4 + 44 tight or compact. Scrolling fits any height.
  @Test
  func `each layout asks for its words, its gap and a tap target`() {
    #expect(OrbStageFit.fitted.requiredHeight(words: 30) == 82)
    #expect(OrbStageFit.tight.requiredHeight(words: 30) == 78)
    #expect(OrbStageFit.compact.requiredHeight(words: 30) == 78)
    #expect(OrbStageFit.scrolling.requiredHeight(words: 30) == 0)
  }

  /// Words 60 high with the prompt at medium gaps, 52 at small ones, and 20
  /// without it: a stage 112 high fits them all (60 + 8 + 44), 100 high
  /// needs the small gaps (52 + 4 + 44), 68 high the deck's name alone
  /// (20 + 4 + 44), and 67 high scrolls.
  @Test(arguments: [
    (112.0, OrbStageFit.fitted),
    (111.0, .tight),
    (100.0, .tight),
    (99.0, .compact),
    (68.0, .compact),
    (67.0, .scrolling),
  ])
  func `the stage takes the first layout that fits its height`(height: Double, expected: OrbStageFit) {
    let words: (OrbStageFit) -> Double = { fit in
      switch fit {
      case .fitted: 60
      case .tight: 52
      case .compact: 20
      case .scrolling: 60
      }
    }
    #expect(OrbStageFit.first(fitting: height, words: words) == expected)
  }

  /// In a stage 200 wide and 150 high, under words 40 high: fitted, the
  /// area left is 150 - 40 - 8 = 102 high, the orb 90 across (0.45 of 200),
  /// centred, so its top is 40 + 8 + 6 = 54. Compact, the area is 106 and
  /// the orb's top 40 + 4 + 8 = 52. Scrolling, the smallest orb is at the
  /// top, so the page opens on it, whole, with the words' beginning under it
  /// rather than their end above it (re: #58).
  @Test
  func `the orb is centred in the height the words leave`() {
    let fitted = OrbStageFit.fitted.orb(width: 200, height: 150, words: 40)
    #expect(fitted.top == 54 && fitted.diameter == 90)
    let compact = OrbStageFit.compact.orb(width: 200, height: 150, words: 40)
    #expect(compact.top == 52 && compact.diameter == 90)
    let short = OrbStageFit.tight.orb(width: 200, height: 100, words: 40)
    #expect(short.top == 44 && short.diameter == 56)
    let scrolling = OrbStageFit.scrolling.orb(width: 200, height: 150, words: 40)
    #expect(scrolling.top == 0 && scrolling.diameter == OrbMetrics.minimumDiameter)
  }
}
