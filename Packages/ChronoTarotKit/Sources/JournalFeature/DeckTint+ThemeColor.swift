import DesignSystem
import TarotCore

/// A deck's theme colours as DesignSystem draws them. DesignSystem cannot
/// see TarotCore (docs/SPEC.md 9.2), and features share no code with each
/// other (ARCH-1), so the Journal hands each colour over as its channels, as
/// Draw does (ADR-0014).
extension DeckTint {
  /// The tint with `color`'s channels.
  init(_ color: ThemeColor) {
    self.init(red: color.red, green: color.green, blue: color.blue)
  }
}
