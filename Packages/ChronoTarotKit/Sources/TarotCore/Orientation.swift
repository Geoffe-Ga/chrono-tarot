/// Which way up a card lies: each orientation has its own meaning and keywords.
public enum Orientation: CaseIterable, Hashable, Sendable {
  /// The card as printed.
  case upright

  /// The card upside down.
  case reversed

  // MARK: Public

  /// The other way up: what the card shows once it is turned a half turn.
  public var flipped: Orientation {
    switch self {
    case .upright: .reversed
    case .reversed: .upright
    }
  }
}
