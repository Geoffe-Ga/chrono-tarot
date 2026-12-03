/// Which way up a card lies: each orientation has its own meaning and keywords.
public enum Orientation: CaseIterable, Hashable, Sendable {
  /// The card as printed.
  case upright

  /// The card upside down.
  case reversed
}
