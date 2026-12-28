/// What a button's label lies on, where the label must not take the deck's
/// tint, as a system button's otherwise would (docs/adr/0040).
public enum DeckLabelGround: Hashable, Sendable {
  /// The tint itself, as on a prominent or a toolbar button.
  case tint

  /// The deck's gradient, or a sheet over blurred art. The tint reads on
  /// black, but not on whatever a sheet blurs.
  case backdrop
}
