/// Why a deck pack was rejected: every rule of docs/SPEC.md 8.5 it breaks.
///
/// Validation does not stop at the first violation, so a pack's author, the
/// app and the deck tool all see the whole list.
public struct DeckValidationError: Error, Hashable, Sendable {
  /// The violations, in a stable order: base text, files, card text by
  /// position, the manifest, then the theme.
  public let violations: [DeckViolation]
}
