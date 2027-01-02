public import SwiftUI

/// Colour tokens (DS-7). DesignSystem is the only place that names a colour.
///
/// The deck's own colours are not here: they reach the interface as a
/// ``DeckLook`` (DS-6). The colours of words laid on them are, in fixed sRGB
/// rather than the system's semantic colours, so their contrast can be
/// computed (docs/adr/0040).
public enum Palette {
  // MARK: Public

  /// Text that carries the content, such as a card's title.
  public static let primaryText = Color.primary

  /// Text that explains or labels, such as a caption.
  public static let secondaryText = Color.secondary

  /// Words on the deck's backdrop, on a chip or on the ``scrim`` that carry
  /// the content.
  public static let onDeck = Color(.sRGB, white: 1)

  /// Words on the deck's backdrop that explain or label: 80% white.
  public static let onDeckSecondary = Color(.sRGB, white: 0.8)

  /// A message that something went wrong, such as a draw that was not saved:
  /// a fixed orange, whatever the deck.
  public static let warning = Color(.sRGB, red: 1, green: 159.0 / 255, blue: 10.0 / 255)

  /// A button that deletes: the system's red, whatever the deck. The deck's
  /// tint would otherwise beat the button's role (docs/adr/0040).
  public static let destructive = Color.red

  /// The back of every card, the same for every deck (owner ruling on #27):
  /// a neutral dark ground.
  public static let cardBack = Color(white: 0.16)

  /// The border and emblem on a card's back.
  public static let cardBackEdge = Color(white: 0.48)

  /// Where a card's art goes while it decodes, or if it cannot be decoded.
  public static let cardPlaceholder = Color(white: 0.1)

  /// The dimming behind words and symbols laid over card art. On it, over
  /// white art, the worst there is, ``warning`` reaches 5.1:1 and ``onDeck``
  /// 10.4:1 (A11Y-3).
  public static let scrim = Color(.sRGB, white: 0, opacity: 0.75)

  /// The draw orb before the deck's accent is known: the card back's neutral
  /// ground (assumed default on #28).
  public static let neutralOrb = cardBack

  /// The edge of an opaque orb, the card back's edge colour, so the control's
  /// boundary reaches 3:1 against the black screen however dark its fill
  /// (WCAG 1.4.11).
  public static let orbEdge = cardBackEdge

  /// A keyword chip's opaque fill (UX-2) before a deck's look is known: the
  /// card back's neutral ground, on which its words reach well over 4.5:1
  /// (A11Y-3).
  public static let chipFill = cardBack

  /// A glyph on a dark accent: white.
  public static let onAccentLight = Color.white

  /// A glyph on a light accent: black.
  public static let onAccentDark = Color.black

  // MARK: Internal

  /// The light on the draw orb: its gleam, its glimmer and its sparks.
  static let orbLight = Color(.sRGB, white: 1)

  /// The shade on the draw orb, its base and its shadow.
  static let orbShade = Color(.sRGB, white: 0)

  /// What a sheet lies on under its deck's gradient, so nothing behind the
  /// sheet shows through.
  static let sheetBase = Color(.sRGB, white: 0)

  /// The dimming of the deck's gradient behind a sheet. It is about as dark as
  /// the system's own ground, and the system's grey words, and a button's
  /// label on its tinted ground, read on it.
  static let sheetDim = Color(.sRGB, white: 0, opacity: 0.6)
}
