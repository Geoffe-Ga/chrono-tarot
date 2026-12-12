import Testing
@testable import DesignSystem

/// The sparkle on the draw orb (docs/SPEC.md 6.3).
struct OrbGlyphTests {
  /// The sparkle is sized from the orb, not from Dynamic Type, so at large
  /// text sizes it never outgrows the circle it sits on (re: #133).
  @Test(arguments: [
    (OrbMetrics.minimumDiameter, 17.6),
    (70.0, 28.0),
    (180.0, 72.0),
  ])
  func `the orb's glyph is 40 percent of its diameter, so it always fits inside the orb`(
    diameter: Double,
    expected: Double,
  ) {
    #expect(abs(OrbMetrics.glyphSize(diameter: diameter) - expected) < 1e-9)
    #expect(OrbMetrics.glyphSize(diameter: diameter) < diameter)
  }

  @Test
  func `the glyph's share of the orb is the assumed 40 percent`() {
    #expect(OrbMetrics.glyphShare == 0.4)
  }
}
