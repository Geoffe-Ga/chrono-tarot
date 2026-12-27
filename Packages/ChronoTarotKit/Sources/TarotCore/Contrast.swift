import Foundation

/// WCAG 2 contrast between two theme colours, and the minimum a deck's
/// accent must reach against its gradient (ADR-0014).
public enum Contrast {
  // MARK: Public

  /// White or black, for text or a glyph laid on a theme colour, such as the
  /// draw orb's glyph on the accent (A11Y-3).
  public enum TextShade: Hashable, Sendable {
    /// White.
    case light

    /// Black.
    case dark
  }

  /// The accent must reach 3:1 against each gradient stop it sits on: the
  /// WCAG 2 minimum for graphical objects and interface components (1.4.11).
  public static let minimumAccentRatio = 3.0

  /// Text and glyphs must reach 4.5:1 against what they sit on: the WCAG 2
  /// minimum for normal text (1.4.3, A11Y-3).
  public static let minimumTextRatio = 4.5

  /// The contrast ratio of two colours, from 1 (identical) to 21 (black and
  /// white), whichever is lighter.
  public static func ratio(_ first: ThemeColor, _ second: ThemeColor) -> Double {
    ratio(relativeLuminance(first), relativeLuminance(second))
  }

  /// The contrast ratio of text in `shade` on `background`.
  public static func ratio(of shade: TextShade, on background: ThemeColor) -> Double {
    ratio(luminance(of: shade), relativeLuminance(background))
  }

  /// Whichever of white and black reads better on `background`. On any
  /// colour it reaches ``minimumTextRatio``: the two ratios meet near 4.58,
  /// and the better one is never below that.
  public static func readableShade(on background: ThemeColor) -> TextShade {
    ratio(of: .dark, on: background) > ratio(of: .light, on: background) ? .dark : .light
  }

  // MARK: Internal

  /// Whether a ratio falls short of ``minimumAccentRatio``. Exactly 3:1 passes.
  ///
  /// No two 8-bit colours reach exactly 3:1 in `Double`, so the boundary is
  /// tested here, on the ratio, rather than on a pair of colours.
  static func isBelowAccentMinimum(_ ratio: Double) -> Bool {
    ratio < minimumAccentRatio
  }

  /// A colour's WCAG 2 relative luminance, from 0 (black) to 1 (white).
  static func relativeLuminance(_ color: ThemeColor) -> Double {
    0.2126 * linear(color.red) + 0.7152 * linear(color.green) + 0.0722 * linear(color.blue)
  }

  // MARK: Private

  /// The contrast ratio of two relative luminances, whichever is lighter.
  private static func ratio(_ first: Double, _ second: Double) -> Double {
    (max(first, second) + 0.05) / (min(first, second) + 0.05)
  }

  /// The relative luminance of white (1) or black (0).
  private static func luminance(of shade: TextShade) -> Double {
    switch shade {
    case .light: 1
    case .dark: 0
    }
  }

  /// An sRGB channel, decoded from its 8-bit value to linear light.
  private static func linear(_ channel: UInt8) -> Double {
    let value = Double(channel) / 255
    return value <= 0.040_45 ? value / 12.92 : Foundation.pow((value + 0.055) / 1.055, 2.4)
  }
}
