/// The draw orb's size (docs/SPEC.md 6.3).
enum OrbMetrics {
  /// The orb's diameter as a share of the width of the area it is laid out
  /// in (assumed default on #28).
  static let widthShare = 0.45

  /// The smallest orb: the minimum hit target. The orb's area never asks for
  /// less, so where the words above it leave less room, at large Dynamic
  /// Type, the stage scrolls rather than draw the orb over them.
  static let minimumDiameter = Spacing.tapTarget

  /// The width of the edge an opaque orb wears, so its boundary reaches 3:1
  /// against the screen (WCAG 1.4.11).
  static let edgeWidth = Spacing.small / 2

  /// The orb's diameter in an area `width` by `height`: its share of the
  /// width, no taller than the area, and never below ``minimumDiameter``.
  static func diameter(width: Double, height: Double) -> Double {
    max(minimumDiameter, min(width * widthShare, height))
  }
}
