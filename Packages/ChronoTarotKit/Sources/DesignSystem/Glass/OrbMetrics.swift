/// The draw orb's size (docs/SPEC.md 6.3).
enum OrbMetrics {
  /// The orb's diameter as a share of the width of the area it is laid out
  /// in: larger since the owner's feedback (#281), within the height every
  /// watch leaves it under the deck's name.
  static let widthShare = 0.6

  /// The smallest orb: the minimum hit target. The orb's area never asks for
  /// less, so where the words above it leave less room, at large Dynamic
  /// Type, the stage scrolls rather than draw the orb over them.
  static let minimumDiameter = Spacing.tapTarget

  /// How far the base the orb stands on shows under its foot, as a share of
  /// the orb's diameter (#281). It lies outside the orb's frame.
  static let baseShare = 0.075

  /// The width of the edge an opaque orb wears, so its boundary reaches 3:1
  /// against the screen (WCAG 1.4.11).
  static let edgeWidth = Spacing.small / 2

  /// The glyph's share of the orb's diameter (assumed default on #133).
  static let glyphShare = 0.4

  /// The orb's diameter in an area `width` by `height`: its share of the
  /// width, no taller than the area, and never below ``minimumDiameter``.
  static func diameter(width: Double, height: Double) -> Double {
    max(minimumDiameter, min(width * widthShare, height))
  }

  /// The point size of the glyph on an orb `diameter` across. It follows
  /// the orb rather than Dynamic Type, so at the largest text sizes it never
  /// outgrows the circle it sits on; the orb's words are its label, which
  /// VoiceOver reads (re: #133).
  static func glyphSize(diameter: Double) -> Double {
    diameter * glyphShare
  }
}
