public import SwiftUI

/// Colour tokens (DS-7). DesignSystem is the only place that names a colour.
///
/// These are the system's semantic colours for now. The active deck's accent
/// tints the draw orb through ``DeckTint``; the rest of the interface retints
/// with #44 (DS-6).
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

  /// The draw orb before the deck's accent is known: the card back's neutral
  /// ground (assumed default on #28).
  public static let neutralOrb = cardBack

  /// The edge of an opaque orb, the card back's edge colour, so the control's
  /// boundary reaches 3:1 against the black screen however dark its fill
  /// (WCAG 1.4.11).
  public static let orbEdge = cardBackEdge

  /// A keyword chip's fill where glass falls back to opaque (UX-2): the card
  /// back's neutral ground, on which primary text reaches well over 4.5:1
  /// (A11Y-3).
  public static let chipFill = cardBack

  /// A glyph on a dark accent: white.
  public static let onAccentLight = Color.white

  /// A glyph on a light accent: black.
  public static let onAccentDark = Color.black
}
