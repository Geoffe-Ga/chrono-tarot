/// How the orb's and the outline's glass come and go, as SwiftUI's
/// `GlassEffectTransition` names them. A value of its own, because that type
/// is new in macOS 26 and the package's tests run on macOS 15.
enum GlassTransition: Hashable {
  /// The glass flows from one shape into the other with the same identity.
  case matchedGeometry

  /// The glass fades in and out where it is, with no change of shape.
  case materialize
}
