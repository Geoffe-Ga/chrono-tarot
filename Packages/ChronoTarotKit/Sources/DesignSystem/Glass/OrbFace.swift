import SwiftUI

/// What makes the draw orb's top look domed: light that falls on it from
/// above, and shade that gathers at its foot (docs/SPEC.md 6.3, #281). It is
/// drawn in the orb's content, over its glass or its opaque fill and under
/// its glyph, so it is not glass on glass (DS-4) and looks the same on both.
struct OrbFace: View {
  // MARK: Internal

  /// The light at the top of the orb. Even at its brightest the light glyph
  /// of an orb with no deck yet reads at 4.5:1 on it (A11Y-3).
  static let light = 0.35

  /// The shade at the foot of the orb. Even at its darkest a dark glyph reads
  /// at 4.5:1 on the darkest tint a deck can have.
  static let shade = 0.2

  let diameter: Double

  /// How much black a press lays over the orb (``OrbPress``).
  let dim: Double

  var body: some View {
    ZStack {
      Circle().fill(LinearGradient(
        stops: [
          .init(color: Palette.orbShade.opacity(.zero), location: Self.shadeStart),
          .init(color: Palette.orbShade.opacity(Self.shade), location: 1),
        ],
        startPoint: .top,
        endPoint: .bottom,
      ))
      Circle().fill(RadialGradient(
        colors: [Palette.orbLight.opacity(Self.light), Palette.orbLight.opacity(.zero)],
        center: Self.gleam,
        startRadius: .zero,
        endRadius: diameter * Self.gleamReach,
      ))
      Circle().fill(Palette.orbShade.opacity(dim))
    }
    .frame(width: diameter, height: diameter)
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  // MARK: Private

  /// Where, down the orb, its shade begins.
  private static let shadeStart = 0.5

  /// Where on the orb the light falls: near its top.
  private static let gleam = UnitPoint(x: 0.5, y: 0.08)

  /// How far the light reaches from there, as a share of the orb's diameter.
  private static let gleamReach = 0.6
}

#Preview("On gold, at rest and pressed") {
  HStack {
    ForEach([0, OrbPress.dimming], id: \.self) { dim in
      OrbFace(diameter: 80, dim: dim)
        .background(DeckTint(red: 0xC9, green: 0xA2, blue: 0x27).color, in: .circle)
    }
  }
}
