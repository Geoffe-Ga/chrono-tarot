import SwiftUI

/// What the draw orb stands on, seen under its foot: a rim of the orb's own
/// colour in shade, and a soft shadow under that (docs/SPEC.md 6.3, #281). It
/// stays where it is while the orb sinks onto it. It is no glass, so it puts
/// none under the orb's (DS-4).
struct OrbBase: View {
  // MARK: Internal

  let diameter: Double
  let fill: Color

  var body: some View {
    Circle()
      .fill(fill)
      .overlay { Circle().fill(Palette.orbShade.opacity(Self.shade)) }
      .frame(width: diameter, height: diameter)
      // One shadow, under the rim. Without this the shade casts its own, on
      // the fill under it, and darkens the rim further.
      .compositingGroup()
      .shadow(
        color: Palette.orbShade.opacity(Self.shadow),
        radius: diameter * Self.shadowShare,
        y: diameter * Self.shadowShare,
      )
      .offset(y: diameter * OrbMetrics.baseShare)
      .allowsHitTesting(false)
      .accessibilityHidden(true)
  }

  // MARK: Private

  /// How much darker the base is than the orb.
  private static let shade = 0.5

  /// How dark the shadow is, and how far it falls and spreads, as a share of
  /// the orb's diameter.
  private static let shadow = 0.5
  private static let shadowShare = 0.04
}
