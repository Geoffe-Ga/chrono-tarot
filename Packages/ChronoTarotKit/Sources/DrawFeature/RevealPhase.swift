/// Where the Draw area stands in revealing a card (UX-1, FR-DRAW-5).
public enum RevealPhase: Hashable, Sendable {
  /// The draw control is on screen: before the first draw, or after the
  /// wearer swiped the revealed card away.
  case idle

  /// The drawn card is turning over. A tap skips to the end.
  case revealing

  /// The drawn card is face up at full height. A tap, or the info button,
  /// opens its detail.
  case revealed
}
