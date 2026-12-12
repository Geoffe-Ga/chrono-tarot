import SwiftUI

/// The edge an opaque surface wears: a colour and a width.
struct SurfaceEdge: Hashable {
  /// The orb's edge, which reaches 3:1 against the black screen whatever
  /// the fill (WCAG 1.4.11).
  static let orb = Self(color: Palette.orbEdge, width: OrbMetrics.edgeWidth)

  let color: Color
  let width: Double
}
