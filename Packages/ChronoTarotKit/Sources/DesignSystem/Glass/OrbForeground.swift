public import SwiftUI

/// The shade of the glyph on the draw orb, chosen by the feature against the
/// deck's accent so it reads at 4.5:1 on the opaque fill (A11Y-3).
public enum OrbForeground: Hashable, Sendable {
  /// A white glyph, for a dark accent.
  case light

  /// A black glyph, for a light accent.
  case dark

  // MARK: Public

  /// The glyph's colour token.
  public var color: Color {
    switch self {
    case .light: Palette.onAccentLight
    case .dark: Palette.onAccentDark
    }
  }
}
