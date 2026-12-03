/// A card position's stable identifier, such as `major.00` (docs/SPEC.md 8.1).
///
/// It names a position, not the number printed on a card, and it is the same
/// in every deck. Journal entries key on it.
public struct CardID: Hashable, Sendable {
  // MARK: Lifecycle

  /// Wraps a position identifier.
  public init(_ rawValue: String) {
    self.rawValue = rawValue
  }

  // MARK: Public

  /// The identifier as text, for example `major.00`.
  public let rawValue: String
}
