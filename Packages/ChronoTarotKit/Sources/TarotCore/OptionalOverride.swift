// MARK: - OptionalOverride

/// A deck's override of a field that a card may lack, such as a title or a numeral.
///
/// In `deck.json` an absent field inherits, a string replaces, and `null`
/// removes: the Marseille deck leaves the Fool unnumbered and Death untitled
/// (docs/SPEC.md 8.1, ADR-0007).
public enum OptionalOverride: Hashable, Sendable {
  /// The deck keeps the base value.
  case inherit

  /// The deck prints none.
  case remove

  /// The deck prints this text instead.
  case replace(String)
}

extension OptionalOverride {
  /// The value after layering: the replacement, none, or else `base`.
  func resolve(_ base: String?) -> String? {
    switch self {
    case .inherit: base
    case .remove: nil
    case let .replace(value): value
    }
  }
}
