/// How the drawn card is revealed (UX-2).
public enum RevealStyle: Hashable, Sendable {
  /// The card turns over around its vertical axis.
  case turnOver

  /// The back fades into the face, for wearers who turn Reduce Motion on.
  case crossFade

  // MARK: Lifecycle

  /// The style for the wearer's Reduce Motion setting: a cross-fade when it
  /// is on, so nothing turns in 3D.
  public init(reduceMotion: Bool) {
    self = reduceMotion ? .crossFade : .turnOver
  }
}
