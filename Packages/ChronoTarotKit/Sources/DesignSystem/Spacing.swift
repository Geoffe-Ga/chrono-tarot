/// Spacing tokens (DS-7), in points.
public enum Spacing {
  /// Between closely related elements.
  public static let small: Double = 4

  /// Between the parts of one group.
  public static let medium: Double = 8

  /// Between groups.
  public static let large: Double = 16

  /// The smallest side of anything the wearer taps, such as a small icon
  /// button: Apple's minimum hit target.
  public static let tapTarget: Double = 44

  /// The width of a card's thumbnail beside its name in a list row.
  public static let rowThumbnail: Double = 28

  /// How close two keyword chips must sit for their glass to flow together:
  /// the `GlassEffectContainer`'s spacing (docs/SPEC.md 6.3). A little more
  /// than the small gap the chips are set apart by, so neighbours merge at
  /// their edges (assumed default on #36).
  public static let chipMerge: Double = 6
}
