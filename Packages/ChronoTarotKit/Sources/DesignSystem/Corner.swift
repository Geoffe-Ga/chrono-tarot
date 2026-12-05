/// Corner tokens (DS-7), in points.
public enum Corner {
  /// The corners of a card's frame on watchOS 26. On watchOS 27 a card's
  /// corners follow the display's instead, and never fall below this
  /// (docs/SPEC.md 6.3, ADR-0001).
  public static let card: Double = 10
}
