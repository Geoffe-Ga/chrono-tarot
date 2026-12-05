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

  /// The back of every card, the same for every deck (owner ruling on #27):
  /// a neutral dark ground.
  public static let cardBack = Color(white: 0.16)

  /// The border and emblem on a card's back.
  public static let cardBackEdge = Color(white: 0.48)

  /// Where a card's art goes while it decodes, or if it cannot be decoded.
  public static let cardPlaceholder = Color(white: 0.1)

  /// The dimming behind text laid over card art, so the text stays legible.
  public static let scrim = Color.black.opacity(0.6)
}
