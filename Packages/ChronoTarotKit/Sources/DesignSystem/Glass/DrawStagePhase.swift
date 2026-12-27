/// What the draw stage shows (docs/SPEC.md 6.3).
public enum DrawStagePhase: Hashable, Sendable {
  /// The glass orb, at rest, with the prompt above it.
  case orb

  /// The orb become the drawn card's outline, in glass, for the moment of
  /// the morph. Nothing else is drawn in it.
  case outline

  /// The drawn card, turning over or revealed. No glass is left on it (DS-1).
  case card
}
