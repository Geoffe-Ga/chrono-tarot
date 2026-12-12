import SwiftUI

/// The surface of the orb and of the card's outline: Liquid Glass tinted with
/// `fill`, or an opaque `fill` where glass falls back (UX-2), on `shape`.
///
/// Both carry one identity in the stage's namespace, so with
/// ``MorphStyle/morph`` the orb's surface flows into the outline's: glass
/// through `glassEffectID`, an opaque fill through `matchedGeometryEffect`.
/// With ``MorphStyle/crossFade`` neither is matched, and each fades.
///
/// Glass is new in macOS 26, and the package's tests run on a macOS 15 host,
/// so glass is drawn only where it is available; elsewhere the surface is
/// opaque. Every glass API here is available from watchOS 26.0, the app's
/// minimum (docs/SPEC.md Appendix B), so the watch always draws glass.
struct StageSurface<SurfaceShape: Shape>: ViewModifier {
  /// The one identity the orb and the outline share.
  static var id: String {
    "draw"
  }

  let shape: SurfaceShape
  let fill: Color
  let appearance: GlassAppearance
  let style: MorphStyle

  /// Whether the glass answers touch, as the orb does and the outline does not.
  let isInteractive: Bool

  let namespace: Namespace.ID

  func body(content: Content) -> some View {
    // Applied after the content's other appearance modifiers (DS-3).
    if #available(macOS 26.0, *), appearance == .glass {
      content
        .glassEffect(.regular.tint(fill).interactive(isInteractive), in: shape)
        .glassEffectID(style == .morph ? Self.id : nil, in: namespace)
        .glassEffectTransition(style == .morph ? .matchedGeometry : .identity)
    } else if style == .morph {
      content
        .background(fill, in: shape)
        .matchedGeometryEffect(id: Self.id, in: namespace)
    } else {
      content.background(fill, in: shape)
    }
  }
}
