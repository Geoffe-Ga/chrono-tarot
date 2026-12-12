import SwiftUI

/// How the surface of the orb or the card's outline is finished: Liquid
/// Glass, or an opaque fill with an edge (UX-2). ``StageSurface`` draws what
/// this decides, so the decision is tested without drawing.
enum SurfaceFinish: Hashable {
  /// Liquid Glass tinted with the surface's fill, answering touch when
  /// `isInteractive`.
  case glass(isInteractive: Bool)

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
  /// `glassAvailable` or not, that answers touch when `isInteractive`.
  ///
  /// It is opaque, with the orb's edge, wherever the appearance is opaque
  /// or glass is unavailable. Glass answers touch only when asked to, and
  /// never while the screen is dimmed in Always On (`isLuminanceReduced`),
  /// when the wrist is down and the glass should not react (UX-6).
  static func decide(
    appearance: GlassAppearance,
    glassAvailable: Bool,
    isInteractive: Bool,
    isLuminanceReduced: Bool,
  ) -> Self {
    guard appearance == .glass, glassAvailable else {
      return .opaque(edge: .orb)
    }

    return .glass(isInteractive: isInteractive && !isLuminanceReduced)
  }
}
