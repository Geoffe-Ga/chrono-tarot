import SwiftUI
import Testing
import TestSupport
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

  /// What the orb draws, not only the point size it asks for: the sparkle's
  /// drawn bounds fit well inside the circle at every orb size, and at the
  /// largest text size are the same as at the default, so Dynamic Type never
  /// grows it (re: #133, #152). The AX5 comparison is real only on the
  /// watch simulator legs: on the Mac host `ImageRenderer` draws text at the
  /// default size whatever the Dynamic Type size, so there it cannot fail.
  @MainActor
  @Test(arguments: [OrbMetrics.minimumDiameter, 70, 180])
  func `the glyph's drawn bounds fit inside the orb, at every text size`(diameter: Double) throws {
    let glyph = DrawOrb.glyph(diameter: diameter)
    let drawn = try #require(Rendered.size(of: glyph))
    let largest = try #require(Rendered.size(of: glyph.dynamicTypeSize(.accessibility5)))
    #expect(drawn == largest, "Dynamic Type must not resize the sparkle")
    // The inscribed square of the circle: a glyph inside it never crosses
    // the orb's edge.
    let inscribed = diameter / 2.squareRoot()
    #expect(drawn.width < inscribed && drawn.height < inscribed, "\(drawn) on an orb \(diameter) across")
    #expect(drawn.height > OrbMetrics.glyphSize(diameter: diameter) / 2, "the sparkle is drawn at the orb's scale")
  }

  @Test
  func `the glyph's share of the orb is the assumed 40 percent`() {
    #expect(OrbMetrics.glyphShare == 0.4)
  }
}
