/// Corner tokens (DS-7), in points.
public enum Corner {
  /// The corners of a card's frame on watchOS 26. On watchOS 27 a card's
  /// corners follow the display's instead, and never fall below this
  /// (docs/SPEC.md 6.3, ADR-0001).
  public static let card: Double = 10

  /// The corners of a notice's backing over the card. A capsule would cut
  /// into the corners of a notice that wraps to several lines; these round
  /// it as a capsule rounds one line, and cut in less than a notice's
  /// padding, so no word's corner leaves the backing (re: #146).
  public static let notice: Double = 8
}
