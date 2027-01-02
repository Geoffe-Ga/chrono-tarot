/// How the surface of the orb, the card's outline or a chip is finished:
/// Liquid Glass, or an opaque fill with an edge (UX-2). The views draw what
/// this decides, so the decision is tested without drawing.
///
/// None of the glass is interactive. Under a finger the system's own reaction
/// swells and whitens the glass, against the orb's press, which sinks and
/// dims (``OrbPress``, docs/adr/0043), and the others are no controls.
enum SurfaceFinish: Hashable {
  /// Liquid Glass tinted with the surface's fill.
  case glass

  /// An opaque fill, wearing `edge` so its boundary reaches 3:1 against the
  /// screen (WCAG 1.4.11).
  case opaque(edge: SurfaceEdge)

  // MARK: Internal

  /// The edge the surface wears: the opaque surface's, and none on glass.
  var edge: SurfaceEdge? {
    switch self {
    case .glass: nil
    case let .opaque(edge): edge
    }
  }

  /// The finish for a surface drawn in `appearance`, where glass is
  /// `glassAvailable` or not: opaque, with the orb's edge, wherever the
  /// appearance is opaque or glass is unavailable.
  static func decide(appearance: GlassAppearance, glassAvailable: Bool) -> Self {
    appearance == .glass && glassAvailable ? .glass : .opaque(edge: .orb)
  }
}
