/// How large a card's art is in card detail (docs/SPEC.md 6.3, S1).
public enum CardDetailMetrics {
  /// The art's width, as a fraction of the screen's. The art sits beside
  /// the card's heading, so the first meaning is on screen as detail opens
  /// on the 46 mm watch the UI tests run on (S1, assumed default on #36).
  public static let artWidthFraction = 0.36

  /// The art's height on a screen `width` points wide, for art `aspectRatio`
  /// wide over high.
  public static func artHeight(inWidth width: Double, aspectRatio: Double) -> Double {
    width * artWidthFraction / aspectRatio
  }
}
