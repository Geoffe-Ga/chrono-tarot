public import SwiftUI

/// Type tokens (DS-7): one text style for each role, so text scales with the
/// wearer's Dynamic Type setting.
public enum Typography {
  /// A card's title where it is the focus, as on Draw.
  public static let cardTitle = Font.title3

  /// The heading of a screen that explains something, such as a deck that
  /// could not be loaded.
  public static let heading = Font.headline.bold()

  /// Ordinary text, such as a journal row.
  public static let body = Font.body

  /// Small supporting text, such as a status message.
  public static let caption = Font.caption

  /// The glyph on the draw orb.
  public static let orbGlyph = Font.title

  /// The name on a page that has no content yet.
  public static let placeholder = Font.headline
}
