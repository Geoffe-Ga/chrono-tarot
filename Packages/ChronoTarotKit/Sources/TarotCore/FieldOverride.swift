// MARK: - FieldOverride

/// A deck's override of a field every card has, such as a meaning or its order.
///
/// In `deck.json` an absent field inherits and a present one replaces.
/// `null` is not allowed: a card cannot lack a meaning.
public enum FieldOverride<Value: Hashable & Sendable>: Hashable, Sendable {
  /// The deck keeps the base value.
  case inherit

  /// The deck uses this value instead.
  case replace(Value)
}

extension FieldOverride {
  /// The value after layering: the replacement, or else `base`.
  func resolve(_ base: Value) -> Value {
    switch self {
    case .inherit: base
    case let .replace(value): value
    }
  }
}
