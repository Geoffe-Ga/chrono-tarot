import SwiftUI

/// Dresses the draw orb as a raised, round button (docs/SPEC.md 6.3, #281):
/// its glyph on a domed face, on glass or an opaque fill, standing on a base
/// it sinks onto under a finger. What it looks like is all here and in the
/// parts it is made of, so the orb can be restyled without touching what it
/// does.
struct OrbButtonStyle: ButtonStyle {
  let diameter: Double
  let fill: Color

  /// Whether the orb draws the eye at rest (``OrbAttraction``).
  let attracts: Bool

  let reduceMotion: Bool

  /// The glass, or the opaque fill where glass falls back (UX-2).
  let surface: StageSurface<Circle>

  func makeBody(configuration: Configuration) -> some View {
    let press = OrbPress(isPressed: configuration.isPressed, reduceMotion: reduceMotion)
    // The face is part of what the surface is drawn behind. Laid over glass
    // instead, watchOS 26 draws it under the glass, out of sight.
    ZStack {
      OrbFace(diameter: diameter, dim: press.dim)
      AttractionTimeline(isWanted: attracts) { OrbGlimmer(progress: $0.glimmer) }
      configuration.label
    }
    .frame(width: diameter, height: diameter)
    .modifier(surface)
    .offset(y: diameter * press.sink)
    .background { OrbBase(diameter: diameter, fill: fill) }
    .background {
      AttractionTimeline(isWanted: attracts) { OrbSparks(diameter: diameter, progress: $0.burst) }
    }
    .contentShape(Circle())
    .animation(Motion.animation(forPress: reduceMotion), value: configuration.isPressed)
  }
}
