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
      #expect(
        Motion.animation(into: .orb, style: style, isLuminanceReduced: false) == nil,
        "back to the orb is at once",
      )
      #expect(
        Motion.animation(into: .card, style: style, isLuminanceReduced: false) == nil,
        "the card takes over from the outline at once",
      )
      #expect(Motion.animation(into: .outline, style: style, isLuminanceReduced: false) != nil)
    }
    let morph = try #require(Motion.animation(into: .outline, style: .morph, isLuminanceReduced: false))
    let fade = try #require(Motion.animation(into: .outline, style: .crossFade, isLuminanceReduced: false))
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
    (200.0, 150.0, 90.0),
    // A 40mm watch: the height left under the prompt is the limit.
    (154.0, 60.0, 60.0),
    // Never smaller than the minimum hit target.
    (60.0, 20.0, 44.0),
    // A wide, tall area: the width's share.
    (400.0, 400.0, 180.0),
  ])
  func `the orb takes 45 percent of the width, within the height left, never below a tap target`(
    width: Double,
    height: Double,
    expected: Double,
  ) {
    #expect(abs(OrbMetrics.diameter(width: width, height: height) - expected) < 1e-9)
  }

  @Test
  func `the orb's share of the width is the assumed 45 percent`() {
    #expect(OrbMetrics.widthShare == 0.45)
  }

  /// The orb's area never asks for less than a tap target, so where the
  /// prompt leaves less than that (large Dynamic Type), the stage scrolls
  /// instead of drawing the orb over the prompt.
  @Test
  func `the orb's area is at least a tap target tall, and a scrolling stage shows the smallest orb`() {
    #expect(OrbMetrics.minimumDiameter == Spacing.tapTarget)
    #expect(OrbMetrics.diameter(width: 200, height: OrbMetrics.minimumDiameter) == OrbMetrics.minimumDiameter)
    #expect(OrbMetrics.diameter(width: 200, height: 10) == OrbMetrics.minimumDiameter)
  }

  @Test
  func `under Reduce Motion the glass materializes and fades, and otherwise it morphs`() {
    #expect(MorphStyle.morph.glassTransition == .matchedGeometry)
    #expect(MorphStyle.crossFade.glassTransition == .materialize)
  }

  /// WCAG 1.4.11: a control's boundary reaches 3:1 against what is around
  /// it. The opaque orb's edge sits on the black screen while the deck loads,
  /// and on the deck's gradient after.
  @Test
  func `the opaque orb's edge reaches 3 to 1 against the black screen`() {
    let ratio = Self.ratio(Palette.orbEdge, .black)
    #expect(ratio >= 3, "the orb's edge reaches only \(ratio)")
    #expect(Self.ratio(Palette.neutralOrb, .black) < 3, "the fill alone does not, which is why the edge is there")
    #expect(OrbMetrics.edgeWidth > 0)
  }

  /// The stage tries its layouts in this order and takes the first that
  /// fits: the orb under the words, then, where they leave too little room
  /// at large Dynamic Type, the words and the smallest orb in a scroll view,
  /// so the orb never lies over the words (re: #134).
  @Test
  func `the stage fits the orb under the words first, and scrolls only when they leave too little room`() {
    #expect(OrbStageFit.allCases == [.fitted, .scrolling])
    #expect(!OrbStageFit.fitted.scrolls)
    #expect(OrbStageFit.scrolling.scrolls)
  }

  @Test(arguments: OrbStageFit.allCases)
  func `the orb's area never asks for less than a tap target, in either layout`(fit: OrbStageFit) {
    #expect(fit.minimumOrbHeight == OrbMetrics.minimumDiameter)
    #expect(fit.minimumOrbHeight == Spacing.tapTarget)
  }

  @Test
  func `a fitted orb takes its share of the area, and a scrolling one is the smallest orb`() {
    #expect(OrbStageFit.fitted.orbDiameter(width: 200, height: 150) == OrbMetrics.diameter(width: 200, height: 150))
    #expect(OrbStageFit.fitted.orbDiameter(width: 200, height: 150) == 90)
    #expect(OrbStageFit.scrolling.orbDiameter(width: 200, height: 150) == OrbMetrics.minimumDiameter)
  }

  /// An opaque surface wears an edge that reaches 3:1 against the screen
  /// (WCAG 1.4.11); glass needs none (re: #134).
  @Test(arguments: [true, false])
  func `an opaque surface wears the orb's edge, in its colour and width`(isInteractive: Bool) {
    let finish = SurfaceFinish.decide(
      appearance: .opaque,
      glassAvailable: true,
      isInteractive: isInteractive,
      isLuminanceReduced: false,
    )
    #expect(finish == .opaque(edge: SurfaceEdge(color: Palette.orbEdge, width: OrbMetrics.edgeWidth)))
    #expect(finish.edge == .orb)
    #expect(SurfaceEdge.orb.width > 0)
  }

  @Test
  func `where glass is unavailable the surface is opaque, with its edge, whatever the appearance`() {
    for appearance in [GlassAppearance.glass, .opaque] {
      let finish = SurfaceFinish.decide(
        appearance: appearance,
        glassAvailable: false,
        isInteractive: true,
        isLuminanceReduced: false,
      )
      #expect(finish == .opaque(edge: .orb), "\(appearance)")
    }
  }

  @Test
  func `glass wears no edge, and answers touch only where it is asked to`() {
    let orb = SurfaceFinish.decide(
      appearance: .glass,
      glassAvailable: true,
      isInteractive: true,
      isLuminanceReduced: false,
    )
    let outline = SurfaceFinish.decide(
      appearance: .glass,
      glassAvailable: true,
      isInteractive: false,
      isLuminanceReduced: false,
    )
    #expect(orb == .glass(isInteractive: true))
    #expect(outline == .glass(isInteractive: false))
    #expect(orb.edge == nil)
  }

  /// In Always On the screen is dimmed and the wrist is down, so the orb's
  /// glass stops answering touch: it neither reacts nor lights up while
  /// dimmed (UX-6, re: #137 item 1).
  @Test
  func `with the screen dimmed in Always On the glass does not answer touch`() {
    for isInteractive in [true, false] {
      let finish = SurfaceFinish.decide(
        appearance: .glass,
        glassAvailable: true,
        isInteractive: isInteractive,
        isLuminanceReduced: true,
      )
      #expect(finish == .glass(isInteractive: false))
    }
    let opaque = SurfaceFinish.decide(
      appearance: .opaque,
      glassAvailable: true,
      isInteractive: true,
      isLuminanceReduced: true,
    )
    #expect(opaque == .opaque(edge: .orb), "a dimmed opaque surface keeps its edge")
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
