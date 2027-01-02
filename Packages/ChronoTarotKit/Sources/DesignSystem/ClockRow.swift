/// The row of controls level with the clock, at the top left of the screen
/// (docs/SPEC.md 6.1, #281). ``ClockRowLayout`` lays it out.
public enum ClockRow {
  /// The width of a control in the row that holds a short word: a quarter
  /// more than an icon's. Beside an icon it ends before the clock on the
  /// 40 mm watch, at the widest time.
  public static let wordWidth = Spacing.tapTarget * 1.25

  /// The row's top, from the screen's, where the clock's strip is
  /// `barHeight` tall: centred in it, and never above the screen. On the
  /// 40 mm watch the strip is 4 points short of a tap target, and the row's
  /// foot lies in the page's padding.
  public static func top(barHeight: Double) -> Double {
    max(0, (barHeight - Spacing.tapTarget) / 2)
  }
}
