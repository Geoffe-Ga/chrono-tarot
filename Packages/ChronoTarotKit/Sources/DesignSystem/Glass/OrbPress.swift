/// How the draw orb looks under a finger (docs/SPEC.md 6.3, #281): it sinks
/// onto its base and dims a little, and springs back when let go. With Reduce
/// Motion on it dims and does not move (UX-2).
struct OrbPress: Equatable {
  // MARK: Lifecycle

  /// The orb while it `isPressed`, or at rest.
  init(isPressed: Bool, reduceMotion: Bool) {
    self.sink = isPressed && !reduceMotion ? Self.depth : 0
    self.dim = isPressed ? Self.dimming : 0
  }

  // MARK: Internal

  /// How far a press sinks the orb, as a share of its diameter: most of the
  /// way down the base it stands on.
  static let depth = OrbMetrics.baseShare * 0.8

  /// How much black a press lays over the orb. Under its glyph, with the
  /// orb's own shade, the darkest tint still gives the glyph 4.5:1.
  static let dimming = 0.1

  /// How far the orb has sunk, as a share of its diameter.
  let sink: Double

  /// How much black lies over the orb.
  let dim: Double
}
