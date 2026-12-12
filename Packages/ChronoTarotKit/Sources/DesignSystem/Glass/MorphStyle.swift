/// How the draw orb becomes the card's outline (docs/SPEC.md 6.3, UX-2).
public enum MorphStyle: Hashable, Sendable {
  /// The orb's shape flows into the outline's.
  case morph

  /// The orb fades out as the outline fades in, for wearers who turn Reduce
  /// Motion on.
  case crossFade

  // MARK: Lifecycle

  /// The style for the wearer's Reduce Motion setting: a cross-fade when it
  /// is on, so nothing changes shape. Reduce Transparency alone keeps the
  /// morph; an opaque orb still morphs, as an opaque shape.
  public init(reduceMotion: Bool) {
    self = reduceMotion ? .crossFade : .morph
  }

  // MARK: Internal

  /// How the glass comes and goes in this style: matched from the orb into
  /// the outline, or, for the cross-fade, materializing and dematerializing
  /// in place.
  var glassTransition: GlassTransition {
    switch self {
    case .morph: .matchedGeometry
    case .crossFade: .materialize
    }
  }
}
