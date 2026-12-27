public import SwiftUI

/// Type tokens (DS-7): one text style for each role, so text scales with the
/// wearer's Dynamic Type setting.
public enum Typography {
  /// A card's title where it is the focus, as on Draw.
  public static let cardTitle = Font.title3

  /// A card's title on its detail page, beside the art: smaller than on
  /// Draw, so on the smallest watch the heading stays within the height the
  /// art leaves, and the first meaning is on screen as detail opens (S1,
  /// assumed default on #36).
  public static let cardDetailTitle = Font.headline.bold()

  /// The heading of a screen that explains something, such as a deck that
  /// could not be loaded.
  public static let heading = Font.headline.bold()

  /// Ordinary text, such as a journal row.
  public static let body = Font.body

  /// Small supporting text, such as a status message.
  public static let caption = Font.caption
}
