import SwiftUI

/// The surface of the orb and of the card's outline: Liquid Glass tinted with
/// `fill`, or an opaque `fill` where glass falls back (UX-2), on `shape`.
///
/// Both carry one identity in the stage's namespace, so with
/// ``MorphStyle/morph`` the orb's surface flows into the outline's: glass
/// through `glassEffectID`, an opaque fill through `matchedGeometryEffect`.
/// With ``MorphStyle/crossFade`` neither is matched: the glass materializes
/// and dematerializes in place, and an opaque fill fades.
///
/// Glass is new in macOS 26, and the package's tests run on a macOS 15 host,
/// so glass is drawn only where it is available; elsewhere the surface is
/// opaque. Every glass API here is available from watchOS 26.0, the app's
/// minimum (docs/SPEC.md Appendix B), so the watch always draws glass.
///
/// Which finish is drawn, and whether the glass reacts to touch (its own
/// visual response; what a touch hits is the view's, not the glass's), is
/// ``SurfaceFinish``'s decision: glass stops reacting to touch while the
/// screen is dimmed in Always On.
struct StageSurface<SurfaceShape: InsettableShape>: ViewModifier {
  // MARK: Internal

  /// The one identity the orb and the outline share.
  static var id: String {
    "draw"
  }

  let shape: SurfaceShape
  let fill: Color
  let appearance: GlassAppearance
  let style: MorphStyle

  /// Whether the glass reacts visually to touch, as the orb's does and the
  /// outline's does not, while the screen is lit. It decides nothing about
  /// what a touch hits.
  let isInteractive: Bool

  let namespace: Namespace.ID

  func body(content: Content) -> some View {
    let finish = SurfaceFinish.decide(
      appearance: appearance,
      glassAvailable: Self.isGlassAvailable,
      isInteractive: isInteractive,
      isLuminanceReduced: isLuminanceReduced,
    )
    // Applied after the content's other appearance modifiers (DS-3).
    if #available(macOS 26.0, *), case let .glass(reactsToTouch) = finish {
      content
        .glassEffect(.regular.tint(fill).interactive(reactsToTouch), in: shape)
        .glassEffectID(style == .morph ? Self.id : nil, in: namespace)
        .glassEffectTransition(glassEffectTransition)
    } else if style == .morph {
      opaque(content, edge: finish.edge).matchedGeometryEffect(id: Self.id, in: namespace)
    } else {
      opaque(content, edge: finish.edge)
    }
  }

  // MARK: Private

  /// Whether this system draws Liquid Glass: always on the watch, and not on
  /// the package's macOS 15 test host.
  private static var isGlassAvailable: Bool {
    if #available(macOS 26.0, *) {
      true
    } else {
      false
    }
  }

  @Environment(\.isLuminanceReduced) private var isLuminanceReduced

  /// SwiftUI's transition for the style's ``GlassTransition``.
  @available(macOS 26.0, *)
  private var glassEffectTransition: GlassEffectTransition {
    switch style.glassTransition {
    case .matchedGeometry: .matchedGeometry
    case .materialize: .materialize
    }
  }

  /// `content` on an opaque fill wearing `edge`, which reaches 3:1 against
  /// the screen whatever the fill (WCAG 1.4.11).
  private func opaque(_ content: Content, edge: SurfaceEdge?) -> some View {
    content.background {
      shape
        .fill(fill)
        .overlay {
          if let edge {
            shape.strokeBorder(edge.color, lineWidth: edge.width)
          }
        }
    }
  }
}
