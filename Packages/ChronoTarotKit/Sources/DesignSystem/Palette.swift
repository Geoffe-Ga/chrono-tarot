public import SwiftUI

/// Colour tokens (DS-7). DesignSystem is the only place that names a colour.
///
/// These are the system's semantic colours for now. The active deck's tint
/// replaces the accent once decks supply one (DS-6).
public enum Palette {
  /// Text that carries the content, such as a card's title.
  public static let primaryText = Color.primary

  /// Text that explains or labels, such as a prompt.
  public static let secondaryText = Color.secondary

  /// A message that something went wrong, such as a draw that was not saved.
  public static let warning = Color.orange
}
