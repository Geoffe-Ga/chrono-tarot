import DesignSystem
import TarotCore

/// The orb's glyph in the shade TarotCore's `Contrast` chose against the
/// accent, which reads at 4.5:1 or better on any colour (A11Y-3).
extension OrbForeground {
  /// The glyph of `shade`.
  init(_ shade: Contrast.TextShade) {
    switch shade {
    case .light: self = .light
    case .dark: self = .dark
    }
  }
}
