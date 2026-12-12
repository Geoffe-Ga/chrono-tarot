import SwiftUI
import Testing
@testable import DesignSystem

/// The glass orb's decisions (docs/SPEC.md 6.3, UX-2): when custom glass
/// turns opaque, when the morph becomes a cross-fade, which animation runs
/// into each stage, how a deck's colour becomes a colour to draw with, and
/// how large the orb is.
struct GlassTests {
  // MARK: Internal

  @Test(arguments: [
    (false, ColorSchemeContrast.standard, GlassAppearance.glass),
    (true, ColorSchemeContrast.standard, GlassAppearance.opaque),
    (false, ColorSchemeContrast.increased, GlassAppearance.opaque),
    (true, ColorSchemeContrast.increased, GlassAppearance.opaque),
  ])
  func `custom glass turns opaque under Reduce Transparency or Increase Contrast`(
    reduceTransparency: Bool,
    contrast: ColorSchemeContrast,
    expected: GlassAppearance,
  ) {
    #expect(GlassAppearance(reduceTransparency: reduceTransparency, contrast: contrast) == expected)
  }

  @Test
  func `with Reduce Motion on, the orb cross-fades into the card instead of morphing`() {
    #expect(MorphStyle(reduceMotion: true) == .crossFade)
    #expect(MorphStyle(reduceMotion: false) == .morph)
  }

  @Test
  func `only the move into the outline is animated, in each style`() throws {
    for style in [MorphStyle.morph, .crossFade] {
      #expect(Motion.animation(into: .orb, style: style) == nil, "back to the orb is at once")
      #expect(Motion.animation(into: .card, style: style) == nil, "the card takes over from the outline at once")
      #expect(Motion.animation(into: .outline, style: style) != nil)
    }
    let morph = try #require(Motion.animation(into: .outline, style: .morph))
    let fade = try #require(Motion.animation(into: .outline, style: .crossFade))
    #expect(morph != fade)
    #expect(morph == .spring(duration: 0.35, bounce: 0.15))
    #expect(fade == .easeInOut(duration: 0.35))
  }

  @Test
  func `the morph is the assumed 0.35 seconds, before the reveal's own 1.2 second budget`() {
    #expect(Motion.morph == .milliseconds(350))
    #expect(Motion.seconds(Motion.morph) == 0.35)
    #expect(Motion.morphBounce == 0.15)
  }

  @Test(arguments: [
    (DeckTint(red: 0xC9, green: 0xA2, blue: 0x27), 0xC9, 0xA2, 0x27),
    (DeckTint(red: 0, green: 0, blue: 0), 0, 0, 0),
    (DeckTint(red: 255, green: 255, blue: 255), 255, 255, 255),
    (DeckTint(red: 0x1B, green: 0x10, blue: 0x30), 0x1B, 0x10, 0x30),
  ])
  func `a deck tint draws as its own sRGB colour`(tint: DeckTint, red: Int, green: Int, blue: Int) {
    let resolved = tint.color.resolve(in: EnvironmentValues())
    #expect(abs(Double(resolved.red) * 255 - Double(red)) < 0.01)
    #expect(abs(Double(resolved.green) * 255 - Double(green)) < 0.01)
    #expect(abs(Double(resolved.blue) * 255 - Double(blue)) < 0.01)
    #expect(resolved.opacity == 1)
  }

  @Test
  func `the orb's glyph is white or black`() {
    #expect(Self.channels(OrbForeground.light.color) == [1, 1, 1])
    #expect(Self.channels(OrbForeground.dark.color) == [0, 0, 0])
  }

  /// While the deck loads the orb wears the card back's neutral colour, and
  /// its glyph is light (resolved default 6): that must still read at 4.5:1.
  @Test
  func `a light glyph reads at 4.5 to 1 on the neutral orb`() {
    let ratio = Self.ratio(Palette.neutralOrb, OrbForeground.light.color)
    #expect(ratio >= 4.5, "the neutral orb reaches only \(ratio)")
    #expect(Palette.neutralOrb == Palette.cardBack)
  }

  @Test(arguments: [
    // A 46mm watch's area below the gear: 45% of the width fits.
    (CGSize(width: 200, height: 150), 90.0),
    // A 40mm watch: the height left under the prompt is the limit.
    (CGSize(width: 154, height: 60), 60.0),
    // Never smaller than the minimum hit target.
    (CGSize(width: 60, height: 20), 44.0),
    // A wide, tall area: the width's share.
    (CGSize(width: 400, height: 400), 180.0),
  ])
  func `the orb takes 45 percent of the width, within the height left, never below a tap target`(
    size: CGSize,
    expected: Double,
  ) {
    #expect(abs(OrbMetrics.diameter(fitting: size) - expected) < 1e-9)
  }

  @Test
  func `the orb's share of the screen is the assumed 45 percent`() {
    #expect(OrbMetrics.screenShare == 0.45)
  }

  // MARK: Private

  /// The colour's sRGB channels, rounded to whole steps of 1/255 and back.
  private static func channels(_ color: Color) -> [Double] {
    let resolved = color.resolve(in: EnvironmentValues())
    return [resolved.red, resolved.green, resolved.blue].map { (Double($0) * 255).rounded() / 255 }
  }

  /// The WCAG 2 contrast ratio of two resolved colours.
  private static func ratio(_ first: Color, _ second: Color) -> Double {
    let one = luminance(first)
    let two = luminance(second)
    return (max(one, two) + 0.05) / (min(one, two) + 0.05)
  }

  /// A colour's WCAG 2 relative luminance, from its linear channels.
  private static func luminance(_ color: Color) -> Double {
    let resolved = color.resolve(in: EnvironmentValues())
    return 0.2126 * Double(resolved.linearRed) + 0.7152 * Double(resolved.linearGreen)
      + 0.0722 * Double(resolved.linearBlue)
  }
}
