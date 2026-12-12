/// The draw orb's size (docs/SPEC.md 6.3).
enum OrbMetrics {
  /// The orb's diameter as a share of the width it is laid out in, which on
  /// every watch is the screen's shorter side (assumed default on #28).
  static let screenShare = 0.45

  /// The orb's diameter in an area `width` by `height`: its share of the width, no
  /// taller than the area, so it stays below the prompt and clear of the
  /// band at the top of the screen, and never smaller than the minimum hit
  /// target.
  static func diameter(width: Double, height: Double) -> Double {
    max(Spacing.tapTarget, min(width * screenShare, height))
  }
}
