import DesignSystem

/// Where the Draw area stands in revealing a card (UX-1, FR-DRAW-5,
/// docs/SPEC.md 6.3).
public enum RevealPhase: Hashable, Sendable {
  /// The draw control is on screen: before the first draw, or after the
  /// wearer swiped the revealed card away.
  case idle

  /// The draw orb is becoming the drawn card's outline, before the card
  /// turns over. A tap skips to the revealed card.
  case morphing

  /// The drawn card is turning over. A tap skips to the end.
  case revealing

  /// The drawn card is face up at full height. A tap, or the info button,
  /// opens its detail.
  case revealed

  // MARK: Public

  /// Whether the card is on its way: the orb morphing or the card turning
  /// over. A draw then is ignored (FR-DRAW-7), and a tap skips to the end.
  /// The notice of a lost deck waits for it too (docs/adr/0039).
  public var isUnderway: Bool {
    wait != nil
  }

  // MARK: Internal

  /// How long this phase lasts before the next begins, waited out on the
  /// model's clock, or `nil` for a phase that lasts until the wearer acts.
  var wait: Duration? {
    switch self {
    case .morphing: Motion.morph
    case .revealing: Motion.reveal
    case .idle,
         .revealed: nil
    }
  }
}
