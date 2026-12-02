public import SwiftUI

/// Type tokens (DS-7): one text style for each role, so text scales with the
/// wearer's Dynamic Type setting.
public enum Typography {
  /// A card's title where it is the focus, as on Draw.
  public static let cardTitle = Font.title3

  /// Ordinary text, such as a journal row.
  public static let body = Font.body

  /// Small supporting text, such as a status message.
  public static let caption = Font.caption

  /// The name on a page that has no content yet.
  public static let placeholder = Font.headline
}
