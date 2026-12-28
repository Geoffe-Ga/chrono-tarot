import DesignSystem
import TarotCore

/// The interface's look for a deck: the colours TarotCore derives from its
/// theme, as DesignSystem draws them (docs/adr/0040).
extension DeckLook {
  /// The look of a deck in `theme`.
  init(_ theme: DeckTheme) {
    let colors = InterfaceColors(theme)
    self.init(
      tint: DeckTint(colors.tint),
      onTint: OrbForeground(colors.onTint),
      backdrop: colors.backdrop.map(DeckTint.init),
      surface: DeckTint(colors.surface),
    )
  }
}
